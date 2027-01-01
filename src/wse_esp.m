// 强哥 · 瓦手（无畏契约：源能行动）骨骼透视 —— UE4 实体读取 + 世界坐标转屏幕
//
// 目标：CodeV（com.tencent.tmgp.codev），UE4，iOS v1.25.0 偏移（v1.26 自动扫全局）

#import "wse_esp.h"
#import "wse_offsets.h"
#import "wse_config.h"
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

static WSEProcRef gTarget;
static BOOL gHasTarget;
static uint64_t gGameImageBase;
static uint64_t gEngineSlot;      // GEngine 全局变量槽的运行时地址
static uint64_t gWorld, gLevel, gGameViewport, gGameInstance;
static uint32_t gActorCount;
static uint64_t gLocalPC, gLocalPawn;
static int gSelfCamp = -999999;
static float gViewW = 440.0f;
static float gViewH = 956.0f;
static WSECamera gCamera;
static BOOL gHasCamera;
static WSEEntity gEntities[WSE_MAX_PLAYERS];
static int gEntityCount;
static int gLastScanActors, gLastMeshHits, gLastCampSkips, gLastDeadSkips;
static char gDiag[512] = "未定位";

// ---------------------------------------------------------------------------
// 读工具
// ---------------------------------------------------------------------------

static BOOL wse_is_heap(uint64_t p)
{
    return p >= 0x100000000ULL && p < 0x0000F000000000ULL && (p & 7) == 0;
}

static BOOL wse_rd(uint64_t va, void *out, size_t len)
{
    if (!gHasTarget || !va) return NO;
    return WSEKReadUser(&gTarget, va, out, len) == (int)len;
}

static BOOL wse_rd64(uint64_t va, uint64_t *out)
{
    uint64_t v = 0;
    if (!wse_rd(va, &v, sizeof(v))) return NO;
    *out = v;
    return YES;
}

static BOOL wse_rd32(uint64_t va, uint32_t *out)
{
    uint32_t v = 0;
    if (!wse_rd(va, &v, sizeof(v))) return NO;
    *out = v;
    return YES;
}

static BOOL wse_rdF32(uint64_t va, float *out)
{
    float v = 0;
    if (!wse_rd(va, &v, sizeof(v))) return NO;
    *out = v;
    return YES;
}

static BOOL wse_rdVec3(uint64_t va, WSEVec3 *v)
{
    float f[3];
    if (!wse_rd(va, f, sizeof(f))) return NO;
    v->x = f[0]; v->y = f[1]; v->z = f[2];
    return YES;
}

static BOOL wse_rdTArray(uint64_t va, uint64_t *dataOut, uint32_t *countOut)
{
    uint8_t b[16];
    if (!wse_rd(va, b, sizeof(b))) return NO;
    uint64_t data = 0; uint32_t cnt = 0, maxc = 0;
    memcpy(&data, b, 8);
    memcpy(&cnt, b + 8, 4);
    memcpy(&maxc, b + 12, 4);
    if (!wse_is_heap(data) || cnt == 0 || cnt > 200000) return NO;
    if (maxc && (cnt > maxc + 8 || maxc > 2000000)) return NO;
    *dataOut = data; *countOut = cnt;
    return YES;
}

static BOOL wse_worldPosOK(const WSEVec3 *p)
{
    if (p->x != p->x || p->y != p->y || p->z != p->z) return NO;       // NaN
    if (p->x == 0.0f && p->y == 0.0f && p->z == 0.0f) return NO;
    if (fabsf(p->x) > 1000000.0f || fabsf(p->y) > 1000000.0f || fabsf(p->z) > 200000.0f) return NO;
    return YES;
}

// ---------------------------------------------------------------------------
// 1) 主镜像基址：扫 Mach-O 头（0xFEEDFACF + arm64 + MH_EXECUTE）
// ---------------------------------------------------------------------------

static BOOL wse_check_macho(uint64_t va)
{
    uint32_t h[4];
    if (!wse_rd(va, h, sizeof(h))) return NO;
    return h[0] == 0xFEEDFACF && h[1] == 0x0100000C && h[3] == 2;
}

