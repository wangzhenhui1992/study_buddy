# Tasks

## 1. 依赖安全白名单与 M3 QA 4 项非阻塞优化

- [x] 1.1 `[Domain/Data]` 在 `app/pubspec.yaml` 引入官方离线视频插件 `video_player: ^2.9.2` 并同步更新 `app/test/security/dependency_and_safety_guard_test.dart`（白名单纳入 `video_player`，新增静态检查严禁 `app/lib/` 出现 `VideoPlayerController.network`/`networkUrl`，确认 Android 主清单零 `INTERNET`/`RECORD_AUDIO` 且剥离 `ACCESS_NETWORK_STATE`）。验证：`cd app && flutter pub get && flutter test test/security/dependency_and_safety_guard_test.dart` 全绿通过。
- [x] 1.2 `[Domain/Data]` 收尾 M3 QA 3 项领域与存储优化：修复 `GameSessionController.build()` 经 `activeStorageBundleProvider` 优先复用 `reopenedStorageBundleProvider`；调整 `StarlightShopEngine.computeDiscountedPrice` 对原价 `> 0` 商品折后保底 `>= 1` 星尘（原价 `0` 仍为 `0`）；在 `app/test/data/drift_database_test.dart` 使用 `setUpAll`/`tearDownAll` 临时开启 `driftRuntimeOptions.dontWarnAboutMultipleDatabases` 消除多库警告噪声，并补充对应回归测试。验证：`cd app && flutter test test/domain/forge_and_shop_engine_test.dart test/data/drift_database_test.dart test/data/backup_restore_test.dart` 全绿通过且无多库警告日志。
- [x] 1.3 `[Game UI/UX]` 收尾 M3 QA 第 4 项优化：将 `app/lib/features/treehouse/treehouse_screen.dart` 中 `_kEquipSlotDescriptors` 与 `_kDecorSlotDescriptors` 的 `emptyHint` 去除启航包示例装备/摆件名称，改为面向 1–5 年级多包的通用鼓励提示语，并补充测试断言通用性。验证：`cd app && flutter test test/features/treehouse_widget_test.dart` 全绿通过。

## 2. 纯 Dart 离线微课状态机、WebVTT 解析与可测试视频播放驱动

- [x] 2.1 `[Domain/Data]` 在 `app/lib/domain/video/` 新增纯 Dart（零 Flutter/IO/Drift 导入）的 `WebVttParser`（解析 UTF-8 `.vtt` 及无 `.vtt` 时由 `scenes[]` 合成字幕轨）与 `VideoLessonSessionFsm`（隐藏 `draft_script`、MP4/分镜双模式判定、当前分镜与字幕查询、`pause_check` 自动暂停与 `completedPauseSceneIds` 防重复卡死、MP4 结束前补触发未完成互动小问），并编写 `app/test/domain/video_lesson_fsm_test.dart`。验证：`cd app && flutter test test/domain/video_lesson_fsm_test.dart test/security/dependency_and_safety_guard_test.dart` 全绿通过。
- [x] 2.2 `[Domain/Data]` 在 `app/lib/data/media/` 新增可测试 `VideoPlaybackDriver` 接口、封闭的离线 `VideoMediaSource`（仅 `.asset`/`.file`，绝无 URL 字段）、基于 `video_player` 的跨平台 `VideoPlayerPlaybackDriver`（IO/Web 条件导出确保 Web 零 `dart:io` 导入）以及测试替身 `FakeVideoPlaybackDriver`，并编写 `app/test/data/video_playback_driver_test.dart` 覆盖正常离线播控与初始化异常降级。验证：`cd app && flutter test test/data/video_playback_driver_test.dart` 全绿通过。

## 3. 纯 Dart `.sbp` 验真解包、多包合并运行时索引与双端 `ExternalPackStore`

