# Design — M2 六大场景、11 种题型、5 大游戏外壳与错题 SRS 引擎

## Context

参见 `proposal.md` 的背景与动机。M1（`m1-app-core-rpg-mvp`）已交付 Flutter 3.x 单体 4 层架构（`domain/` → `content_engine/` → `data/` → `features/`）、11 张 Drift SQLite 表（`schemaVersion = 1`）与 `WebLocalGameStore` 双轨持久化、全部 9 份启航包 JSON 强类型索引（`LoadedContentPack`），以及「森林数字桥（`bridge_builder`）」与 4 种基础题型。

当前实盘约束与既定边界：
- **零新增运行时依赖**：`app/test/security/dependency_and_safety_guard_test.dart` 维护严格运行时依赖白名单（`flutter`, `material_ui`, `flutter_riverpod`, `go_router`, `drift`, `sqlite3_flutter_libs`, `path_provider`, `path`, `just_audio`, `flutter_tts`, `collection`, `web`），M2 全部能力均在既有依赖内完成，绝不引入网络/广告/支付/语音云 SDK。
- **内容层只读与严格解耦**：`content/packs/sh-2026-g1s1-starter/` 已包含完整 4 个副本、8 道题、2 份导学资料（`mat.g1s1.math.u01_add10_preview`、`mat.g1s1.literacy.u01_sorting_story`）与 4 章剧情（含 `sty.g1s1.pinecone_boss_victory`），M2 不修改内容包 JSON，所有新玩法由声明式数据驱动。
- **纯 Dart 领域红线**：`app/lib/domain/` 严禁导入 `flutter`、`material_ui`、`drift`、`dart:io` 或平台插件，确保全部核心规则秒级单测。

## Goals / Non-Goals

**Goals:**
1. 以模块化策略模式扩展至全部 **11 种儿童互动题型**与 **5 大轻游戏外壳 + v1.0 兜底舞台**，消除单文件膨胀并保证 `1024×600` / `1280×800` 横屏零溢出。
2. 建立纯 Dart、不可变、100% 可单测的 M2 领域核心：`QuestionEvaluator`（11 题型）、`GameModeCompat`、`BossBattleFsm`、`SrsScheduler`（`+1/3/7/14/30` 天 5 阶）、`MistakeDungeonAssembler`、`AdaptiveDirector` 与 `AudioDuckingController`。
3. 在不破坏 M1 数据库（保持 `schemaVersion = 1`）与路由（保持 `/dungeon/:dungeonId`）的前提下，双轨（Drift SQLite + `WebLocalGameStore`）同步落地错题 SRS 读写事务与预习完成事务。
4. 落地预习侦察、作业辅导「学伴实验室」与右下角 3 级不剧透提示梯、「错题清雾站」与「素养探索」场景入口，并完成 M1 QA 遗留加固（`AndroidManifest.xml` 剥离 `ACCESS_NETWORK_STATE` 与全应用异步提交 `try/catch/finally`）。

**Non-Goals:**
- 不实现 M3 范畴（树屋换装/宠物喂食进化、5 槽位装备穿戴、铁匠铺锻造/升星、星光商城购买、日/周任务打卡、20 分钟护眼/每日时长上限、家长门禁/学情报告/`.sbk` 备份恢复）。
- 不实现 M4 范畴（离线 MP4 微课视频播放器、外部 `.sbp` 扩展包导入）。
- 不新增 Android `RECORD_AUDIO` 权限或接入任何联网语音/大模型接口。

## Architecture & Module Blueprint

