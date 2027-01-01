// 强哥 · 瓦手骨骼透视 —— 内核读写 / 进程枚举 / 跨进程地址转换

#import "wse_kernel.h"
#import "wse_offsets.h"
#import "wse_config.h"
#import "krw.h"
#include <string.h>
#include <unistd.h>

static const uint64_t kDFSVAMask  = 0x3FFFFFFFFFFULL;
static const uint64_t kDFSVASign  = 0x20000000000ULL;
static const uint64_t kDFSTagMask = 0x0F00000000000000ULL;

static uint64_t WSECanonicalize(uint64_t value)
{
    value &= kDFSVAMask;
    if (value & kDFSVASign) value |= ~kDFSVAMask;
    return value;
}

static BOOL WSEIsKernelPointer(uint64_t value)
{
    uint64_t normalized = value | kDFSTagMask;
    return value != 0 &&
        (normalized & 0xfffffc0000000000ULL) == 0xfffffc0000000000ULL &&
        (value & kDFSVASign) != 0;
}

static uint64_t WSEPointerForAccess(uint64_t raw)
{
    if (WSEIsKernelPointer(raw)) return raw;
    uint64_t canonical = WSECanonicalize(raw);
    return (canonical & ~kDFSTagMask) | (raw & kDFSTagMask);
}

BOOL WSEKernelIsReady(void)
{
    return krw_is_ready();
}

uint64_t WSEKSym(uint64_t staticAddress)
{
    KRWInfo info = krw_info();
    if (!info.kernelBase || staticAddress < WSE_K_STATIC_BASE) return 0;
    return info.kernelBase + (staticAddress - WSE_K_STATIC_BASE);
}

int WSEKRead(uint64_t kaddr, void *buf, size_t len)
{
    if (!kaddr || !buf || !len) return -1;
    for (int attempt = 0; attempt < 3; attempt++) {
        int status = krw_kreadbuf(kaddr, buf, len);
        if (status == KRWStatusOK) return 0;
        usleep(15000);
    }
    return -1;
}

uint64_t WSEKRead64(uint64_t kaddr)
{
    uint64_t value = 0;
    WSEKRead(kaddr, &value, sizeof(value));
    return value;
}

uint32_t WSEKRead32(uint64_t kaddr)
{
    uint32_t value = 0;
    WSEKRead(kaddr, &value, sizeof(value));
    return value;
}

uint64_t WSEKReadPtr(uint64_t kaddr)
{
    uint64_t raw = WSEKRead64(kaddr);
    if (!raw) return 0;
    uint64_t resolved = WSEPointerForAccess(raw);
    return WSEIsKernelPointer(resolved) ? resolved : 0;
}

static BOOL WSECopyProcName(uint64_t proc, char out[17])
{
    char name[17] = {0};
    if (WSEKRead(proc + WSE_K_PROC_COMM, name, sizeof(name) - 1) != 0) return NO;
    memcpy(out, name, sizeof(name));
    return YES;
}

int WSEKListProcs(WSEProcRef *out, int maxCount)
{
    if (!out || maxCount <= 0 || !WSEKernelIsReady()) return 0;
    uint64_t allproc = WSEKSym(WSE_K_ALLPROC_STATIC);
    if (!allproc) return 0;
    uint64_t cur = WSEKReadPtr(allproc);
    int count = 0;
    for (int i = 0; cur && i < 4096 && count < maxCount; i++) {
        if (!WSEIsKernelPointer(cur)) break;
        char name[17] = {0};
        uint32_t pid = WSEKRead32(cur + WSE_K_PROC_PID);
        BOOL nameOK = WSECopyProcName(cur, name);
        uint64_t rawNext = WSEKRead64(cur + WSE_K_PROC_LIST_NEXT);
        uint64_t next = WSEPointerForAccess(rawNext);
        if (pid && nameOK && name[0]) {
            WSEProcRef *slot = &out[count++];
            memset(slot, 0, sizeof(*slot));
            slot->proc = cur;
            slot->task = cur + WSE_K_PROC_TASK;
            slot->pid = pid;
            memcpy(slot->name, name, sizeof(slot->name));
        }
        if (!WSEIsKernelPointer(next) || next == cur) break;
        cur = next;
    }
    return count;
}

BOOL WSEKFindProcByName(const char *name, WSEProcRef *out)
{
    if (!name || !*name || !out) return NO;
    WSEProcRef list[256];
    int n = WSEKListProcs(list, 256);
    for (int i = 0; i < n; i++) {
        if (strncmp(list[i].name, name, sizeof(list[i].name) - 1) == 0) {
            *out = list[i];
            return YES;
        }
    }
    return NO;
}

