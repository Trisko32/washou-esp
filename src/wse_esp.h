// 强哥 · 瓦手（无畏契约：源能行动）骨骼透视 —— UE4 实体读取 + 世界坐标转屏幕

#ifndef WSE_ESP_H
#define WSE_ESP_H

#import <Foundation/Foundation.h>
#import "wse_kernel.h"
#include <stdint.h>

#ifndef WSE_MAX_PLAYERS
#define WSE_MAX_PLAYERS 64
#endif
#ifndef WSE_MAX_BONES
#define WSE_MAX_BONES   16
#endif

typedef struct { float x, y, z; } WSEVec3;
typedef struct { float pitch, yaw, roll; } WSERot;

typedef struct {
    int valid;
    int onScreen;
    char name[33];
    float distance;
    float health, maxHealth;
    WSEVec3 world;
    float boxTopX, boxTopY;
    float boxBottomX, boxBottomY;
    float boneX[WSE_MAX_BONES];
    float boneY[WSE_MAX_BONES];
    uint8_t boneValid[WSE_MAX_BONES];
} WSEEntity;

typedef struct {
    WSEVec3 location;
    WSERot rotation;
    float fov;
} WSECamera;

void WSESetGameImageBase(uint64_t imageBase);
uint64_t WSEGameImageBase(void);
BOOL WSEAutoFindImageBase(void);

BOOL WSEAutoFindGEngine(void);
uint64_t WSEGEngineSlot(void);
uint64_t WSEWorldPtr(void);

void WSEESPSetTarget(const WSEProcRef *proc);
BOOL WSEESPHasTarget(void);

void WSEESPSetViewport(float width, float height);

int WSEESPReadOnce(void);
const WSEEntity *WSEESPEntities(int *countOut);

WSECamera WSEESPLastCamera(void);
BOOL WSEESPHasCamera(void);

const char *WSEESPDiag(void);

void WSEESPInjectDemo(void);
void WSEESPResetDemo(void);

#endif
