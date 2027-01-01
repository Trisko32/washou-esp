// 强哥 · 瓦手骨骼 —— 偏移表
// 内核：iPhone18,2 / 24B156（Terminus 已验证）
// 游戏：无畏契约：源能行动（com.tencent.tmgp.codev，进程 CodeV）iOS v1.25.0 UE4 偏移

#ifndef WSE_OFFSETS_H
#define WSE_OFFSETS_H

// ---- 内核偏移 iPhone18,2 / 24B156 ----
#define WSE_K_STATIC_BASE            0xfffffe000700c000ULL
#define WSE_K_ALLPROC_STATIC         0xfffffe000b7f4940ULL
#define WSE_K_PROC_LIST_NEXT         0x0
#define WSE_K_PROC_PID               0x60
#define WSE_K_PROC_COMM              0x56d
#define WSE_K_PROC_TASK              0x768
#define WSE_K_TASK_MAP               0x28
#define WSE_K_VM_MAP_PMAP            0x58
#define WSE_K_PMAP_TTE               0x0
#define WSE_K_PMAP_TTEP              0x8
#define WSE_K_PMAP_MIN               0x10
#define WSE_K_PMAP_MAX               0x18
#define WSE_K_PMAP_PT_ATTR           0x20

#define WSE_PAGE_SHIFT               14
#define WSE_PAGE_SIZE                (1ULL << WSE_PAGE_SHIFT)
#define WSE_PAGE_MASK                (WSE_PAGE_SIZE - 1)
#define WSE_TABLE_ADDR_MASK          0x0000fffffffff000ULL

// ---- 无畏契约手游 iOS v1.25.0 ----
#define WSE_GO_GENGINE_HINT          0x0A1549F8ULL
#define WSE_GO_GOBJECTS_HINT         0x0A0B2488ULL
#define WSE_GO_GNAMES_HINT           0x09EB4C10ULL

#define WSE_GO_UENGINE_GAMEVIEWPORT        0x07D8
#define WSE_GO_UENGINE_OWNINGGAMEINSTANCE  0x218
#define WSE_GO_GAMEVIEWPORT_WORLD          0x70
#define WSE_GO_GAMEVIEWPORT_GAMEINSTANCE   0x78

#define WSE_GO_UWORLD_PERSISTENT_LEVEL     0x30
#define WSE_GO_UWORLD_OWNING_GAME_INSTANCE 0x220
#define WSE_GO_UWORLD_GAMESTATE            0x2E8
#define WSE_GO_LEVEL_ACTORS                0x98

#define WSE_GO_ACTOR_ROOT_COMPONENT        0x198
#define WSE_GO_ACTOR_OWNER                 0x140
#define WSE_GO_PAWN_PLAYER_STATE           0x2E8
#define WSE_GO_PAWN_CONTROLLER             0x300
#define WSE_GO_CHARACTER_MESH              0x328
#define WSE_GO_ASG_MASTER_CORE_MESH        0xE28
#define WSE_GO_ASG_BASEPAWN_CAMPID         0x6A0
#define WSE_GO_ASG_PLAYERSTATE_CAMPID      0x4C0
#define WSE_GO_PLAYERSTATE_NAME            0x3A0
#define WSE_GO_PLAYERSTATE_SCORE           0x2C8

#define WSE_GO_PC_PLAYER_CAMERA_MANAGER    0x360
#define WSE_GO_PC_ACKNOWLEDGED_PAWN        0x348
#define WSE_GO_CAMMGR_CAMERA_CACHE_PRIVATE 0x1BD0
#define WSE_GO_CAMMGR_LASTFRAME_PRIVATE    0x21E0
#define WSE_GO_CAMMGR_CAMERA_CACHE         0x340
#define WSE_GO_CAMMGR_LASTFRAME_CACHE      0x950
#define WSE_GO_CAMMGR_VIEW_TARGET          0x0F60
#define WSE_GO_CAMCACHE_POV                0x10
#define WSE_GO_POV_LOCATION                0x00
#define WSE_GO_POV_ROTATION                0x18
#define WSE_GO_POV_FOV                     0x24
#define WSE_GO_POV_DESIRED_FOV             0x28

#define WSE_GO_GAMEINSTANCE_LOCAL_PLAYERS      0x38
#define WSE_GO_LOCALPLAYER_PLAYERCONTROLLER    0x30

#define WSE_GO_SCENECOMP_CTW               0x100
#define WSE_GO_SCENECOMP_REL_LOCATION      0x134
#define WSE_GO_SKELMESH_CST                0x820
#define WSE_GO_SKELMESH_BST                0x810
#define WSE_GO_SKINNED_SKELETAL_MESH       0x550
#define WSE_GO_MESH_MASTER_POSE            0x558

#define WSE_GO_ASG_ASC                     0x6E8
#define WSE_GO_ASC_ATTR_BASIC              0x20F8
#define WSE_GO_ASC_ATTR_PAWN               0x2100
#define WSE_GO_BASIC_HEALTH                0xD8
#define WSE_GO_BASIC_HEALTH_MAX            0x170
#define WSE_GO_BASIC_SHIELD                0x1A0
#define WSE_GO_BASIC_SHIELD_MAX            0x218

#endif