- [x] 3.1 `[Domain/Data]` 在 `app/lib/domain/sbp/` 复用 `archive` 与 `crypto` 实现 100% 比特兼容 `tools/content-kit/src/packager.mjs` v1.0 格式的 `SbpArchiveCodec` 与 `SbpPackException`（Zip-Slip 防护、`256 MiB` / `2048` 条目防炸弹、`sbp.checksums.json` v1.0 解析、安全 `PackId` 正则、双向文件集合与 `sha256:<hex>` 摘要核验），并编写 `app/test/domain/sbp_archive_codec_test.dart` 覆盖合法包、路径穿越、单字节篡改、缺文件与未登记多余文件拦截。验证：`cd app && flutter test test/domain/sbp_archive_codec_test.dart` 全绿通过。
- [x] 3.2 `[Domain/Data]` 增强 `app/lib/content_engine/`：扩展 `PackAssetSource`（新增 `PackLocation`、`DirectoryPackAssetSource` 与二进制字节读取）、升级 `PackParser`（支持 `dependencyPacks` 跨包引用、`videos` 时间轴/`pause_question_id`/导学卡引用、剧情 DAG 无环与可达终局、跨包实体 ID 冲突校验与 `status == "ready"` 资产存在性校验）、补齐 `PackSecurityGuard`（商业诱导词与 L1/L2 剧透文案高置信正则），并实现 `LoadedContentPack.merge` 多包合并索引与按实体查 `PackLocation`，扩充 `app/test/content_engine/pack_repository_test.dart`。验证：`cd app && flutter test test/content_engine/pack_repository_test.dart` 全绿通过。
- [x] 3.3 `[Domain/Data]` 保持 Drift `schemaVersion = 2` 不破表，在 `ProfileRepository`、`DriftProfileRepository` 与 `WebLocalGameStore` 补充 `deleteInstalledPack(String packId)`；在 `app/lib/data/packs/` 实现 `SbpFileGateway` 与双端 `ExternalPackStore`（IO 端解压至 `<appDocDir>/installed_packs/<pack_id>/` 并以临时目录 + `.rollback` 实现原子安装/升级无损回滚与安全卸载；Web 端持久化于独立外部包快照命名空间；禁删 `builtin` 包与被依赖包，卸载保留全部学习进度），加固 `LearningReportAggregator` 兼容已卸载包历史 `kp_mastery`，编写 `app/test/data/external_pack_store_test.dart` 并补充 `storage_contract_test.dart` 与 `parent_gate_and_report_test.dart`。验证：`cd app && flutter test test/data/external_pack_store_test.dart test/data/storage_contract_test.dart test/domain/parent_gate_and_report_test.dart` 全绿通过。
- [x] 3.4 `[Domain/Data]` 升级多来源本地资源加载与全局状态编排：扩展 `AudioVoiceImpl` 支持外部包本地文件音频播放（`playFile`），扩展 `PackArtworkView` 支持 `PackLocation`（IO 端 `Image.file` / Web 与内存端 `Image.memory` / 缺失兜底自绘）；在 `service_providers.dart` 与 `GameSessionController` 接通启动自动合并内置 + 已安装外部 `.sbp` 包（安全跳过缺失外部目录不崩）、`completeVideoLesson` 完结原子结算（发放轻量 XP/星尘、写 `video_lesson` 会话日志、更 `kp_mastery`、归集错题、自动签到与推进 `preview` 任务）及 `importExternalSbpBytes`/`importExternalSbpFile`/`uninstallExternalPack` 热重载。验证：`cd app && flutter test test/data/audio_voice_service_test.dart test/data/external_pack_store_test.dart` 全绿通过。

## 4. 儿童端微课剧场 UI、暂停互动小问与多岛屿切换入口

