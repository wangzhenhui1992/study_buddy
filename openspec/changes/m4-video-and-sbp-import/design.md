# Design

## Context

`study_buddy` 已在 M0–M3 建成完整的 4 层单体离线 Flutter 应用（`domain/`、`content_engine/`、`data/`、`features/`）、14 表 Drift SQLite `schemaVersion = 2` 与 Web 双轨持久化，以及独立的 Node.js 内容校验与 `.sbp` 打包工具链 `tools/content-kit/`（动机与范围详见 `proposal.md`）。

当前与 M4 密切相关的代码现状如下：
- **内容模型已就绪**：`app/lib/domain/pack_models/video_models.dart` 已完整映射 `video-lesson.schema.json`（含 `productionStatus`、`mediaOutput`、`fallbackSlideshowReady`、`scenes[].beatType/onScreenText/narration/frameAsset/pauseQuestionId`），启航包已内置 1 节 `storyboard_ready` 微课 `vid.g1s1.math.u01_add10_story`（含 `sc03` 暂停互动题 `q.g1s1.math.u01_kp02_001`）。
- **单包只读资产局限**：`PackRepository` 与 `LoadedContentPack` 当前仅加载单一内置启航包，`PackArtworkView` 仅支持 `Image.asset`，`AudioVoiceImpl` 仅支持 `just_audio.setAsset`，且 `PackParser` 尚未校验 `dependencies` 跨包引用、`videos` 时间轴/暂停题引用、导学卡引用与剧情 DAG 无环性。
- **持久化与安全护栏**：`installed_packs` 表已在 `schemaVersion = 2` 就位，但 `ProfileRepository` 尚无 `deleteInstalledPack`；`archive` + `crypto` 已进入依赖白名单并稳定服务 `.sbk` 备份；`AndroidManifest.xml` 已通过 `tools:node="remove"` 剥离 Media3 传递的 `ACCESS_NETWORK_STATE`。

```mermaid
flowchart TB
    subgraph ChildUI["儿童端 UI (features/)"]
        Island["IslandMapScreen<br/>多岛屿切换 + 探索坞"]
        Preview["PreviewGuideHubScreen<br/>预习导学 + 微课入口"]
        VideoUI["VideoTheater (/videos & /video/:id)<br/>双模式播放器 + 暂停小问 + 护眼守卫"]
    end

    subgraph ParentUI["家长端 UI (/parent · Parent Gate)"]
        ParentPacks["ParentPacksTab (第 4 标签页)<br/>已安装包 · 本地扫描 · .sbp 导入/升级/卸载"]
    end

    subgraph Domain["纯 Dart 领域层 (domain/ · 零 UI/IO/Drift)"]
        VideoFsm["VideoLessonSessionFsm + WebVttParser"]
        SbpCodec["SbpArchiveCodec (archive + crypto)<br/>100% 兼容 packager.mjs v1.0"]
    end

    subgraph ContentEngine["内容引擎层 (content_engine/)"]
        Parser["PackParser + PackSecurityGuard<br/>dependencies 跨包引用 · 剧情 DAG · 防剧透/零外链"]
        Merged["LoadedContentPack.merge<br/>多包统一索引 + PackLocation 路由"]
    end

    subgraph Data["数据与媒体适配层 (data/)"]
        VideoDriver["VideoPlaybackDriver<br/>video_player(.file/.asset) / 自动分镜降级"]
        Audio["AudioVoiceImpl<br/>asset + local file + TTS + Ducking"]
        ExtStore["ExternalPackStore (IO / Web)<br/>临时目录 + .rollback 原子安装升级卸载"]
        DB["Drift SQLite (schemaVersion=2) / WebLocalGameStore<br/>复用 installed_packs 表"]
    end

    ParentPacks --> SbpCodec --> Parser --> ExtStore --> DB
    ExtStore --> Merged
    Merged --> Island
    Merged --> Preview
    Merged --> VideoUI
    VideoUI --> VideoFsm
    VideoUI --> VideoDriver
    VideoUI --> Audio
```

## Goals / Non-Goals

