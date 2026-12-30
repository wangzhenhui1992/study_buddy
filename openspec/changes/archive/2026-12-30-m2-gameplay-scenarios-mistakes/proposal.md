# Proposal

## Why

M1（`m1-app-core-rpg-mvp`）已验证 Flutter 3.x 离线引擎、Drift SQLite + Web 双轨持久化、开场剧情与「森林数字桥（`bridge_builder`）」单副本闭环，但启航内容包 `sh-2026-g1s1-starter` 中仍有 3 个地图副本（`dng.g1s1.math.u01_pinecone_boss`、`dng.g1s1.math.u01_mistake_mist`、`dng.g1s1.literacy.u01_green_island`）、2 份导学资料（`mat.g1s1.math.u01_add10_preview`、`mat.g1s1.literacy.u01_sorting_story`）以及 7 种儿童互动题型尚未可玩。在 **M2** 里程碑中，我们需要一次性打通「预习导学 → 学科巩固与 Boss 战 → 作业 3 级渐进提示 → 错题自动收集与 SRS 间隔清雾 → 综合素养探索」核心学习闭环，让启航包内全部 4 个副本、8 道互动题与 2 份导学资料 100% 离线可玩。

## What Changes

- **对应里程碑**：`M2`（六大场景、11 种题型、5 大轻游戏外壳与错题 SRS 引擎，见 `docs/ROADMAP.md`）。
- **补齐全部 11 种儿童互动题型引擎与平板渲染器**：
  - 扩展纯 Dart `QuestionEvaluator` 与策略分发渲染面板 `QuestionInteractionPanel`，在 M1 已有 4 种题型（`single_choice_visual`、`true_false_visual`、`audio_listen_pick`、`fill_blank_tiles`）基础上，完整实现其余 7 种题型：`multi_choice_visual`（多选确认）、`matching_pairs`（彩色弧线连线与撤销）、`sorting_buckets`（点选分配 + 拖放双模式分类桶）、`ordering_sequence`（排序接龙与顺序调整）、`step_by_step_guided`（分步引导解构）、`spot_and_tap`（绘本画布热点坐标判定）、`speak_repeat`（100% 离线开口跟读舞台：慢速示范朗读 + 大麦克风声波动画 + 温和复听自评，严禁联网语音 API）。
  - 将多选项与多词块面板升级为响应式 `Wrap`/自适应分栏布局，确保 5+ 选项/词块在 `1024×600` 与 `1280×800` 横屏平板下零溢出且保持 `>= 72dp` 卡片高度与 `>= 12dp` 间距。
- **构建统一 5 大轻游戏副本外壳引擎（`play_session`）与搞笑 Boss 战状态机**：
  - 将 M1 `bridge_dungeon` 平滑演进为策略分发的统一副本引擎 `play_session`（完全兼容旧路由 `/dungeon/:dungeonId`），实现全部 5 大轻游戏外壳舞台：`bridge_builder`（魔法修桥）、`magic_kitchen`（魔法厨房，熬制驱雾彩虹果酱/宠物点心）、`bubble_sorting`（泡泡分拣，戳破漂浮泡泡入篮）、`boss_beam_battle`（搞笑 Boss 战：新增纯 Dart `BossBattleFsm`，支持顽皮松果大王 3 层护盾、星光射线破盾、`leaf_shield` 护盾叶子容错与非惩罚心跳兜底，通关触发 `sty.g1s1.pinecone_boss_victory` 并收藏 `pg.g1s1.pinecone_king_friends` 绘本页）、`treasure_hunt`（星空寻宝，点亮星辰脚印并开启宝箱），以及旧版未配 `game_mode` 的 v1.0 副本标准兜底舞台。
  - 升级 `DungeonCapabilityChecker` 与地图渲染，使启航包全部 4 个地图节点 100% 可玩；对未来扩展包中暂未识别的自定义模式保留温和语音兜底提示。