BOOL WSEAutoFindImageBase(void)
{
    if (!gHasTarget) return NO;
    if (gGameImageBase && wse_check_macho(gGameImageBase)) return YES;
    gGameImageBase = 0;
    // slide 以 0x4000 对齐；先扫 256MB，再扫到 2GB
    for (int pass = 0; pass < 2 && !gGameImageBase; pass++) {
        uint64_t limit = pass == 0 ? 0x10000000ULL : 0x80000000ULL;
        for (uint64_t slide = 0; slide < limit; slide += 0x4000ULL) {
            if (wse_check_macho(0x100000000ULL + slide)) {
                gGameImageBase = 0x100000000ULL + slide;
                break;
            }
        }
    }
    return gGameImageBase != 0;
}

void WSESetGameImageBase(uint64_t imageBase) { gGameImageBase = imageBase; }
uint64_t WSEGameImageBase(void) { return gGameImageBase; }
uint64_t WSEGEngineSlot(void) { return gEngineSlot; }
uint64_t WSEWorldPtr(void) { return gWorld; }

// ---------------------------------------------------------------------------
// 2) GEngine 定位：GEngine → GameViewport(0x7D8) → World(0x70) → Level(0x30) → Actors(0x98)
// ---------------------------------------------------------------------------

static BOOL wse_chain_ok(uint64_t slot, uint64_t *worldOut, uint64_t *levelOut,
                         uint32_t *countOut, uint64_t *gvOut, uint64_t *giOut)
{
    uint64_t ge = 0, gv = 0, w = 0, l = 0, adata = 0;
    uint32_t cnt = 0;
    if (!wse_rd64(slot, &ge) || !wse_is_heap(ge)) return NO;
    if (!wse_rd64(ge + WSE_GO_UENGINE_GAMEVIEWPORT, &gv) || !wse_is_heap(gv)) return NO;
    if (!wse_rd64(gv + WSE_GO_GAMEVIEWPORT_WORLD, &w) || !wse_is_heap(w)) return NO;
    if (!wse_rd64(w + WSE_GO_UWORLD_PERSISTENT_LEVEL, &l) || !wse_is_heap(l)) return NO;
    if (!wse_rd64(l + WSE_GO_LEVEL_ACTORS, &adata) || !wse_is_heap(adata)) return NO;
    if (!wse_rd32(l + WSE_GO_LEVEL_ACTORS + 8, &cnt)) return NO;
    if (cnt == 0 || cnt > 200000) return NO;
    // 额外过滤：World → OwningGameInstance → LocalPlayers (1..8)
    uint64_t gi = 0, lpdata = 0; uint32_t lpn = 0;
    if (wse_rd64(w + WSE_GO_UWORLD_OWNING_GAME_INSTANCE, &gi) && wse_is_heap(gi)) {
        if (wse_rd64(gi + WSE_GO_GAMEINSTANCE_LOCAL_PLAYERS, &lpdata) &&
            wse_rd32(gi + WSE_GO_GAMEINSTANCE_LOCAL_PLAYERS + 8, &lpn)) {
            if (lpn == 0 || lpn > 8) return NO;
        }
    }
    *worldOut = w; *levelOut = l; *countOut = cnt;
    if (gvOut) *gvOut = gv;
    if (giOut) *giOut = gi;
    return YES;
}

static uint8_t gScanBuf[0x40000];   // 256 KB
static int gScanCands;

static uint64_t wse_scan_engine_region(uint64_t start, uint64_t end)
{
    for (uint64_t a = start; a < end; ) {
        uint64_t chunk = end - a;
        if (chunk > sizeof(gScanBuf)) chunk = sizeof(gScanBuf);
        int got = WSEKReadUser(&gTarget, a, gScanBuf, (size_t)chunk);
        if (got < (int)chunk) {
            // 该段有没映射的页：逐页读
            for (uint64_t pg = a; pg < a + chunk; pg += WSE_PAGE_SIZE) {
                int g2 = WSEKReadUser(&gTarget, pg, gScanBuf, (size_t)WSE_PAGE_SIZE);
                if (g2 < 16) continue;
                for (int off = 0; off + 8 <= g2; off += 8) {
                    uint64_t v; memcpy(&v, gScanBuf + off, 8);
                    if (!wse_is_heap(v)) continue;
                    if (++gScanCands > 30000) return 0;
                    uint64_t w, l, gg, gi; uint32_t c;
                    if (wse_chain_ok(pg + (uint64_t)off, &w, &l, &c, &gg, &gi)) return pg + (uint64_t)off;
                }
            }
            a += chunk;
            continue;
        }
        for (int off = 0; off + 8 <= got; off += 8) {
            uint64_t v; memcpy(&v, gScanBuf + off, 8);
            if (!wse_is_heap(v)) continue;
            if (++gScanCands > 30000) return 0;
            uint64_t w, l, gg, gi; uint32_t c;
            if (wse_chain_ok(a + (uint64_t)off, &w, &l, &c, &gg, &gi)) return a + (uint64_t)off;
        }
        a += chunk;
    }
    return 0;
}

