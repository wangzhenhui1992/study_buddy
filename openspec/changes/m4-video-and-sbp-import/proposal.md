# Proposal

## Why

M0–M3 已完整落地内容校验工具链、离线 RPG 养成经济循环、11 种互动题型与 5 大轻游戏外壳、错题 5 阶 SRS 自动清雾、日常/周任务与 20 分钟护眼节奏，以及家长门禁、本地学情报告与 `.sbk` 原子备份恢复。但两大决定产品走向「1–5 年级全学科可持续扩充」的关键能力尚未打通：一是启航内容包中已就绪的离线微课视频（`vid.g1s1.math.u01_add10_story`）与未来渲染好的离线 MP4 尚无播放器与中段暂停互动小问引擎；二是主 APK 目前仅能读取内置启航包，家长尚无法在断网平板上安全验真、导入、升级或卸载由 `tools/content-kit` 打包的外部 `.sbp` 扩展内容包。在 **M4** 里程碑中，我们将彻底打通离线微课视频双模式播放与 `.sbp` 外部内容包多包合并运行时，同时顺手收敛 M3 QA 遗留的 4 项非阻塞小优化。

## What Changes

- **对应里程碑**：`M4`（离线微课视频播放器 + 外部 `.sbp` 内容包离线导入与多包合并运行时，见 `docs/ROADMAP.md`）。
- **离线微课视频播放器与中段暂停互动小问（`/videos` & `/video/:videoId`）**：
  - 严格对齐 `content-spec/schemas/video-lesson.schema.json` 与 `content-spec/VIDEO_AND_AUDIO_SPEC.md`，构建纯 Dart 微课播放状态机 `VideoLessonSessionFsm` 与双模式离线播放引擎：
    - **离线 MP4 模式**：当微课 `production_status` 为 `rendered`/`verified` 且本地 MP4（内置资产或外部 `.sbp` 本地文件）真实存在时，经可测试抽象 `VideoPlaybackDriver` + 官方 `video_player` 离线播放，叠加 UTF-8 WebVTT 同步大字字幕（无 `.vtt` 文件时自动由 `scenes[]` 合成字幕）、分段进度条与 `>= 56dp` 大按钮播控（严禁任何网络视频源构造器）。
    - **分镜图文 + 语音降级模式**：当 `production_status` 为 `storyboard_ready`/`assets_generated`（如启航包 `vid.g1s1.math.u01_add10_story`）、本地缺少 MP4 文件或原生解码初始化失败且 `fallback_slideshow_ready == true` 时，自动按 `scenes[]` 逐镜展示绘本画面（`PackArtworkView` 优先加载 `frame_asset` 并无缝降级至自绘绘本场景）、`on_screen_text`、1–2 年级默认拼音、分段进度条，并调用 `AudioVoiceService.speak(narration)` 离线朗读旁白（含 Audio Ducking 闪避与 `sfx_cue` 音效），支持播放/暂停/重听/上下镜切换；`draft_script` 草稿自动隐藏不向儿童展示。
  - **中段暂停互动小问（`pause_check`）**：抵达 `beat_type == "pause_check"` 且含 `pause_question_id` 的分镜时自动暂停，弹出嵌入式互动小问（直接复用 `QuestionInteractionPanel` 支持全 11 题型、`HintLadderPanel` 3 级不剧透提示与温和错因反馈），答错温和鼓励并可选记入错题本，答对庆祝后无缝恢复播放至完结。
  - **完结结算与儿童入口**：播放完结后原子发放轻量探索 XP/星尘、温和更新 `kp_mastery`、写入 `session_logs`（`scenario_type: "video_lesson"`）、联动日/周 `preview` 任务与自动签到，并全程接入 `PacingNotifier.setInActivePlaySession(true/false)` 护眼与每日上限体面收尾守卫；在预习侦察页（`PreviewGuideHubScreen`）与主岛探索坞提供便捷「微课剧场」入口（`1024×600` & `1280×800` 横屏零溢出）。
