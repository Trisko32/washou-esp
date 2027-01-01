# 瓦手骨骼 · Terminus 内核读写版（无畏契约：源能行动 iOS）

不是演示：**从内核读 CodeV 进程内存**，走 UE4 `GEngine → GameViewport → World → Level → Actors`，
用游戏相机做世界坐标转屏幕，在 App 里画真实对局的方框 / 骨骼 / 血条 / 名字 / 距离 / 雷达。

- 目标：`com.tencent.tmgp.codev`（无畏契约：源能行动），进程名 **CodeV**，UE4
- 设备：iPhone 17 Pro Max（iPhone18,2）/ iOS 27.2.1（24B156）—— Terminus KRW（ANE）
- 偏移：无畏契约 iOS v1.25.0 公开 dump；**主镜像基址与 GEngine 都是运行时自动扫**（v1.26 也能碰）
- 编译：GitHub Actions（push 触发）→ Release 里 `WashouESP-unsigned.ipa`
- 安装：全能签导入 → 用证书签名 → 安装；打开点 `RUN TESTS` 等 PASS，再点「强哥 · 瓦手骨骼」

## 使用（真机）

1. 全能签导入 `WashouESP-unsigned.ipa` → 签名 → 安装（显示名 Terminus）。
2. 打开 App → `RUN TESTS` → 等 `PASS`（KASLR / KRW 就绪）。
3. 点「强哥 · 瓦手骨骼」→ 面板：**进程**（看列表里有没有 `CodeV`）→ **选 CodeV** → **定位**（自动找基址 + GEngine）→ **刷新** / 开 **自动**。
4. 进对局看日志：`基址… GEng… 世界… actor 1234→人形 8 队 2 死 0 → 6 个目标`。

## 改 UI / 开关

全在 `src/wse_config.h`：`WSE_PANEL_TITLE`、`WSE_WATERMARK`、`WSE_COLOR_*`、`WSE_LINE_WIDTH`、
`WSE_FONT_SIZE`、`WSE_ENABLE_*`、`WSE_REFRESH_HZ`、`WSE_RADAR_RANGE`。

## 版本漂移

v1.25.0 基线：`GEngine 0x0A1549F8`、`GObjects 0x0A0B2488`、`GNames 0x09EB4C10`（相对 __TEXT）。
1.26 若漂了：「定位」自动扫 `base+0x08000000..0x0C000000` 与 `0x04000000..0x14000000` 做链校验；
再找不到就得用 iOS-Dumper-7 / MobileDumper-7 对新版重新 dump，改 `src/wse_offsets.h`。

## 已知边界

- 只在 App 内全屏绘制（和三角洲「强哥骨骼」同款）；叠到游戏画面上要接 SpringBoard RemoteCall overlay（下一步）。
- 不搞预测/压枪；队伍只做 CampID 过滤。