BOOL WSEAutoFindGEngine(void)
{
    if (!gHasTarget || !WSEKernelIsReady()) return NO;
    if (!gGameImageBase && !WSEAutoFindImageBase()) return NO;

    uint64_t w = 0, l = 0, gg = 0, gi = 0; uint32_t c = 0;

    // 1) v1.25.0 基线
    if (wse_chain_ok(gGameImageBase + WSE_GO_GENGINE_HINT, &w, &l, &c, &gg, &gi)) {
        gEngineSlot = gGameImageBase + WSE_GO_GENGINE_HINT;
        gWorld = w; gLevel = l; gGameViewport = gg; gGameInstance = gi; gActorCount = c;
        return YES;
    }
    // 2) 扫 __DATA：先 64MB 窗口，再 256MB 窗口
    const uint64_t r0 = 0x08000000ULL, r1 = 0x0C000000ULL;
    gScanCands = 0;
    uint64_t slot = wse_scan_engine_region(gGameImageBase + r0, gGameImageBase + r1);
    if (!slot) {
        gScanCands = 0;
        slot = wse_scan_engine_region(gGameImageBase + 0x04000000ULL, gGameImageBase + 0x14000000ULL);
    }
    if (!slot) return NO;
    if (!wse_chain_ok(slot, &w, &l, &c, &gg, &gi)) return NO;
    gEngineSlot = slot;
    gWorld = w; gLevel = l; gGameViewport = gg; gGameInstance = gi; gActorCount = c;
    return YES;
}

// ---------------------------------------------------------------------------
// 3) 相机 / 世界坐标转屏幕
// ---------------------------------------------------------------------------

static BOOL wse_worldToScreen(const WSECamera *cam, WSEVec3 p, float *sx, float *sy)
{
    const float deg = 3.14159265358979323846f / 180.0f;
    float fov = cam->fov;
    if (fov < 1.0f || fov > 179.0f) fov = 90.0f;

    float P = cam->rotation.pitch * deg;
    float Y = cam->rotation.yaw * deg;
    float R = cam->rotation.roll * deg;
    float SP = sinf(P), CP = cosf(P), SY = sinf(Y), CY = cosf(Y);
    float SR = sinf(R), CR = cosf(R);

    // UE FRotationMatrix
    float fx = CP * CY, fy = CP * SY, fz = SP;
    float rx = SR * SP * CY - CR * SY;
    float ry = SR * SP * SY + CR * CY;
    float rz = -SR * CP;
    float ux = -(CR * SP * CY + SR * SY);
    float uy = CY * SR - CR * SP * SY;
    float uz = CR * CP;

    float dx = p.x - cam->location.x;
    float dy = p.y - cam->location.y;
    float dz = p.z - cam->location.z;

    float cz = dx * fx + dy * fy + dz * fz;
    if (cz <= 1.0f) return NO;
    float cx = dx * rx + dy * ry + dz * rz;
    float cy = dx * ux + dy * uy + dz * uz;

    float f = (gViewW * 0.5f) / tanf(fov * 0.5f * deg);
    if (f <= 0.0f) return NO;
    *sx = gViewW * 0.5f + (cx / cz) * f;
    *sy = gViewH * 0.5f - (cy / cz) * f;
    return YES;
}