**Goals:**
- 落地双模式离线微课播放架构（真离线 MP4 + WebVTT 字幕 与 分镜绘本 + 语音降级自动切换），并在中段无缝嵌入式复用全 11 题型与 3 级提示梯。
- 落地与 `tools/content-kit/src/packager.mjs` 100% 比特兼容的纯 Dart `.sbp` 验真、双端原子安装/升级回滚/卸载，以及多包合并只读索引与多来源本地图/音/视频加载。
- 保持 Drift `schemaVersion = 2` 不破表、Android 合并清单零网络权限、儿童平板横屏（`1024×600` & `1280×800`）零溢出，并收尾 M3 QA 4 项非阻塞优化。

**Non-Goals:**
- 不引入任何在线下载、云端同步、流媒体播放（`http`/`https` 视频源）或第三方广告/统计 SDK。
- 不修改 `content-spec/schemas/`、`tools/content-kit/` 或 `content/packs/sh-2026-g1s1-starter/`，不批量编写 1–5 年级新内容包（留给 M5）。
- 不将 Drift 升级至 `schemaVersion = 3`，不增加冗余数据库表。

## Decisions

### 决策 1：引入官方 `video_player` 配合可测试 `VideoPlaybackDriver` 与自动分镜降级
- **选择方案**：在 `app/pubspec.yaml` 引入 Flutter 官方一等插件 `video_player: ^2.9.2`（Android 走系统 Media3 / ExoPlayer 硬件解码，与现有 `just_audio` 共享底座），在 `app/lib/data/media/` 封装薄抽象 `VideoPlaybackDriver`，仅暴露封闭的离线媒体源类型 `VideoMediaSource`（仅支持 `VideoMediaSource.asset(assetKey)` 与 `VideoMediaSource.file(filePath)`，彻底不提供 URL 构造路径）。
- **选型理由**：
  1. 与 `docs/ARCHITECTURE.md` §2.1 既定选型一致，Android 侧复用 Media3 硬件解码，APK 增量体积小且与 `just_audio` 兼容；
  2. 插件本身不声明 `android.permission.INTERNET`，其 Media3 传递引入的 `ACCESS_NETWORK_STATE` 已被主清单 `tools:node="remove"` 剥离，构建后在合并清单校验零网络权限即可完全受控；
  3. 借助 `VideoPlaybackDriver` 接口，所有 `flutter test` 可注入 `FakeVideoPlaybackDriver` 确定性推进时间戳、模拟解码异常并验证 `pause_check` 自动暂停/续播，不依赖 Android 模拟器。
- **备选方案对比**：
  - *备选 A：`media_kit`（libmpv/FFmpeg）* — 桌面/格式兼容性强，但会捆绑数十 MB 原生 `.so` 动态库大幅膨胀 APK，且超出 H.264/AAC 离线微课（`video-lesson.schema.json`）实际需求，属过度工程。
  - *备选 B：仅实现纯分镜幻灯片、不引入视频播放器* — 无法播放 M5 渲染出的真实离线 MP4 微课，违背 M4 里程碑核心目标。
- **双模式切换与降级策略**：
  1. `productionStatus == 'draft_script'` → 儿童微课列表 `/videos` 自动过滤不展示；
  2. `productionStatus` 为 `rendered` 或 `verified` → 通过 `PackLocation` 解析 `media_output.video_path` 是否真实存在（资产存在或本地磁盘文件存在）→ 调用 `VideoPlaybackDriver.initialize(source)`；若本地文件不存在、Web 无本地文件句柄或驱动抛解码异常，且 `fallbackSlideshowReady == true`，自动平滑切换为「分镜绘本 + 语音降级模式」并展示柔和提示标签，绝不白屏报错；
  3. `productionStatus` 为 `storyboard_ready` 或 `assets_generated`（如启航包 `vid.g1s1.math.u01_add10_story`）→ 直接以分镜绘本 + 语音模式播放（`assets_generated` 优先加载包内已就绪的 `frame_asset` 图片与 `narration.audio_path` 配音）。
- **静态安全红线**：将 `video_player` 加入 `dependency_and_safety_guard_test.dart` 白名单，同时新增静态正则检查，严禁 `app/lib/` 任何源码出现 `VideoPlayerController.network` 或 `VideoPlayerController.networkUrl`。