- [ ] 4.1 `[Game UI/UX]` 在 `app/lib/features/video_theater/` 实现微课列表页 `VideoTheaterHubScreen`（`/videos`，按学科筛选、隐藏草稿、显示已观看标记）与双模式播放页 `VideoLessonPlayerScreen`（`/video/:videoId`，支持离线 MP4 + WebVTT 字幕 与 分镜绘本 + `AudioVoiceService` 朗读降级、1–2 年级默认拼音切换、`>= 56dp` 播放/暂停/重听/切镜播控与分段进度条、中段 `pause_check` 嵌入式复用 `QuestionInteractionPanel` + `HintLadderPanel`、完结奖励结算卡，以及 `PacingNotifier.setInActivePlaySession(true/false)` 护眼守卫），在 `app_router.dart` 注册路由并编写 `app/test/features/video_theater_widget_test.dart`（覆盖分镜模式、模拟 MP4 驱动、`pause_check` 错答鼓励与答对续播及 `1024×600` & `1280×800` 横屏零溢出）。验证：`cd app && flutter test test/features/video_theater_widget_test.dart` 全绿通过。
- [ ] 4.2 `[Game UI/UX]` 在 `PreviewGuideHubScreen` 与 `IslandMapScreen` 底部探索坞接入「微课剧场」大按钮入口（`>= 56dp`），并在 `IslandMapScreen` 新增多岛屿（`>= 2` 座）岛屿切换选择器（切换目标岛屿地图与副本节点，单岛隐藏，卸载外部岛时安全回落启航岛），同步补充 `app/test/features/preview_guide_widget_test.dart` 与 `app/test/features/island_map_widget_test.dart` 校验 `1024×600` & `1280×800` 双分辨率零溢出。验证：`cd app && flutter test test/features/preview_guide_widget_test.dart test/features/island_map_widget_test.dart` 全绿通过。

## 5. 家长端第 4 标签页「内容包管理」UI

- [ ] 5.1 `[Game UI/UX]` 扩展 `ParentHubScreen` 支持第 4 标签页 `ParentHubTab.packs`（响应式头部确保 `1024×600` & `1280×800` 零溢出且热区 `>= 56dp`），新增 `app/lib/features/parent_hub/parent_packs_tab.dart`：展示已安装包列表（内置包标「系统内置 · 不可卸载」，外部包展示版本/年级/学科/安装时间及二次确认卸载）、本地目录 `.sbp` 扫描列表与手动路径导入（展示校验摘要或清晰中文安全拦截提示），导入/升级/卸载后即时刷新全量 `AppGameState`，并编写 `app/test/features/parent_packs_tab_widget_test.dart` 及更新 `parent_hub_widget_test.dart`。验证：`cd app && flutter test test/features/parent_packs_tab_widget_test.dart test/features/parent_hub_widget_test.dart` 全绿通过。

## 6. 跨工具链互操作 E2E、全量质量门禁与双端构建验收

- [ ] 6.1 `[Integration/QA]` 编写跨工具链端到端自动化测试 `app/test/features/m4_e2e_video_and_sbp_import_test.dart`：基于 `tools/content-kit/bin/content-kit.mjs package`（或严格一致的 `packager.mjs` 规范）构造含新岛屿、新单元、新副本与含 `pause_check` 新微课的外部 `.sbp` 扩展包，完整验证：家长门禁进入内容包管理离线导入 → 退出门禁后儿童端立即可切换新岛屿、观看新微课并完成暂停小问、通关新副本 → 模拟冷重启全部外部包与学习进度保留 → 家长端卸载该外部包后新内容干净移除且历史 `kp_mastery`/`dungeon_progress`/`session_logs` 100% 完整保留，同时验证非法/篡改 `.sbp` 导入拦截。验证：`cd app && flutter test test/features/m4_e2e_video_and_sbp_import_test.dart` 全绿通过。
- [ ] 6.2 `[Integration/QA]` 运行完整 M4 质量门禁并核验全部真实输出：`node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter`、`node scripts/sync-starter-pack.mjs --check`、`cd app && flutter analyze`（0 error / 0 warning）、`cd app && flutter test`（全量通过）、`cd app && flutter build apk --debug`（并核查合并 `AndroidManifest.xml` 零 `INTERNET`/`RECORD_AUDIO`/`ACCESS_NETWORK_STATE`）、`cd app && flutter build web` 与 `openspec validate --all`。

## Workflow follow-up

- M4 全部任务实施完毕并通过独立 QA 裁决 `SHIP` 后，使用 `openspec-archive-change` 将 `m4-video-and-sbp-import` 增量规格合入 `openspec/specs/` 并归档至 `openspec/changes/archive/`。
- 归档时同步更新 `docs/ROADMAP.md` 中 M4 里程碑状态为「已完成（已归档）」，并按需同步 `docs/ARCHITECTURE.md` 中的离线微课与多内容包架构说明。