static BOOL wse_readCameraFromPC(uint64_t pc, WSECamera *cam)
{
    if (!pc) return NO;
    uint64_t mgr = 0;
    if (!wse_rd64(pc + WSE_GO_PC_PLAYER_CAMERA_MANAGER, &mgr) || !wse_is_heap(mgr)) return NO;
    const uint64_t offs[3] = {
        WSE_GO_CAMMGR_CAMERA_CACHE_PRIVATE,
        WSE_GO_CAMMGR_CAMERA_CACHE,
        WSE_GO_CAMMGR_LASTFRAME_PRIVATE,
    };
    for (int i = 0; i < 3; i++) {
        uint64_t pov = mgr + offs[i] + WSE_GO_CAMCACHE_POV;
        float loc[3] = {0,0,0}, rot[3] = {0,0,0}, fov = 0, dfov = 0;
        if (!wse_rd(pov + WSE_GO_POV_LOCATION, loc, sizeof(loc))) continue;
        if (!wse_rd(pov + WSE_GO_POV_ROTATION, rot, sizeof(rot))) continue;
        wse_rdF32(pov + WSE_GO_POV_FOV, &fov);
        wse_rdF32(pov + WSE_GO_POV_DESIRED_FOV, &dfov);
        if (loc[0] == 0 && loc[1] == 0 && loc[2] == 0) continue;
        if (fabsf(loc[0]) > 1e7f || fabsf(loc[1]) > 1e7f || fabsf(loc[2]) > 1e7f) continue;
        if (rot[0] != rot[0] || rot[1] != rot[1] || rot[2] != rot[2]) continue;
        if (!(fov > 20.0f && fov < 170.0f)) {
            if (dfov > 20.0f && dfov < 170.0f) fov = dfov; else continue;
        }
        cam->location = (WSEVec3){ loc[0], loc[1], loc[2] };
        cam->rotation = (WSERot){ rot[0], rot[1], rot[2] };
        cam->fov = fov;
        return YES;
    }
    return NO;
}

// ---------------------------------------------------------------------------
// 4) 名字 / 兜底骨架
// ---------------------------------------------------------------------------

static void wse_readFString(uint64_t va, char *out, size_t outSize)
{
    if (outSize) out[0] = 0;
    uint8_t b[16];
    if (!wse_rd(va, b, sizeof(b))) return;
    uint64_t data = 0; int32_t count = 0;
    memcpy(&data, b, 8);
    memcpy(&count, b + 8, 4);
    if (!wse_is_heap(data) || count <= 0 || count > 40) return;
    uint16_t w[40];
    if (!wse_rd(data, w, (size_t)count * 2)) return;
    NSString *s = [[NSString alloc] initWithCharacters:(const unichar *)w length:(NSUInteger)count];
    const char *utf8 = s.UTF8String;
    if (!utf8) return;
    strncpy(out, utf8, outSize - 1);
    out[outSize - 1] = 0;
}

static void wse_setBoneVertex(WSEEntity *e, const WSECamera *cam, int slot, WSEVec3 wp)
{
    if (slot < 0 || slot >= WSE_MAX_BONES) return;
    float sx = 0, sy = 0;
    if (!wse_worldToScreen(cam, wp, &sx, &sy)) return;
    e->boneX[slot] = sx; e->boneY[slot] = sy; e->boneValid[slot] = 1;
}

// 按人体比例从脚底位置拼 16 点骨架（厘米，Z 向上）
static void wse_fallbackSkeleton(WSEEntity *e, const WSECamera *cam, WSEVec3 f)
{
    wse_setBoneVertex(e, cam, 0, (WSEVec3){ f.x,        f.y, f.z + 168 });
    wse_setBoneVertex(e, cam, 1, (WSEVec3){ f.x,        f.y, f.z + 152 });
    wse_setBoneVertex(e, cam, 2, (WSEVec3){ f.x,        f.y, f.z + 128 });
    wse_setBoneVertex(e, cam, 3, (WSEVec3){ f.x,        f.y, f.z + 98 });
    wse_setBoneVertex(e, cam, 4, (WSEVec3){ f.x - 20,   f.y, f.z + 146 });
    wse_setBoneVertex(e, cam, 5, (WSEVec3){ f.x - 30,   f.y, f.z + 118 });
    wse_setBoneVertex(e, cam, 6, (WSEVec3){ f.x - 34,   f.y, f.z + 92 });
    wse_setBoneVertex(e, cam, 7, (WSEVec3){ f.x + 20,   f.y, f.z + 146 });
    wse_setBoneVertex(e, cam, 8, (WSEVec3){ f.x + 30,   f.y, f.z + 118 });
    wse_setBoneVertex(e, cam, 9, (WSEVec3){ f.x + 34,   f.y, f.z + 92 });
    wse_setBoneVertex(e, cam, 10, (WSEVec3){ f.x - 10,  f.y, f.z + 98 });
    wse_setBoneVertex(e, cam, 11, (WSEVec3){ f.x - 11,  f.y, f.z + 52 });
    wse_setBoneVertex(e, cam, 12, (WSEVec3){ f.x - 11,  f.y, f.z + 5 });
    wse_setBoneVertex(e, cam, 13, (WSEVec3){ f.x + 10,  f.y, f.z + 98 });
    wse_setBoneVertex(e, cam, 14, (WSEVec3){ f.x + 11,  f.y, f.z + 52 });
    wse_setBoneVertex(e, cam, 15, (WSEVec3){ f.x + 11,  f.y, f.z + 5 });
}