### 决策 2：纯 Dart `VideoLessonSessionFsm`、`WebVttParser` 与中段 `pause_check` 无缝衔接
- **选择方案**：在 `app/lib/domain/video/` 新建纯 Dart（零 Flutter/IO 导入）的 `VideoLessonSessionFsm` 与 `WebVttParser`：
  - `WebVttParser` 解析标准 UTF-8 `.vtt` 文件（支持 `HH:MM:SS.mmm` 与 `MM:SS.mmm` 时间戳及多行字幕）；当 `.vtt` 文件缺失时，自动按 `scenes[].startSec` 与 `durationSec` 生成结构化字幕轨（主标题 `onScreenText` + 旁白短句 `narration.text`）。
  - `VideoLessonSessionFsm` 统一管理两套模式的状态流转：`loading → playing → paused → awaitingPauseCheck → completed`，维护 `currentSceneIndex`、`positionSec`、`completedPauseSceneIds`、`pauseCheckAttempts`、`pauseCheckCorrectCount` 与 `mistakeDrafts`。
  - **暂停小问防卡死规则**：
    - 分镜模式下切入 `beatType == 'pause_check'` 且 `pauseQuestionId != null` 且尚未在 `completedPauseSceneIds` 中的镜头时，播报该镜旁白并锁停进入 `awaitingPauseCheck`；
    - MP4 模式下当播放进度 `>= scene.startSec`（或视频播完时仍有未完成的 `pause_check`）时，调用 `driver.pause()` 进入 `awaitingPauseCheck`；
    - 弹出层直接复用既有 `QuestionInteractionPanel`、`HintLadderPanel`（L1/L2/L3 不剧透提示）与 `QuestionEvaluator`；答错给予 `error_diagnosis.kid_feedback` 温和鼓励并收集 `MistakeDraft`；答对后将 `sceneId` 记入 `completedPauseSceneIds`，展示短促庆祝后无缝恢复播放（分镜自动进下一镜 / MP4 调用 `driver.play()`），拖动回看或重播不重复死锁。
  - **完结结算与护眼联动**：
    - 复用 `PreviewCompletionWriteRequest` 与 `storage.completePreviewTransaction(...)` 原子写入（无需新建 DB 表）：默认发放轻量探索奖励 `20 XP`、`10 星尘`（受 `effectiveBonuses.applyStardustBonus` 加成）、`+5` 伙伴亲密度、`+5.0` 知识点掌握度，写入 `SessionLogRecord(dungeonId: video.videoId, scenarioType: 'video_lesson', subject: video.subject, ...)`，归集互动题错题，触发每日学习签到并推进 `QuestTriggerScenarios.preview` 日/周任务。
    - `VideoLessonPlayerScreen` 在 `initState`/`dispose` 以 `sessionToken: this` 调用 `PacingNotifier.setInActivePlaySession(true/false)`，完全复用 M3 的每日上限体面收尾与 20 分钟护眼机制。
- **备选方案对比**：
  - *备选：将视频播放硬塞进 `PlaySessionScreen`* — `PlaySessionScreen` 聚焦副本闯关与 5 大轻游戏舞台，强行混合视频播控、WebVTT 字幕与分镜计时器会导致状态膨胀；独立 `features/video_theater/` 仅复用 `QuestionInteractionPanel` 与 `HintLadderPanel` 更清晰克制。

### 决策 3：与 `tools/content-kit/src/packager.mjs` 100% 比特兼容的纯 Dart `SbpArchiveCodec`
- **选择方案**：在 `app/lib/domain/sbp/` 复用已有纯 Dart 依赖 `archive` + `crypto` 实现 `SbpArchiveCodec`，逐字段精确对齐 `tools/content-kit/src/packager.mjs`：
  - 归档内固定清单文件名为 `sbp.checksums.json`，字段为：`sbp_version: "1.0"`、`pack_id`、`pack_version`、`generated_at`、`files: { "<posix_rel_path>": "sha256:<64-lowercase-hex>" }`。
  - 7 步离线验真流水线（全部在写盘前于内存完成）：
    1. ZIP 解码 + 防 Zip-Slip（拒绝对路径、反斜杠、`..`/`.` 片段、盘符、NUL、重复路径）+ 累计解压字节上限（`256 MiB`）与最大条目数上限（`2048`）；
    2. 校验 `sbp.checksums.json` 存在、合法 JSON、`sbp_version == "1.0"`、`pack_id` 符合安全目录正则 `^[a-z0-9][a-z0-9_-]{2,63}$`、`pack_version` 非空；
    3. 双向严格核验文件集合与 SHA-256：`files` 声明的每个文件必存在于 ZIP 且 `sha256:<hex>` 完全一致；ZIP 中除 `sbp.checksums.json` 外的每个文件必已在 `files` 登记（拦截未签名夹带文件）；
    4. 构造内存 `MemoryPackAssetSource`（同时支持读取文本与检验二进制媒体资产存在性），调用 `PackParser.parseFromSource(source, dependencyPacks: alreadyInstalledPacks)` + `PackSecurityGuard` 完成全 9 文件深度核验；
    5. 校验 `manifest.packId == checksums.packId` 且 `manifest.version == checksums.packVersion`，拦截试图覆盖 `builtin` 包ID；
    6. 校验 `manifest.dependencies` 全部已安装、无跨包实体 ID 冲突（与其它不同 `pack_id` 的已安装包冲突时抛出 `ENTITY_ID_CONFLICT`）；
    7. 校验所有标记 `status == "ready"` / `audio_status == "ready"` 的资产文件均真实存在于该 `.sbp` 归档内。