```text
app/lib/
├── domain/                               # 第 1 层：纯 Dart 领域规则（零 Flutter/Drift/IO 依赖）
│   ├── dungeon/
│   │   ├── game_mode_compat.dart         # [新增] 5 大外壳 × 11 题型兼容矩阵（对齐 content-kit）
│   │   ├── question_evaluator.dart       # [扩展] 全 11 题型判题 + evaluateGuidedStep + 错因匹配
│   │   ├── boss_battle_fsm.dart          # [新增] Boss 护盾/星光射线/护盾叶子/非惩罚心心状态机
│   │   ├── adaptive_director.dart        # [新增] 离线确定性导演（同题连错 2 次邀请 L1 提示）
│   │   ├── dungeon_capability_checker.dart # [升级] 全 5 外壳 + 11 题型 + dynamic_mistakes + v1.0 兜底
│   │   └── play_session_fsm.dart         # [扩展] 协同 Boss/导演/3级提示系数/错题 SRS 结算输出
│   ├── srs/
│   │   ├── srs_scheduler.dart            # [新增] +1/3/7/14/30 天 5 阶调度、回退、错因聚合
│   │   ├── mistake_dungeon_assembler.dart# [新增] 按兼容矩阵与到期/未解决优先组装并穿插题型
│   │   └── srs.dart                      # [新增] barrel export
│   ├── models/domain_entities.dart       # [扩展] MistakeRecord.copyWith(clearResolvedAt/errorTags/wrongAnswerJson) + 值相等
│   └── repositories/
│       ├── game_repositories.dart        # [扩展] DungeonProgressRepository 错题查询/更新/去重写入方法
│       └── game_storage_bundle.dart      # [扩展] DungeonSettlementWriteRequest.mistakeUpdates + completePreviewTransaction
├── data/                                 # 第 3 层：双轨存储与离线音频
│   ├── db/drift_repositories.dart        # [扩展] Drift SQLite 错题 SRS 查询/去重/更新与预习事务
│   ├── storage/web_local_game_store.dart # [扩展] WebLocalGameStore 100% 对等实现
│   └── audio/
│       ├── audio_ducking_controller.dart # [新增] 纯 Dart Audio Ducking 状态机（1.0 ↔ 0.25）
│       ├── audio_voice_service.dart      # [扩展] SfxCue 枚举、playSfx 钩子与 ducking 状态暴露
│       └── audio_voice_impl.dart         # [扩展] speak try/finally 自动闪避恢复 + SFX 安全降级
└── features/                             # 第 4 层：平板儿童端 UI（零直接 DB 导入）
    ├── play_session/                     # [演进] 统一副本策略引擎（bridge_dungeon 保留兼容导出）
    │   ├── play_session_screen.dart      # 统一舞台容器、右下角 3 级提示梯、导演气泡、空错题祝贺
    │   ├── hint_ladder_panel.dart        # 右下角 >=56dp「伙伴提示」与 L1/L2/L3 逐级卡片
    │   ├── stages/                       # 5 大轻游戏外壳舞台 + v1.0 标准兜底舞台
    │   │   ├── game_mode_stage_factory.dart
    │   │   ├── magic_kitchen_stage_canvas.dart
    │   │   ├── bubble_sorting_stage_canvas.dart
    │   │   ├── boss_beam_battle_stage_canvas.dart
    │   │   ├── treasure_hunt_stage_canvas.dart
    │   │   └── standard_adventure_stage_canvas.dart
    │   └── question_renderers/           # 模块化 11 题型渲染组件
    │       ├── question_interaction_panel.dart
    │       ├── choice_renderers.dart     # single / multi / true_false / audio_listen_pick（响应式 Wrap）
    │       ├── fill_blank_renderer.dart  # fill_blank_tiles（响应式 Wrap 防 5+ 词块溢出）
    │       ├── matching_pairs_renderer.dart
    │       ├── sorting_buckets_renderer.dart
    │       ├── ordering_sequence_renderer.dart
    │       ├── step_by_step_renderer.dart
    │       ├── spot_and_tap_renderer.dart
    │       └── speak_repeat_renderer.dart
    ├── preview_guide/                    # [新增] 预习侦察列表 + 分页导学卡 + 4类互动 + 微自测
    ├── homework_lab/                     # [新增] 学伴实验室（学科/KP筛选、全题演练、完整错因补救）
    ├── mistake_station/                  # [新增] 错题清雾站（待清雾/已掌握、高频错因、一键清雾）
    ├── literacy_explore/                 # [新增] 素养探索轻枢纽（关联素养故事导学卡与探索副本）
    └── island_map/island_map_screen.dart # [扩展] 全 4 节点可玩 + 底部探索坞（>=56dp 4大场景入口）
```

### 路由扩展与向后兼容（`app_router.dart`）