// ---------------------------------------------------------------------------
// 5) 对外 API
// ---------------------------------------------------------------------------

void WSEESPSetTarget(const WSEProcRef *proc)
{
    if (proc && proc->proc) { gTarget = *proc; gHasTarget = YES; }
    else { memset(&gTarget, 0, sizeof(gTarget)); gHasTarget = NO; }
    gGameImageBase = 0; gEngineSlot = 0; gWorld = gLevel = 0;
    gLocalPC = gLocalPawn = 0; gSelfCamp = -999999; gHasCamera = NO; gEntityCount = 0;
}

BOOL WSEESPHasTarget(void) { return gHasTarget; }

void WSEESPSetViewport(float width, float height)
{
    if (width > 0) gViewW = width;
    if (height > 0) gViewH = height;
}

const WSEEntity *WSEESPEntities(int *countOut)
{
    if (countOut) *countOut = gEntityCount;
    return gEntities;
}

WSECamera WSEESPLastCamera(void) { return gCamera; }
BOOL WSEESPHasCamera(void) { return gHasCamera; }
const char *WSEESPDiag(void) { return gDiag; }

int WSEESPReadOnce(void)
{
    if (!gHasTarget || !WSEKernelIsReady()) return -1;
    if (!gGameImageBase && !WSEAutoFindImageBase()) {
        snprintf(gDiag, sizeof(gDiag), "找不到游戏主镜像（Mach-O 头）— 先点「进程」看 CodeV 在不在");
        return -1;
    }
    if (!gEngineSlot && !WSEAutoFindGEngine()) {
        snprintf(gDiag, sizeof(gDiag), "GEngine 未定位（基址 0x%llx）— 可能游戏版本偏移变了",
                 (unsigned long long)gGameImageBase);
        return -1;
    }

    uint64_t w = 0, l = 0, gv = 0, gi = 0; uint32_t ac = 0;
    if (!wse_chain_ok(gEngineSlot, &w, &l, &ac, &gv, &gi)) {
        gEngineSlot = 0;                       // 地图切换/重载后重新扫
        if (!WSEAutoFindGEngine()) return -1;
        if (!wse_chain_ok(gEngineSlot, &w, &l, &ac, &gv, &gi)) return -1;
    }
    gWorld = w; gLevel = l; gGameViewport = gv; gGameInstance = gi; gActorCount = ac;

    // ---- 本机 PlayerController ----
    uint64_t pc = 0;
    uint64_t giUse = gi;
    if (!giUse) wse_rd64(w + WSE_GO_UWORLD_OWNING_GAME_INSTANCE, &giUse);
    if (giUse && wse_is_heap(giUse)) {
        uint64_t lpData = 0; uint32_t lpCnt = 0;
        if (wse_rdTArray(giUse + WSE_GO_GAMEINSTANCE_LOCAL_PLAYERS, &lpData, &lpCnt) && lpCnt >= 1) {
            uint64_t lp0 = 0;
            if (wse_rd64(lpData, &lp0) && wse_is_heap(lp0)) {
                wse_rd64(lp0 + WSE_GO_LOCALPLAYER_PLAYERCONTROLLER, &pc);
            }
        }
    }
    if (!pc && gv) {
        uint64_t gi2 = 0;
        if (wse_rd64(gv + WSE_GO_GAMEVIEWPORT_GAMEINSTANCE, &gi2) && wse_is_heap(gi2)) {
            uint64_t lpData = 0; uint32_t lpCnt = 0;
            if (wse_rdTArray(gi2 + WSE_GO_GAMEINSTANCE_LOCAL_PLAYERS, &lpData, &lpCnt) && lpCnt >= 1) {
                uint64_t lp0 = 0;
                if (wse_rd64(lpData, &lp0) && wse_is_heap(lp0)) {
                    wse_rd64(lp0 + WSE_GO_LOCALPLAYER_PLAYERCONTROLLER, &pc);
                }
            }
        }
    }
    gLocalPC = pc;
    if (pc) {
        uint64_t pawn = 0;
        if (wse_rd64(pc + WSE_GO_PC_ACKNOWLEDGED_PAWN, &pawn) && wse_is_heap(pawn)) {
            gLocalPawn = pawn;
            uint32_t camp = 0;
            if (wse_rd32(pawn + WSE_GO_ASG_BASEPAWN_CAMPID, &camp)) gSelfCamp = (int)camp;
        }
    }

    // ---- 相机 ----
    WSECamera cam;
    if (!wse_readCameraFromPC(pc, &cam)) {
        snprintf(gDiag, sizeof(gDiag), "读不到相机（pc=0x%llx world=0x%llx actor=%u）",
                 (unsigned long long)pc, (unsigned long long)w, ac);
        return -1;
    }
    gCamera = cam; gHasCamera = YES;

    // ---- Actors ----
    uint64_t actorsData = 0; uint32_t actorsCnt = 0;
    if (!wse_rdTArray(l + WSE_GO_LEVEL_ACTORS, &actorsData, &actorsCnt)) {
        snprintf(gDiag, sizeof(gDiag), "Actors 数组读不到（level=0x%llx）", (unsigned long long)l);
        return -1;
    }
    uint32_t n = actorsCnt;
    if (n > WSE_MAX_ACTORS) n = WSE_MAX_ACTORS;

    int count = 0, hits = 0, campSkips = 0, deadSkips = 0;
    for (uint32_t i = 0; i < n && count < WSE_MAX_PLAYERS; i++) {
        uint64_t actor = 0;
        if (!wse_rd64(actorsData + (uint64_t)i * 8, &actor) || !wse_is_heap(actor)) continue;
        if (gLocalPawn && actor == gLocalPawn) continue;

        // 骨骼网格：先 MasterCoreMeshComp(0xE28)，再 ACharacter::Mesh(0x328)
        uint64_t mesh = 0;
        if (!wse_rd64(actor + WSE_GO_ASG_MASTER_CORE_MESH, &mesh) || !wse_is_heap(mesh)) {
            if (!wse_rd64(actor + WSE_GO_CHARACTER_MESH, &mesh) || !wse_is_heap(mesh)) continue;
        }
        hits++;

        // 阵营：自己人跳过
        uint32_t camp = 0;
        if (wse_rd32(actor + WSE_GO_ASG_BASEPAWN_CAMPID, &camp) &&
            gSelfCamp != -999999 && (int)camp == gSelfCamp) {
            campSkips++; continue;
        }

        // 血量（GAS：ASC → AttributeBasic → Health）
        float hp = -1, hpMax = -1;
        uint64_t asc = 0, basic = 0;
        if (wse_rd64(actor + WSE_GO_ASG_ASC, &asc) && wse_is_heap(asc) &&
            wse_rd64(asc + WSE_GO_ASC_ATTR_BASIC, &basic) && wse_is_heap(basic)) {
            wse_rdF32(basic + WSE_GO_BASIC_HEALTH, &hp);
            wse_rdF32(basic + WSE_GO_BASIC_HEALTH_MAX, &hpMax);
        }
        if (hp == 0.0f) { deadSkips++; continue; }      // 死透了
        if (!(hp >= 0.0f) || !(hp <= 100000.0f)) { hp = -1; hpMax = -1; }

        // 坐标：RootComponent → ComponentToWorld(0x100) 的 Translation(+0x10)；不行退回 RelativeLocation(0x134)
        uint64_t root = 0;
        if (!wse_rd64(actor + WSE_GO_ACTOR_ROOT_COMPONENT, &root) || !wse_is_heap(root)) continue;
        WSEVec3 loc = {0, 0, 0};
        if (!wse_rdVec3(root + WSE_GO_SCENECOMP_CTW + 0x10, &loc) || !wse_worldPosOK(&loc)) {
            if (!wse_rdVec3(root + WSE_GO_SCENECOMP_REL_LOCATION, &loc) || !wse_worldPosOK(&loc)) continue;
        }

        float dx = loc.x - cam.location.x, dy = loc.y - cam.location.y, dz = loc.z - cam.location.z;
        float dist = sqrtf(dx * dx + dy * dy + dz * dz) / 100.0f;
        if (dist < 1.0f || dist > 1500.0f) continue;

        WSEEntity *e = &gEntities[count];
        memset(e, 0, sizeof(*e));
        e->valid = 1;
        e->distance = dist;
        e->world = loc;
        e->health = hp;
        e->maxHealth = hpMax;

        // 名字（PlayerState + 0x3A0 FString）
        uint64_t ps = 0;
        if (wse_rd64(actor + WSE_GO_PAWN_PLAYER_STATE, &ps) && wse_is_heap(ps)) {
            wse_readFString(ps + WSE_GO_PLAYERSTATE_NAME, e->name, sizeof(e->name));
        }

        // 框
        float tx = 0, ty = 0, bx = 0, by = 0;
        if (wse_worldToScreen(&cam, (WSEVec3){ loc.x, loc.y, loc.z + 168.0f }, &tx, &ty) &&
            wse_worldToScreen(&cam, (WSEVec3){ loc.x, loc.y, loc.z + 4.0f }, &bx, &by)) {
            e->boxTopX = tx; e->boxTopY = ty;
            e->boxBottomX = bx; e->boxBottomY = by;
            e->onScreen = 1;
        }
        wse_fallbackSkeleton(e, &cam, loc);
        count++;
    }

    gEntityCount = count;
    gLastScanActors = (int)n; gLastMeshHits = hits; gLastCampSkips = campSkips; gLastDeadSkips = deadSkips;
    snprintf(gDiag, sizeof(gDiag),
             "基址0x%llx GEng0x%llx 世界0x%llx 相机(%.0f,%.0f,%.0f) FOV%.0f | actor %u→人形%d 队%d 死%d → %d 个目标",
             (unsigned long long)gGameImageBase, (unsigned long long)gEngineSlot,
             (unsigned long long)gWorld, cam.location.x, cam.location.y, cam.location.z, cam.fov,
             ac, hits, campSkips, deadSkips, count);
    return count;
}