- **PackParser & PackSecurityGuard 对齐补强**：
  - `PackParser` 补齐 `videos[].kp_ids`、`videos[].style_guide.host_companion_id`、`videos[].scenes[]` 时间轴连续性与 `on_screen_text` 长度预算、`pause_question_id` 引用、`materials[].kp_ids`/`quick_check_question_ids` 引用、剧情节点 DAG 无环与全可达 `is_ending: true`（移植 `story-checker.mjs` 3 色 DFS + 反向 BFS），以及 `forge`/`shop` 奖励 ID 闭环校验。
  - `PackSecurityGuard` 补齐商业引流词正则与 L1/L2 剧透文案高置信度正则（与 `tools/content-kit/src/safety-pedagogy.mjs` 一致）。
- **备选方案对比**：
  - *备选：在应用内仅做浅层 manifest 解析、信任 `.sbp` 由离线工具打包* — 家长平板可能拷贝到篡改包或旧版不完整包，跳过全量 SHA-256 与儿童安全守卫会带来安全盲区；纯 Dart 复用 `archive`/`crypto` 成本极低且毫秒级完成。

### 决策 4：Drift 维持 `schemaVersion = 2` 不破表 + 双端 `ExternalPackStore` 原子安装与升级回滚
- **选择方案**：
  - **零破表数据库复用**：继续保持 `AppDatabase.currentSchemaVersion = 2`（14 张表零结构变更），复用 `installed_packs` 表记录内置包（`source: 'builtin'`）与外部包（`source: 'external_sbp'`）。仅在 `ProfileRepository` 新增 `Future<void> deleteInstalledPack(String packId)`（在 `DriftProfileRepository` 与 `WebLocalGameStore` 双轨实现）。
  - **确定性本地目录布局（IO 端）**：外部包统一解压到 `<appDocDir>/installed_packs/<pack_id>/`（`pack_id` 已由正则锁定为安全单段标识符）。安装与升级流程（`ExternalPackStoreIo`）：
    1. 在 `<installedPacksRoot>/.staging_<packId>_<micros>/` 完整落盘全部已验真文件并复验关键文件可读；
    2. 若目标 `<installedPacksRoot>/<packId>` 已存在（升级或重装），先将其重命名为 `<installedPacksRoot>/<packId>.rollback`；
    3. 原子 `rename` 临时目录至 `<installedPacksRoot>/<packId>`；
    4. 写入 `installed_packs` 表记录；
    5. 成功则清理 `.rollback`；任一步骤抛出异常则清理半成品并将 `.rollback` 原子移回原位，保障旧版本零损坏。
  - **Web 预览适配（`ExternalPackStoreWeb`）**：将验真后的外部包文件映射（JSON 文本 + 少量小体积二进制的 base64）持久化于 `KeyValueStoreBackend` 独立命名空间 `study_buddy_external_packs_v1`（不污染 `.sbk` 成长档案快照体积），提供一致的安装/升级/回滚/卸载语义。
  - **防误删与历史进度保护**：
    - 严禁覆盖或卸载 `source == 'builtin'` 的启航包；
    - 卸载前检查所有其他已安装外部包的 `manifest.dependencies`，若存在依赖方则阻断卸载并列出依赖包 ID；
    - 卸载仅删除外部包目录/快照与 `installed_packs` 对应行，**绝不删除** `kp_mastery`、`dungeon_progress`、`mistake_records`、`session_logs`、`inventory_items`、`story_progress`，保证孩子辛苦获得的成长记录永久安全；`LearningReportAggregator` 对未知 `kpId` 优雅降级保留统计且不崩溃。
  - **本地 `.sbp` 扫描网关（`SbpFileGateway`）**：参照 `BackupFileGateway` 模式，IO 端扫描 `<appDocDir>/sbp_inbox` 目录（自动创建，方便家长把 `.sbp` 拷入目录或直接输入任意平板本地路径导入），Web 端与测试使用 `InMemorySbpFileGateway`。