- 保留既有全部路由：`/boot`、`/onboarding`、`/story/:storyId`、`/island`、`/treehouse`、`/dungeon/:dungeonId`（指向统一 `PlaySessionScreen`；原 `BridgeDungeonScreen` 保留为薄包装导出，零破坏既有 M1 测试）。
- 新增声明式场景路由：
  - `/preview`（全部导学资料入口）与 `/preview/:materialId`（单份导学卡 + 微自测，支持 `?nextDungeon=<id>` 一键跳转）
  - `/homework`（学伴实验室，支持可选 `?subject=<subject>&kpId=<kpId>` 预筛选）
  - `/mistakes`（错题清雾站）与 `/mistake-session`（跨学科全题型兼容的 ad-hoc 清雾会话，覆盖语文/英语/数学/素养全部错题）
  - `/literacy`（综合素养探索入口，展示素养导学故事与 `literacy_adventure` 副本）

## Decisions

### 决策 1：保持 Drift SQLite `schemaVersion = 1`，以事务去重实现错题 SRS 演进
- **选择方案**：不提升 `schemaVersion`，直接复用 M1 已预置的 `mistake_records` 10 字段表与 `idx_mistake_records_profile_review` 索引；在 `DungeonProgressRepository` 新增 `listActiveMistakes`、`listDueMistakes`、`upsertMistakeOnWrong`、`updateMistake`，并在 `runSettlementTransaction` 中统一原子落库错题新增/去重回退与 SRS 晋级。
- **选型理由**：M1 建表时已完整预留 `srs_stage`、`next_review_at`、`resolved_at`、`error_tags_json`、`wrong_answer_json`；通过仓储层按 `(profileId, questionId)` 合并活跃记录即可防止重复错题膨胀，零结构变更风险且保持与 M3 `.sbk` 备份格式的完全向后兼容。
- **备选方案**：升至 `schemaVersion = 2` 为 `(profile_id, question_id)` 增加 `UNIQUE` 约束并做表重建迁移。
- **未采用原因**：SQLite 增加唯一索引需重建表并处理历史可能重复的 M1 数据，而逻辑去重同时适配 Drift 与 `WebLocalGameStore` 且维护成本更低。

### 决策 2：统一策略分发副本引擎 `play_session` + 兼容 `BridgeDungeonScreen` 外观
- **选择方案**：以 `PlaySessionScreen` 承载公共顶部进度栏、题干朗读、右下角 3 级提示梯、自适应导演气泡、错因温和反馈与原子结算，仅将上方舞台通过 `GameModeStageFactory` 按 `dungeon.gameMode?.kind` 策略分发给 6 个轻量 Canvas 组件（5 大轻游戏外壳 + 1 个 v1.0 标准兜底），同时保留 `BridgeDungeonScreen` 薄包装兼容 M1 测试键名。
- **选型理由**：避免把 5 种外壳复制出 5 份重复答题与结算页面；新增任意新副本 JSON 零改代码即可自动匹配舞台。
- **备选方案**：为每个 `game_mode` 编写独立 Screen 与路由（如 `/boss/:id`、`/kitchen/:id`）。
- **未采用原因**：重复逻辑高，极易导致提示梯、错题收集、音频闪避在不同外壳间行为漂移。

### 决策 3：100% 离线 `speak_repeat` 采用“慢速示范 + 声波节奏跟读 + 温和自评”，零云端 API 且零麦克风录音依赖
- **选择方案**：`speak_repeat` 先由 `AudioVoiceService` 慢速播报 `target_utterance`（离线预置音频优先，缺省降级本地 TTS），点击 `>= 72dp` 大麦克风按钮后播放柔和本地声波律动动画引导孩子开口模仿跟读，随后呈现「再听示范」「我读好啦」自评确认按钮；判题器接受非空确认信号并给予正向语音鼓励。
- **选型理由**：100% 遵守零网络与零新依赖白名单，不申请敏感 `RECORD_AUDIO` 权限消除家长隐私顾虑，在安卓平板、无麦模拟器及 Web 预览上表现完全一致。
- **备选方案**：引入第三方本地录音插件回放或调用云端语音打分 API。
- **未采用原因**：云端语音 API 触碰儿童安全离线红线；本地录音插件会引入新原生权限与跨平台兼容性负担，超出 M2 克制边界。

