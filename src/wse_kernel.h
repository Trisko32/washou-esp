// 强哥 · 瓦手骨骼透视 —— 内核读写 / 进程枚举 / 跨进程地址转换

#ifndef WSE_KERNEL_H
#define WSE_KERNEL_H

#import <Foundation/Foundation.h>
#include <stdint.h>

typedef struct {
    uint64_t proc;
    uint64_t task;
    uint32_t pid;
    char name[17];
} WSEProcRef;

BOOL WSEKernelIsReady(void);
uint64_t WSEKSym(uint64_t staticAddress);
int WSEKRead(uint64_t kaddr, void *buf, size_t len);
uint64_t WSEKRead64(uint64_t kaddr);
uint32_t WSEKRead32(uint64_t kaddr);
uint64_t WSEKReadPtr(uint64_t kaddr);
int WSEKListProcs(WSEProcRef *out, int maxCount);
BOOL WSEKFindProcByName(const char *name, WSEProcRef *out);
BOOL WSEKFindProcByPid(uint32_t pid, WSEProcRef *out);
BOOL WSEKTranslateUserVA(const WSEProcRef *proc, uint64_t va, uint64_t *kaddrOut);
int WSEKReadUser(const WSEProcRef *proc, uint64_t va, void *buf, size_t len);
int WSEKWriteUser(const WSEProcRef *proc, uint64_t va, const void *buf, size_t len);

#endif