- **家长端离线 `.sbp` 内容包验真/安装/升级/卸载 + 多包合并运行时索引**：
  - 新增纯 Dart `SbpArchiveCodec`（复用既有 `archive` + `crypto`，100% 比特兼容 `tools/content-kit/src/packager.mjs` 产出的 `sbp.checksums.json` v1.0 格式）：防 Zip-Slip、解压大小上限防炸弹、校验 `sbp_version == "1.0"`、逐文件核验 `sha256:<hex>`（拦截篡改、缺失、未登记多余文件及 `pack_id`/`pack_version` 漂移），并联动增强版 `PackParser` + `PackSecurityGuard` 完成全 9 文件跨引用闭环（含 `dependencies` 前置依赖检查、微课时间轴与 `pause_question_id`、剧情 DAG 无环可达终局、L1/L2 防剧透、零外链、铁匠铺 `guaranteed_success: true`、商城纯 `stardust` 校验）。
  - 新增双端 `ExternalPackStore`（IO 端解压原子安装至 `<appDocDir>/installed_packs/<pack_id>/`，升级使用临时目录 + `.rollback` 无损回滚；Web 端持久化于 `WebLocalGameStore` 外部包快照区），复用既有 `installed_packs` 表（`source: "external_sbp"`，Drift 保持 `schemaVersion = 2` 不破表），补充 `ProfileRepository.deleteInstalledPack`；严禁覆盖/卸载 `builtin` 启航包，严禁卸载被其他已安装包依赖的包，卸载后完整保留历史 `kp_mastery`/`dungeon_progress`/`mistake_records` 不丢进度。
  - 新增多包合并只读索引 `LoadedContentPack.merge`，合并内置启航包与全部已安装外部 `.sbp` 包（涵盖多年级岛屿、单元、KP、资料、题库、副本、微课、剧情、伙伴/奖励、铁匠铺与商城），保留每个实体的所属 `packId` 与资产根定位 `PackLocation`（供 `PackArtworkView`、`AudioVoiceImpl`、`VideoPlaybackDriver` 透明读取外部本地文件/内存资产）；当合并索引含多座岛屿时，`IslandMapScreen` 自动呈现大按钮岛屿切换选择器。
  - 在受 Parent Gate 保护的 `/parent` 家长中心新增第 4 标签页「内容包管理」：查看已安装包列表（内置标记不可删，外部显示版本/年级/学科与二次确认卸载）、扫描本地目录 `.sbp` 文件及按路径/字节离线导入（展示校验摘要与精准中文安全拦截原因），导入/升级/卸载后自动刷新全量 `AppGameState` 立即可见新内容。
  - 建立跨工具链互操作自动化测试：直接使用 `tools/content-kit` 或严格对齐 `packager.mjs` 规范生成含新单元、新副本、新微课（含 `pause_check`）的外部 `.sbp` 扩展包，验证离线导入 → 儿童端立即可见并游玩微课与副本 → 冷重启仍保留 → 卸载后干净移除且历史进度零丢失。
- **顺手落地 M3 QA 4 项非阻塞优化**：
  1. `GameSessionController.build()` 优先通过 `activeStorageBundleProvider` 复用 `reopenedStorageBundleProvider`，防止 `.sbk` 恢复后误读旧库句柄；
  2. `TreehouseScreen` 空槽位 `emptyHint` 去除启航包示例装备/摆件名称，改为面向 1–5 年级多内容包的通用引导文案；
  3. `StarlightShopEngine.computeDiscountedPrice` 对原价 `> 0` 商品折后保底 `>= 1` 星尘（原价 `0` 仍为 `0`）；
  4. `app/test/data/drift_database_test.dart` 在测试中临时开启 `driftRuntimeOptions.dontWarnAboutMultipleDatabases` 消除多实例警告日志噪声。

### Scope 边界

- **In Scope**：
  - 离线微课双模式播放引擎（`VideoLessonSessionFsm`、`WebVttParser`、`VideoPlaybackDriver` + 官方 `video_player` 仅本地文件/资产模式、分镜绘本+语音自动降级）、中段暂停互动小问（复用 `QuestionInteractionPanel` + 3 级提示）、`/videos` & `/video/:videoId` 页面与预习/主岛入口、完结结算与护眼守卫接入。
  - 纯 Dart `SbpArchiveCodec`（100% 比特兼容 `tools/content-kit/src/packager.mjs`）、双端 `ExternalPackStore` 原子安装/升级回滚/卸载、`LoadedContentPack.merge` 多包合并索引与多来源本地资源解析、`IslandMapScreen` 多岛屿切换器、`/parent` 第 4 标签页「内容包管理」与跨工具链互操作测试。
  - M3 QA 4 项非阻塞小优化；Drift 保持 `schemaVersion = 2` 不破表。