// ---------------------------------------------------------------------------
// 演示数据（不读游戏）
// ---------------------------------------------------------------------------

void WSEESPInjectDemo(void)
{
    gHasCamera = YES;
    gCamera.location = (WSEVec3){ 0, 0, 150 };
    gCamera.rotation = (WSERot){ 0, 0, 0 };
    gCamera.fov = 90;
    gEntityCount = 2;
    const WSEVec3 feet[2] = { { 420, 80, 0 }, { 560, -180, 0 } };
    const char *names[2] = { "DEMO-1", "DEMO-2" };
    for (int i = 0; i < 2; i++) {
        WSEEntity *e = &gEntities[i];
        memset(e, 0, sizeof(*e));
        e->valid = 1;
        e->distance = feet[i].x / 100.0f;
        e->world = feet[i];
        e->health = 87; e->maxHealth = 100;
        strncpy(e->name, names[i], sizeof(e->name) - 1);
        wse_fallbackSkeleton(e, &gCamera, feet[i]);
        float tx = 0, ty = 0, bx = 0, by = 0;
        if (wse_worldToScreen(&gCamera, (WSEVec3){ feet[i].x, feet[i].y, feet[i].z + 168 }, &tx, &ty) &&
            wse_worldToScreen(&gCamera, feet[i], &bx, &by)) {
            e->boxTopX = tx; e->boxTopY = ty;
            e->boxBottomX = bx; e->boxBottomY = by;
            e->onScreen = 1;
        }
    }
    snprintf(gDiag, sizeof(gDiag), "演示数据：2 个假实体");
}

void WSEESPResetDemo(void)
{
    gEntityCount = 0;
    gHasCamera = NO;
}