- **落地预习侦察卡、作业辅导（学伴实验室）与 3 级不剧透提示梯**：
  - 新增预习侦察页（`/preview` 与 `/preview/:materialId`），渲染 `learning-material` 分页绘本导学卡（支持 1–2 年级拼音、语音朗读、全部 4 类 `interactive_action` 卡片互动与内嵌 `quick_check_question_ids` 微自测），完成后发放轻量探索奖励、写入 `session_logs`（`scenario_type: "preview"`）并支持一键跳转对应主线副本。
  - 在答题页右下角固定 `>= 56dp`「伙伴提示」入口，严格按 `hint_ladder` 逐级解锁 L1 方向启发（显式标注免费、不扣满星）→ L2 方法拆解 → L3 关键示范，L1/L2 严禁泄密。
  - 新增独立「学伴实验室（作业辅导）」（`/homework`）与「素养探索」快捷入口（主岛底部儿童探索坞），支持按学科/知识点演练内容包内全部题目（涵盖语文象形字连线、英语听音与跟读、数学分步应用题、综合素养分类等）并查看完整 `error_diagnosis` 错因诊断、`remediation_tip` 与推荐导学卡跳转。
- **实现错题自动归集 + SRS-Lite（+1/3/7/14/30 天）+ 动态错题迷雾副本**：
  - 新增纯 Dart `SrsScheduler`：首次答错入库 `srs_stage = 0`（`+1` 天到期）；错题复习答对逐级晋升 `+1 → +3 → +7 → +14 → +30` 天，第 5 阶通过后写入 `resolved_at` 标记已掌握；复习再错回退 `srs_stage = 0`（`+1` 天）并合并累计 `error_tags`。
  - 新增纯 Dart `GameModeCompat`（与 `tools/content-kit/src/game-mode-compat.mjs` 兼容矩阵一致）与 `MistakeDungeonAssembler`：根据副本 `game_mode` 兼容矩阵与到期/未解决优先级动态组装 5–8 题（按副本 `min_questions..max_questions` 与实际错题数弹性收敛，穿插题型避免单调；零错题时展示温和“迷雾已清空”祝贺与自选热身入口）；通关后原子更新 `mistake_records` SRS 阶段并显著提升 `kp_mastery`。
  - 新增「错题清雾站」（`/mistakes`），展示待清雾/已掌握统计、高频错因标签、补救建议与一键发起清雾挑战；同步扩展 `GameStorageBundle`（保持 Drift SQLite `schemaVersion = 1` 零破坏，双轨实现 Drift 与 `WebLocalGameStore` 错题查询/更新/事务去重并补齐共享契约测试）。
- **补齐音频闪避（Audio Ducking）、交互 SFX、本地自适应导演与 M1 QA 加固**：
  - `AudioVoiceService` 增加温和交互 SFX 钩子（`SfxCue`）与纯 Dart 可单测的 `AudioDuckingController` 状态机（人声朗读时 BGM 闪避至 `25%`，播完平滑恢复至 `100%`，遵守静音偏好）。
  - 新增纯 Dart 本地规则型自适应导演基础版 `AdaptiveDirector`：同一题连续答错 2 次主动弹出伙伴 L1 温和启发邀请气泡（含推荐导学卡入口），100% 离线确定性规则、零联网 LLM。
  - 完成 M1 QA 遗留加固：`AndroidManifest.xml` 通过 `tools:node="remove"` 显式剥离传递依赖 `ACCESS_NETWORK_STATE` 并同步更新安全守卫测试；为全应用异步持久化提交按钮补齐 `try/catch/finally` 防止异常导致按钮永久卡死。

### Scope 边界