BOOL WSEKFindProcByPid(uint32_t pid, WSEProcRef *out)
{
    if (!pid || !out) return NO;
    WSEProcRef list[256];
    int n = WSEKListProcs(list, 256);
    for (int i = 0; i < n; i++) {
        if (list[i].pid == pid) {
            *out = list[i];
            return YES;
        }
    }
    return NO;
}

BOOL WSEKTranslateUserVA(const WSEProcRef *proc, uint64_t va, uint64_t *kaddrOut)
{
    if (!proc || !proc->task || !kaddrOut) return NO;
    if (va < 0x100000000ULL || va > 0x0000FFFFFFFFFFFFULL) return NO;

    uint64_t map = WSEKReadPtr(proc->task + WSE_K_TASK_MAP);
    if (!map) return NO;
    uint64_t pmap = WSEKReadPtr(map + WSE_K_VM_MAP_PMAP);
    if (!pmap) return NO;

    uint64_t tte = WSEKRead64(pmap + WSE_K_PMAP_TTE);
    uint64_t ttep = WSEKRead64(pmap + WSE_K_PMAP_TTEP);
    uint64_t minVA = WSEKRead64(pmap + WSE_K_PMAP_MIN);
    uint64_t maxVA = WSEKRead64(pmap + WSE_K_PMAP_MAX);
    if (!tte || !ttep || (tte >> 48) != 0xffff || (tte & 0x3f)) return NO;
    if (!tttep || (tttep & 0x3f)) return NO;
    if (minVA && va < minVA) return NO;
    if (maxVA && va >= maxVA) return NO;

    uint64_t delta = tte - ttep;
    if ((delta >> 48) != 0xffff || (delta & WSE_PAGE_MASK)) return NO;

    static const unsigned shifts[3] = {36, 25, 14};
    uint64_t table = tte;
    for (unsigned level = 0; level < 3; level++) {
        uint64_t index = (va >> shifts[level]) & 0x7ff;
        uint64_t entry = WSEKRead64(table + index * sizeof(uint64_t));
        if (!entry || (entry & 3) != 3) return NO;
        if (level < 2) {
            uint64_t nextPhysical = entry & WSE_TABLE_ADDR_MASK;
            if (!nextPhysical) return NO;
            table = nextPhysical + delta;
            if ((table >> 48) != 0xffff || (table & 0xfff)) return NO;
        } else {
            uint64_t page = (entry & WSE_TABLE_ADDR_MASK) | (va & WSE_PAGE_MASK);
            uint64_t alias = page + delta;
            if ((alias >> 48) != 0xffff) return NO;
            *kaddrOut = alias;
        }
    }
    return YES;
}

int WSEKReadUser(const WSEProcRef *proc, uint64_t va, void *buf, size_t len)
{
    if (!proc || !buf || !len) return 0;
    uint8_t *out = (uint8_t *)buf;
    size_t done = 0;
    while (done < len) {
        uint64_t cur = va + done, kaddr = 0;
        if (!WSEKTranslateUserVA(proc, cur, &kaddr)) break;
        size_t pageOff = (size_t)(cur & WSE_PAGE_MASK);
        size_t chunk = WSE_PAGE_SIZE - pageOff;
        if (chunk > len - done) chunk = len - done;
        if (chunk > WSE_READ_CHUNK) chunk = WSE_READ_CHUNK;
        if (WSEKRead(kaddr, out + done, chunk) != 0) break;
        done += chunk;
    }
    return (int)done;
}

int WSEKWriteUser(const WSEProcRef *proc, uint64_t va, const void *buf, size_t len)
{
    if (!proc || !buf || !len) return 0;
    const uint8_t *in = (const uint8_t *)buf;
    size_t done = 0;
    while (done < len) {
        uint64_t cur = va + done, kaddr = 0;
        if (!WSEKTranslateUserVA(proc, cur, &kaddr)) break;
        size_t pageOff = (size_t)(cur & WSE_PAGE_MASK);
        size_t chunk = WSE_PAGE_SIZE - pageOff;
        if (chunk > len - done) chunk = len - done;
        if (chunk > 0x100) chunk = 0x100;
        if (krw_kwritebuf(kaddr, in + done, chunk) != KRWStatusOK) break;
        done += chunk;
    }
    return (int)done;
}