### 决策 4：低龄平板友好的双模式 `sorting_buckets`、点选弧线 `matching_pairs` 与响应式 `Wrap`
- **选择方案**：
  - `sorting_buckets` 同时支持 **点选分配**（点击物品高亮 → 点击目标分类桶）与 **拖拽磁吸**（`Draggable` + 带 `+16dp` 容错热区的 `DragTarget`），点击桶内物品标签可随时撤回。
  - `matching_pairs` 采用双列大卡 + `CustomPainter` 柔和彩色贝塞尔弧线，支持点击左侧再点右侧连线与点击已连线项撤销（兼顾低龄儿童手指精准度与测试稳定性）。
  - `multi_choice_visual`、`single_choice_visual` 与 `fill_blank_tiles`（5+ 词块）全部改用 `LayoutBuilder` + 响应式 `Wrap`/自适应网格，杜绝 `Row` 水平溢出。
- **备选方案**：仅支持长按拖拽分类和手势划屏连线。
- **未采用原因**：6–7 岁一年级儿童在大屏平板上连续拖拽容易断触导致挫败，点选 + 拖拽双模式可显著提升独立完成率。

### 决策 5：错题组装器采用「到期优先 → 未解决补位 → 题型穿插」双层策略与全题型清雾站
- **选择方案**：
  - `SrsScheduler` 严格执行 5 阶间隔 `[1, 3, 7, 14, 30]` 天：新错题入库 `srs_stage = 0`（`+1` 天）；每次复习首答正确依次推进 `stage 1(+3d) → 2(+7d) → 3(+14d) → 4(+30d) → 5(resolved_at = now)`；复习再错重置 `stage = 0`（`+1` 天）并去重合并 `error_tags`。
  - `MistakeDungeonAssembler` 在动态组装 `dynamic_mistakes` 副本时先过滤 `GameModeCompat.isCompatible(modeKind, q.gameplayType)`，优先抽取到期错题（`nextReviewAt <= nowMs`），若未满目标题数（默认 `minQuestions..maxQuestions`，常规 5–8 题）则顺位补入当日刚答错的未解决错题（`resolvedAt == null && nextReviewAt > nowMs`），并尽量错开相邻题目的 `gameplay_type`。
  - 地图节点 `dng.g1s1.math.u01_mistake_mist` 遵守 `magic_kitchen` 兼容矩阵；独立「错题清雾站」发起的 `/mistake-session` 采用全题型兼容模式（`boss_beam_battle` 兼容全 11 题型），确保语文 `matching_pairs`、英语 `audio_listen_pick`/`speak_repeat` 等错题同样可一站清雾，绝不变成孤儿错题。
- **备选方案**：仅允许 `nextReviewAt <= nowMs` 的严格到期错题进入错题副本。
- **未采用原因**：会导致孩子当天在主线答错后立刻点进「错题迷雾山谷」看到空列表，既损害垂直切片体验也不符合主动复习直觉；分层优先级既尊重 SRS 科学调度又照顾即时清雾意愿。

### 决策 6：纯 Dart `AudioDuckingController` + `SfxCue` 钩子与 `AndroidManifest.xml` 权限剥离
- **选择方案**：
  - 新增纯 Dart `AudioDuckingController`（管理 `bgmEnabled`、`sfxEnabled`、`isVoiceActive` 与 `currentBgmVolume`：`1.0 ↔ 0.25`，禁音时恒为 `0.0`），接入 `AudioVoiceImpl.speak()` 的 `try/finally` 块确保异常亦必恢复音量；`playSfx(SfxCue)` 优先播放就绪本地音效并在缺失资产时静默安全降级。
  - 在 `app/android/app/src/main/AndroidManifest.xml` 添加 `xmlns:tools="http://schemas.android.com/tools"` 与 `<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" tools:node="remove" />`，并同步升级 `dependency_and_safety_guard_test.dart` 校验“主清单严禁 `INTERNET`，且若出现 `ACCESS_NETWORK_STATE` 必须带有 `tools:node="remove"`”。
- **备选方案**：引入 Flame Audio 游戏引擎管理多轨混音，或替换 `just_audio` 以避免传递权限。
- **未采用原因**：引入 Flame 属过度工程；Android Manifest Merger 的 `tools:node="remove"` 是官方标准零成本移除传递权限机制。