- **In Scope**：
  - 全 11 种互动题型纯 Dart 判题器与儿童平板渲染组件（含响应式防溢出布局与 100% 离线 `speak_repeat` 自评舞台）。
  - 统一 `play_session` 副本引擎、5 大轻游戏外壳舞台 + v1.0 标准兜底舞台、`BossBattleFsm` 与全地图 4 节点 100% 可玩。
  - 预习侦察导学卡（`mat.g1s1.math.u01_add10_preview`、`mat.g1s1.literacy.u01_sorting_story`）、3 级不剧透提示梯 UI、学伴实验室（作业辅导）、错题清雾站与素养探索快捷入口。
  - 纯 Dart `SrsScheduler`、`GameModeCompat`、`MistakeDungeonAssembler`、`AdaptiveDirector`、`AudioDuckingController` 与双轨持久化错题 SRS 读写契约。
  - M1 QA 加固（`AndroidManifest.xml` 权限剥离 + 异步提交 `try/catch/finally`）、完整单元/契约/Widget/端到端测试与 Android APK / Web 双端构建验证。
- **Out of Scope（留给 M3 / M4）**：
  - 秘密树屋深度换装、宠物喂食与 3 阶段进化演进、5 大槽位装备穿戴、叮当熊铁匠铺（锻造/升星/合成）、松鼠阿栗星光商城（星尘购买与每日轮换）、日/周任务与温和打卡休息卡、20 分钟护眼休息提醒与每日时长上限、家长门禁完整配置/学情报告与 `.sbk` 备份恢复 → **M3**。
  - 离线 MP4 微课视频播放器（含暂停互动题与分镜图文降级）及外部 `.sbp` 离线内容包导入管理 → **M4**。

### 儿童安全与离线可用性检查

- **100% 本地离线与零网络权限**：不新增任何 `pubspec.yaml` 运行时依赖；`AndroidManifest.xml` 零 `INTERNET` 权限且用 `tools:node="remove"` 剥离传递依赖 `ACCESS_NETWORK_STATE`；`speak_repeat` 开口跟读严禁调用任何云端语音识别/评测 API。
- **零账号、零社交、零广告、零内购、零外链**：无登录注册、无排行榜/聊天、无广告或支付 SDK、无外部 URL 或 WebView；所有学习资料、题目、提示与错因均从本地 `LoadedContentPack` 读取，源码零硬编码学科内容。
- **儿童正向交互与教学底线**：所有主按钮热区 `>= 56dp`、答题选项卡高度 `>= 72dp`、间距 `>= 12dp`、带 `300ms` 防抖；提示梯 L1/L2 严禁泄密且 L1 提示永不扣满星；Boss 战与错题复习严禁失败踢出或严厉惩罚。

### 可运行验收标准