- **Out of Scope（留给 M5）**：
  - 1–5 年级全学科新内容包批量编写与生产、真机全机型性能 Profiler 调优与签名 Release APK 分发 → **M5**。
  - 任何在线下载商店、云端内容分发或联网视频流播放（永久禁止）。

### 儿童安全与离线可用性检查

- **100% 本地离线与零网络权限**：仅评估引入官方 `video_player`（ExoPlayer/Media3 后端，仅开放 `.file(...)` 与 `.asset(...)` 离线构造路径，静态安全守卫显式禁止 `network`/`networkUrl`）。`AndroidManifest.xml` 继续保持零 `INTERNET`、零 `RECORD_AUDIO` 并通过 `tools:node="remove"` 剥离 Media3 传递的 `ACCESS_NETWORK_STATE`（在 APK 构建后核验合并清单零活跃网络权限）。
- **零账号、零社交、零广告、零内购、零外链**：外部 `.sbp` 导入全链路强制经过 Zip-Slip 防护、SHA-256 逐文件验真、全 9 文件跨引用闭环、`PackSecurityGuard` 零外链/零剧透/铁匠铺 `guaranteed_success == true`/商城纯 `stardust` 硬拦截，不合规包在落盘前即被阻断。
- **儿童友好平板体验**：微课播控、暂停小问、岛屿切换器与家长内容包操作按钮全部维持 `>= 56dp` 触控热区；暂停小问采用温和非惩罚反馈；微课观看全程计入护眼休息与每日时长上限并支持体面收尾；外部内容包管理严格位于 Parent Gate 保护的 `/parent` 内，孩子无法误触删除或导入。

### 可运行验收标准