- **备选方案对比**：
  - *备选：新增 `local_path` 列并升级 Drift 至 `schemaVersion = 3`* — 绝对路径在跨设备 `.sbk` 恢复或 Android 沙箱路径变化时会失效，确定性相对 `<appDocDir>/installed_packs/<pack_id>/` 更稳健且避免无谓破表。

### 决策 5：`LoadedContentPack.merge` 多包合并索引、多来源资源定位与多岛屿/家长 4 标签页适配
- **选择方案**：
  - 新增 `PackLocation`（`packId`、`source`、`rootPath`、`isBundledAsset`、`assetSource`）与 `LoadedPackEntry`（`manifest`、`source`、`checksum`、`location`、`installedAt`）。
  - `LoadedContentPack.merge(LoadedContentPack builtin, List<LoadedContentPack> externals)` 按确定性顺序（内置包优先，其后外部包按 `installedAt` 升序 / `packId` 字典序）合并全 12 类实体索引与 `forge`/`shop` 清单，维护 `ownerPackIdByEntityId` 与 `packLocationsById`；不同 `packId` 间出现重复实体 ID 时抛出 `PackFormatException`。
  - **多来源资源透明加载**：
    - `PackArtworkView` 新增可选 `PackLocation? packLocation` 参数，通过条件导出工具 `pack_image_loader_io.dart` / `pack_image_loader_web.dart` 支持 `Image.asset`（内置）、`Image.file`（IO 外部包）与 `Image.memory`（Web/测试外部包），缺失或异常统一回落至 `CustomPainter` 绘本自绘。
    - `AudioVoiceImpl` 与 `LocalAssetAudioDriver` 扩展支持本地文件音频（`just_audio.setFilePath`，通过条件助手安全检测本地文件存在性），无缝兼容外部 `.sbp` 配音。
    - `VideoPlaybackDriver` 通过 `PackLocation` 解析 `VideoMediaSource.asset` 或 `VideoMediaSource.file`。
  - **儿童端入口与多岛屿切换**：
    - `PreviewGuideHubScreen` 顶部/筛选区新增「微课剧场」大按钮（`>= 56dp`）直达 `/videos`；
    - `IslandMapScreen` 底部探索坞平衡接入「微课剧场」入口（紧凑模式下自动收紧横向内边距确保 `1024×600` & `1280×800` 零溢出）；当 `pack.islands.length >= 2` 时，在地图左上角岛屿标题丝带旁渲染 `>= 56dp` 岛屿切换胶囊按钮，选中状态在所选岛屿被卸载时自动安全回落至启航岛屿。
  - **家长端第 4 标签页（`ParentHubTab.packs` → `ParentPacksTab`）**：
    - `ParentHubScreen` 扩展为 4 标签页（配置中心 / 学情报告 / 离线备份 / 内容包管理），宽屏阈值调优为 `constraints.maxWidth >= 1080` 单行、`< 1080` 自动折为双行全宽等分标签栏，确保 `1024×600` 与 `1280×800` 均维持 `>= 56dp` 热区与零溢出。