1. `node scripts/sync-starter-pack.mjs --check` 与 `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 退出码均为 `0`。
2. `cd app && flutter analyze` 0 error / 0 warning；安全守卫测试确认零禁止依赖、零外链、`domain/` 零 UI/IO 导入，且主清单移除 `ACCESS_NETWORK_STATE`。
3. `cd app && flutter test` 全绿通过（涵盖 11 种题型判题与渲染 Widget 测试、5 大轻游戏外壳与 `BossBattleFsm` 测试、预习/作业 3 级提示梯/错题 SRS 5 阶调度与动态组装单测、Drift 与 WebLocalGameStore 双轨错题契约测试、Audio Ducking 与自适应导演单测、以及 M2 端到端持久化闭环测试）。
4. `cd app && flutter build apk --debug` 与 `cd app && flutter build web` 均成功构建；检验合并后的 Android 清单确认无活跃网络权限。
5. 端到端离线可玩闭环可复现：预习侦察卡（图文/拼音/朗读/微自测）→ 一键进入「森林数字桥（`bridge_builder`）」故意答错触发温和反馈与 2 次错后伙伴 L1 启发邀请并通关 → 解锁并挑战「顽皮松果大王（`boss_beam_battle`）」（含 `step_by_step_guided` 题型与 3 层破盾），触发 `sty.g1s1.pinecone_boss_victory` 收藏第 2 页绘本 → 进入「错题迷雾山谷（`magic_kitchen`）」自动组装刚才答错的题目通关并推进 SRS 阶段 → 通关「绿色家园分类大冒险（`bubble_sorting` + `sorting_buckets`）」→ 在「学伴实验室」体验语文连线与英语跟读并查看错因诊断 → 杀进程重启后全部错题 SRS、星级、绘本页与掌握度完整保留。

## Capabilities

### New Capabilities
- `interactive-question-engine`: 全 11 种儿童互动题型的纯 Dart 判题逻辑与平板优先声明式渲染面板（含离线 `speak_repeat` 自评舞台、双模式分类桶、弧线连线与响应式防溢出布局）。
- `five-game-mode-shells`: 统一 `play_session` 副本策略分发引擎，完整覆盖 5 大轻游戏外壳（`bridge_builder`、`magic_kitchen`、`bubble_sorting`、`boss_beam_battle` 含 `BossBattleFsm`、`treasure_hunt`）与 v1.0 标准兜底舞台，集成双轨 Audio Ducking、SFX 钩子与本地规则型自适应导演基础版。
- `preview-homework-and-srs-mistakes`: 预习侦察导学卡、作业辅导「学伴实验室」与 3 级不剧透提示梯 UI、错题自动归集 + 5 阶 SRS 间隔复习调度（`+1/3/7/14/30` 天）、动态错题迷雾副本组装器、「错题清雾站」及综合素养探索场景闭环。

### Modified Capabilities
- `island-map-and-bridge-dungeon`: 升级橡果森林岛地图能力检测、六大场景底部快捷探索坞与统一副本引擎——启航包全部 4 个地图节点 100% 可玩，扩展 `PlaySessionFsm` 支持全 11 题型与错题 SRS 结算，升级离线音频服务支持闪避与音效，并落实 M1 QA 权限剥离与异步提交防护加固。

## Impact

- **纯 Dart 领域层（`app/lib/domain/`）**：
  - 扩展 `question_evaluator.dart`、`dungeon_capability_checker.dart`、`play_session_fsm.dart`、`domain_entities.dart`、`game_repositories.dart`、`game_storage_bundle.dart`。
  - 新增 `domain/dungeon/game_mode_compat.dart`、`domain/dungeon/boss_battle_fsm.dart`、`domain/dungeon/adaptive_director.dart`、`domain/srs/srs_scheduler.dart`、`domain/srs/mistake_dungeon_assembler.dart`。
- **数据与音频层（`app/lib/data/`）**：
  - 扩展 `drift_repositories.dart` 与 `web_local_game_store.dart`（保持 `schemaVersion = 1`，零破坏升级错题查询/更新与结算事务去重）；扩展 `audio_voice_service.dart`、`audio_voice_impl.dart` 并新增 `audio_ducking_controller.dart`。
- **特性 UI 与路由层（`app/lib/features/`、`app/lib/app_router.dart`）**：
  - 演进 `features/play_session/`（兼容导出 `BridgeDungeonScreen` 与 `/dungeon/:dungeonId`），新增 4 大舞台画布、7 种题型渲染器、右下角 3 级提示梯面板、`features/preview_guide/`、`features/homework_lab/`、`features/mistake_station/`，更新 `IslandMapScreen` 接入全可玩节点与探索坞，加固 `OnboardingScreen`/`StoryTheaterScreen` 异步提交异常处理。
- **平台配置与测试（`app/android/`、`app/test/`）**：
  - 更新 `app/android/app/src/main/AndroidManifest.xml` 剥离传递依赖 `ACCESS_NETWORK_STATE`；新增并更新单元、双轨存储契约、安全守卫、Widget 与端到端持久化测试。
- **只读边界**：不修改 `content-spec/schemas/`、`tools/content-kit/` 与 `content/packs/sh-2026-g1s1-starter/`，保持内容层与引擎层严格解耦。
