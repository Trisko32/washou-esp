// 强哥 · 瓦手（无畏契约：源能行动）骨骼透视 —— 可调配置
#ifndef WSE_CONFIG_H
#define WSE_CONFIG_H

// ===== 面板与界面文字 =====
#define WSE_PANEL_TITLE      @"强哥 · 瓦手骨骼"
#define WSE_WATERMARK        @"强哥 · 瓦手"
#define WSE_BUTTON_OPEN      @"强哥 · 瓦手骨骼"

// 目标进程名（无畏契约手游 iOS 进程名是 CodeV，模块 CodeV.app/CodeV）
#define WSE_TARGET_PROC_NAME "CodeV"

// ===== 功能开关（1 开 / 0 关）=====
#define WSE_ENABLE_SKELETON   1
#define WSE_ENABLE_NAMES      1
#define WSE_ENABLE_DISTANCE   1
#define WSE_ENABLE_HP_BAR     1
#define WSE_ENABLE_RADAR      1
#define WSE_ENABLE_HEAD_DOT   1

// ===== 颜色（0.0 ~ 1.0）=====
#define WSE_COLOR_ENEMY_R 0.96f
#define WSE_COLOR_ENEMY_G 0.22f
#define WSE_COLOR_ENEMY_B 0.22f
#define WSE_COLOR_TEXT_R  1.00f
#define WSE_COLOR_TEXT_G  1.00f
#define WSE_COLOR_TEXT_B  1.00f
#define WSE_COLOR_RADAR_R 0.10f
#define WSE_COLOR_RADAR_G 0.90f
#define WSE_COLOR_RADAR_B 0.45f

// ===== 线条 / 文字 =====
#define WSE_LINE_WIDTH        1.6f
#define WSE_LINE_WIDTH_HEAD   1.8f
#define WSE_HEAD_RADIUS       3.0f
#define WSE_FONT_SIZE         11.0f
#define WSE_RADAR_SIZE        128.0f
#define WSE_RADAR_RANGE       120.0f

// ===== 读取频率 / 防封 =====
#define WSE_REFRESH_HZ        4
#define WSE_REFRESH_JITTER_MS 350
#define WSE_MAX_PLAYERS       64
#define WSE_MAX_BONES         16
#define WSE_READ_CHUNK        0x1000
#define WSE_MAX_ACTORS        6000

#endif