### 决策 6：M3 QA 4 项非阻塞小优化收尾
1. **`GameSessionController.build()` 句柄一致性**：将 `final storage = await ref.watch(storageBundleProvider.future);` 改为 `final storage = await ref.watch(activeStorageBundleProvider.future);`，确保 `.sbk` 恢复重开数据库后，任何 controller 重建都优先使用 `reopenedStorageBundleProvider` 的最新有效句柄。
2. **`TreehouseScreen` 空槽位去示例硬编码**：将 `_kEquipSlotDescriptors` 与 `_kDecorSlotDescriptors` 中引用启航包专属名称（「星星探索头箍」「绿叶披风」「星光计算魔杖」「松果探索书包」「暖暖绿叶围巾」「松果大王」「森林星光灯笼」「橡果星图小地球仪」「暖暖苔藓编织地毯」）全部改为跨 1–5 年级多包通用的鼓励提示语。
3. **`StarlightShopEngine.computeDiscountedPrice` 保底 1 星尘**：当 `originalPrice > 0` 时，向下取整结果若 `< 1` 则钳位为 `1`，避免原价 `1` 星尘享 `50%` 折扣变成 `0` 星尘免费漏洞；`originalPrice <= 0` 保持返回 `0`。
4. **`drift_database_test.dart` 消除多实例警告日志**：在 `main()` 使用 `setUpAll`/`tearDownAll` 临时开启并恢复 `driftRuntimeOptions.dontWarnAboutMultipleDatabases = true`，保持测试控制台输出干净无噪声。

## Risks / Trade-offs

- **[风险] `video_player_android` 依赖 Media3 可能在合并清单中引入网络状态或未知权限** → **缓解**：保持 `AndroidManifest.xml` 中 `ACCESS_NETWORK_STATE` 的 `tools:node="remove"`，并在执行 `flutter build apk --debug` 后实际检查 `build/app/intermediates/merged_manifests/` 合并清单，确认零 `INTERNET`、零 `RECORD_AUDIO`、零 `ACCESS_NETWORK_STATE`；同时在静态守卫测试中封禁 `VideoPlayerController.network`/`networkUrl`。
- **[风险] 外部 `.sbp` 导入大体积 MP4 视频时，在内存一次性解压或 Web `localStorage` 写入超限** → **缓解**：IO 端在 `SbpArchiveCodec` 设 `256 MiB` 安全解压上限，落盘后立即释放内存字节；Web 预览端仅面向轻量 JSON/小资产扩展包，若浏览器 `localStorage` 配额不足则捕获异常并优雅提示中文错误、回滚状态不损坏现有数据。
- **[风险] `.sbk` 跨设备恢复后，`installed_packs` 表可能记录了新平板尚未导入的外部包 ID** → **缓解**：应用启动与恢复重载合并多包时，若某 `external_sbp` 记录对应本地目录缺失，记录提示并安全跳过该缺失外部包，绝不阻塞内置启航包加载，且家长端「内容包管理」标注状态以便重新导入。
- **[风险] `IslandMapScreen` 探索坞新增「微课剧场」与 `ParentHubScreen` 新增第 4 标签页在 `1024×600` 紧凑横屏下出现像素溢出** → **缓解**：探索坞采用紧凑内边距与自适应文字省略策略，家长端 4 标签页在 `< 1080dp` 自动采用两行等分布局；所有新增与修改页面均在 `1024×600` 与 `1280×800` 双分辨率下编排 Widget 零溢出断言测试。
- **[风险] 卸载外部包后，既有未解决错题、收藏绘本或穿戴装备引用外部包实体 ID 导致空指针** → **缓解**：全链路 UI（`MistakeStationScreen`、`TreehouseScreen`、`LearningReportAggregator`、`IslandMapScreen`、`VideoTheaterHubScreen`）对 `pack.*ById[id] == null` 采用安全空值过滤/降级展示，且数据库原始记录零删除，重新导入该包后立即无缝恢复全部展示。

## Migration Plan

1. **数据库零迁移兼容**：Drift 维持 `schemaVersion = 2`（14 表不变），既有 M1/M2/M3 SQLite 数据库与 `.sbk` 备份文件 100% 零迁移直接可用。
2. **Web 本地存储零迁移兼容**：`WebLocalGameStore` 继续兼容 v1/v2 `study_buddy_preview_v1` 快照，外部 `.sbp` 包文件存放在独立命名空间 `study_buddy_external_packs_v1`，回滚或清空互不干扰。
3. **验证与同步**：完成全部代码实现与自动化测试后，同步更新 `docs/ARCHITECTURE.md`（如有结构补充）与 `docs/ROADMAP.md`（归档时标明 M4 完成），全程不改动 `content-spec/schemas/`、`tools/content-kit/` 与 `content/packs/sh-2026-g1s1-starter/`。