### 决策 7：内容层与引擎层边界及未来 `.sbk` 备份兼容性
- **数据边界**：`content/` 保持纯声明式 JSON，所有 11 题型结构、3 级 `hint_ladder`、`error_diagnosis.remediation_tip`、导学卡 `slides[]` 与 `game_mode` 均由 `LoadedContentPack` 只读加载；`app/lib/` 严禁硬编码题目、单元名或错因文本。
- **数据库与 `.sbk` 兼容**：Drift SQLite 维持 `schemaVersion = 1`，`WebLocalGameStore` 快照维持 `schema_version = 1`；所有 M2 新增持久化记录均落入既有 `mistake_records`、`kp_mastery`、`dungeon_progress`、`session_logs`、`child_profiles`、`story_progress` 表，完全兼容未来 M3 单文件 SQLite `VACUUM INTO` `.sbk` 导出与恢复规范。

## Risks / Trade-offs

- **[Risk] 1024×600 低高度横屏平板上，复杂题型（`matching_pairs`、`sorting_buckets`、`step_by_step_guided`）叠加上方舞台与底部提示梯按钮可能出现垂直拥挤或溢出** → **Mitigation**：采用紧凑高度阈值（`maxHeight < 650`）动态压缩舞台高度占比（30–34%），题干与答题区放入可滚动卡片容器并配备响应 `Wrap`，且将右下角「伙伴提示」固定在稳定锚点不遮挡提交按钮；在 `1024×600` 与 `1280×800` 双视口执行全部 11 题型 Widget 零溢出测试。
- **[Risk] M1 既有 Widget 测试（特别是 `island_map_widget_test.dart`）原本断言 `green_island` 弹出 M2 预告** → **Mitigation**：本变更已在 `specs/island-map-and-bridge-dungeon/spec.md` 中显式更新该规格，并同步更新 `island_map_widget_test.dart`：验证启航包全部 4 节点可玩，同时用测试夹具注入未知 `game_mode` 验证降级预告能力依然有效。
- **[Risk] `AndroidManifest.xml` 加入 `ACCESS_NETWORK_STATE` 的 `tools:node="remove"` 后，M1 原有简单字符串不包含断言会误报失败** → **Mitigation**：同步增强 `dependency_and_safety_guard_test.dart`，改为精确正则校验主清单不含 `INTERNET` 且禁止任何不带 `tools:node="remove"` 的 `ACCESS_NETWORK_STATE` 声明，并在 APK 构建后检验合并产物清单。
- **[Risk] 双轨持久化（Drift SQLite vs `WebLocalGameStore`）在错题去重、SRS 阶段回退与预习事务中发生行为漂移** → **Mitigation**：所有新增仓储方法与事务均写入共享契约套件 `storage_contract_test.dart`，由同一组测试在 Drift 内存 SQLite 与 `WebLocalGameStore` 双端同步执行验收。
- **[Risk] 异步持久化在异常场景下按钮锁死** → **Mitigation**：统一审查并加固 `OnboardingScreen`、`StoryTheaterScreen`、`PlaySessionScreen`、`PreviewGuideScreen` 中所有异步提交路径，严格使用 `try / catch / finally` 复位 loading 状态并给出温和儿童重试提示，并补充异常注入 Widget 测试。

## Migration Plan

- **数据库迁移**：无需表结构迁移（`schemaVersion` 保持 `1`），既有 M1 本地数据库文件可直接原地升级运行。
- **代码平滑迁移**：
  1. 先落地 `[Domain/Data]` 纯 Dart 引擎、双轨存储扩展与音频闪避，保障全部既有 56 项 M1 测试持续全绿。
  2. 将 `features/bridge_dungeon/` 逻辑平滑迁入 `features/play_session/` 并保留 `BridgeDungeonScreen` 薄包装导出，确保增量构建期间零断链。
  3. 依次交付 7 种新题型渲染器、4 种新轻游戏舞台、预习/学伴实验室/错题清雾站/素养探索 UI，最后执行 `[Integration/QA]` 全量端到端与双端构建验收。
- **回滚策略**：因未改动 SQLite 表结构与内容包 JSON，任何模块异常均可安全回退代码而不损毁用户本地存档。