1. `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 与 `node scripts/sync-starter-pack.mjs --check` 退出码均为 `0`。
2. `cd app && flutter analyze` 0 error / 0 warning；安全守卫测试确认白名单仅含受审离线依赖（含 `video_player`）、源码零外链且零 `VideoPlayerController.network`/`networkUrl`、`domain/` 零 UI/IO/Drift 导入，Android 主清单与合并清单零 `INTERNET`/`RECORD_AUDIO`/`ACCESS_NETWORK_STATE`。
3. `cd app && flutter test` 全部通过，覆盖：
   - `VideoLessonSessionFsm`、`WebVttParser`、`SbpArchiveCodec`（兼容 `packager.mjs` 产物、Zip-Slip/篡改/多余文件/缺失文件拦截）、`LoadedContentPack.merge`、`ExternalPackStore`（IO 原子安装/升级回滚/卸载 & Web 双轨）、`StarlightShopEngine` 保底 1 星尘单测；
   - 微课剧场列表与播放器 Widget 测试（含分镜+语音降级、模拟 MP4 驱动、`pause_check` 暂停答错温和鼓励+3 级提示+答对续播、横屏 `1024×600` & `1280×800` 零溢出）；
   - 家长端「内容包管理」第 4 标签页 Widget 测试与端到端跨工具链互操作测试（真实 `content-kit` 规范 `.sbp` 扩展包导入 → 多岛屿切换、游玩新微课与新副本 → 冷重启持久化保留 → 卸载干净移除且历史 `kp_mastery`/`dungeon_progress` 完整保留）。
4. `cd app && flutter build apk --debug` 与 `cd app && flutter build web` 均构建成功。

## Capabilities

### New Capabilities
- `offline-video-lesson-player`: 离线微课双模式播放引擎（本地 MP4 + WebVTT 字幕与分镜绘本+语音自动降级）、中段暂停互动小问（复用全 11 题型与 3 级不剧透提示）、微课剧场 `/videos` & `/video/:videoId` 大按钮平板界面、完结结算与护眼守卫联动。
- `external-sbp-pack-management`: 与 `tools/content-kit` 100% 比特兼容的纯 Dart `.sbp` 验真解包器（`SbpArchiveCodec`）、双端 `ExternalPackStore` 原子安装/升级无损回滚/安全卸载，以及家长端 `/parent` 受门禁保护的「内容包管理」第 4 标签页与即时多包状态刷新。

### Modified Capabilities
- `content-pack-runtime`: 扩展 `PackParser` 支持 `dependencies` 跨包引用解析与视频/资料/剧情 DAG 完整校验，新增 `LoadedContentPack.merge` 多包合并只读索引与多来源本地资源定位（`PackLocation`），并在多岛屿场景下于主岛提供大按钮岛屿切换器。
- `app-foundation-persistence`: 将官方 `video_player` 纳入离线依赖白名单并静态封禁网络视频 API；Drift 保持 `schemaVersion = 2` 并补充 `ProfileRepository.deleteInstalledPack` 及 Web 外部包快照存储；修复 `GameSessionController.build()` 优先复用 `reopenedStorageBundleProvider` 与消除 `drift_database_test.dart` 多实例日志告警。
- `parent-gate-report-backup`: 将 `/parent` 家长中心平滑扩展为 4 标签页（配置中心 / 学情报告 / 离线备份 / 内容包管理），并确保外部内容包卸载后学情报告对历史 `kp_mastery` 记录降级安全渲染。
- `starlight-forge-and-shop`: 完善 `StarlightShopEngine.computeDiscountedPrice` 对原价 `> 0` 商品折后保底 `>= 1` 星尘的边界定价规则。

## Impact

- **依赖与安全边界（`app/pubspec.yaml`、`app/test/security/dependency_and_safety_guard_test.dart`）**：
  - 引入官方 `video_player`（`^2.9.2`），纳入白名单并新增禁止 `VideoPlayerController.network`/`networkUrl` 静态守卫规则；确认 Android 合并清单零网络权限。
- **纯 Dart 领域层（`app/lib/domain/`）**：
  - 新增 `domain/video/`（`video_lesson_session_fsm.dart`、`webvtt_parser.dart`、`video_models_ext.dart`）、`domain/sbp/`（`sbp_archive_codec.dart`、`sbp_models.dart`）；
  - 扩展 `domain/repositories/game_repositories.dart`（`deleteInstalledPack`），修正 `domain/economy/starlight_shop_engine.dart` 折后保底 `>= 1` 星尘。
- **内容引擎层（`app/lib/content_engine/`）**：
  - 扩展 `pack_asset_source.dart`（新增 `DirectoryPackAssetSource` / `PackLocation` 支持本地磁盘与内存多来源读取）、`pack_parser.dart`（支持 `dependencyPacks`、视频/资料/剧情 DAG 校验）、`pack_security_guard.dart`（补齐商业文案与 L1/L2 文本防剧透正则对齐 `content-kit`）、`pack_repository.dart`（新增 `LoadedContentPack.merge` 与多包加载组装）。
- **数据与媒体层（`app/lib/data/`）**：
  - 新增 `data/media/`（`video_playback_driver.dart`、`video_player_playback_driver.dart`、`video_player_playback_driver_io.dart`、`video_player_playback_driver_web.dart`）与 `data/packs/`（`external_pack_store.dart`、`external_pack_store_io.dart`、`external_pack_store_web.dart`）；
  - 扩展 `data/db/drift_repositories.dart`、`data/storage/web_local_game_store.dart`（保持 `schemaVersion = 2`）、`data/audio/audio_voice_impl.dart`（支持本地文件音频读取）。
- **特性 UI 与路由层（`app/lib/features/`、`app/lib/app_router.dart`）**：
  - 新增 `features/video_theater/`（`/videos` 微课列表与 `/video/:videoId` 双模式播放器及暂停互动小问）、`features/parent_hub/parent_packs_tab.dart`（第 4 标签页「内容包管理」）；
  - 扩展 `features/providers/`（`service_providers.dart`、`game_state_providers.dart`：微课结算、外部包导入/升级/卸载重载、`build()` 优先复用 `reopenedStorageBundleProvider`）、`features/preview_guide/preview_guide_hub_screen.dart`、`features/island_map/island_map_screen.dart`（微课入口与多岛屿切换器）、`features/shared/art/pack_artwork_view.dart`（支持本地文件/内存图片加载）、`features/treehouse/treehouse_screen.dart`（通用空槽位 `emptyHint`）。
- **只读边界**：不修改 `content-spec/schemas/`、`tools/content-kit/` 与 `content/packs/sh-2026-g1s1-starter/`，保持 100% 内容与引擎分离。
