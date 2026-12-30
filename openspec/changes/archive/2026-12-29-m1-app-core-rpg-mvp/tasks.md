# Tasks

> 协作分工提示：标注 `[Domain/Data]` 的任务对应 `flutter-domain-engineer`（领域层、内容包引擎、Drift SQLite 与双轨音频）；标注 `[Game UI/UX]` 的任务对应 `flutter-game-ui-engineer`（绘本视觉系统、自绘矢量插画与儿童平板可玩页面）；标注 `[Integration/QA]` 为端到端集成与双端构建门禁。

## 1. 工程骨架与内容包同步（`[Domain/Data]`）

- [x] 1.1 使用 `flutter create --platforms=android,web --org=local.studybuddy --project-name=study_buddy app` 初始化 `app/` 工程，配置 `app/pubspec.yaml`（严格遵守 `design.md` 安全白名单依赖）、`app/analysis_options.yaml` 及 Android 横屏平板清单属性；新增静态安全守卫测试 `app/test/security/dependency_and_safety_guard_test.dart` 扫描 `pubspec.yaml` 与 `lib/` 零禁止网络/广告/内购依赖及零外链；验证：`cd app && flutter pub get && flutter test test/security/dependency_and_safety_guard_test.dart`。
- [x] 1.2 编写确定性资产同步脚本 `scripts/sync-starter-pack.mjs`（先调用 `tools/content-kit` 校验 `content/packs/sh-2026-g1s1-starter/`，再镜像同步全部 JSON 与资源至 `app/assets/packs/sh-2026-g1s1-starter/`，并支持 `--check` 逐文件 SHA-256 漂移检查），同时在 `app/pubspec.yaml` 注册所有内置内容包资产目录；验证：`node scripts/sync-starter-pack.mjs && node scripts/sync-starter-pack.mjs --check`。

## 2. 声明式内容包运行时引擎（`[Domain/Data]`）

- [x] 2.1 在 `app/lib/domain/pack_models/` 实现严格对齐 10 份 JSON Schema 与启航包全部 9 份 JSON 的强类型不可变只读模型（Manifest、Curriculum/Unit/KP、LearningMaterial、QuestionItem/HintStep/ErrorDiagnosis、Dungeon/GameMode/MapNode/StoryTriggers、VideoLesson、GamificationCatalog/Companion/Reward、StoryChapter/Island/StoryNode/StorybookPage、ShopForgeConfig）；验证：`cd app && flutter analyze lib/domain/pack_models`。
- [x] 2.2 在 `app/lib/content_engine/` 实现 `PackAssetSource`、`PackSecurityGuard`（递归拦截 `http://`/`https://`/`www.` 与 `..` 路径穿越、校验 `guaranteed_success == true` 与 `anti_monetization_declaration` 全真及纯 `stardust` 货币）及 `PackRepository`（按 `pack.manifest.json` 加载全部 9 份 JSON 并构建跨文件只读内存索引）；编写 `app/test/content_engine/pack_repository_test.dart` 覆盖合法启航包全量索引与外链/路径穿越/反儿童经济拦截测试；验证：`cd app && flutter test test/content_engine/pack_repository_test.dart`。

## 3. 纯 Dart 核心领域引擎与状态机（`[Domain/Data]`）

- [x] 3.1 在 `app/lib/domain/models/` 与 `app/lib/domain/avatar/avatar_growth_calculator.dart` 实现不可变角色档案/伙伴/背包领域模型与成长计算器（`xpToNextLevel = 100 + (L - 1) * 40`、跨级连升、4 成长阶段映射、星尘与材料非负钳位、亲密度只增不减与 3 阶段进化阈值判定）；编写 `app/test/domain/avatar_growth_calculator_test.dart`；验证：`cd app && flutter test test/domain/avatar_growth_calculator_test.dart`。
- [x] 3.2 在 `app/lib/domain/story/story_player_fsm.dart` 实现纯 Dart 离线分支对话状态机 `StoryPlayerFsm`（`entry_node_id` 起步、`next_node_id` 推进、`choices[]` 分支与 `bond_delta` 累计、防环与悬空节点保护、终态 `is_ending` 汇总 `reward_ids` 与 `storybook_page`）；编写 `app/test/domain/story_player_fsm_test.dart` 覆盖 `sty.g1s1.acorn_opening` 双分支与异常环路拦截；验证：`cd app && flutter test test/domain/story_player_fsm_test.dart`。
- [x] 3.3 在 `app/lib/domain/dungeon/` 实现 `QuestionEvaluator`（支持 `single_choice_visual`、`true_false_visual`、`audio_listen_pick`、`fill_blank_tiles` 判题与 `error_diagnosis` 匹配）、`PlaySessionFsm`（1–3 星评定、首通/重玩 XP、星尘、亲密度、固定/满星掉落、可注入种子 `material_drops` 及 `kp_mastery` 更新）、`DungeonUnlockEvaluator` 与 `DungeonCapabilityChecker`；编写 `app/test/domain/play_session_fsm_test.dart`；验证：`cd app && flutter test test/domain/play_session_fsm_test.dart`。

## 4. 本地持久化双轨层与离线语音适配（`[Domain/Data]`）

- [x] 4.1 在 `app/lib/domain/repositories/` 定义 5 个纯 Dart 仓库接口与 `GameStorageBundle`，在 `app/lib/data/db/app_database.dart` 定义面向 M1–M4 的全部 11 张 Drift SQLite 表（`schemaVersion = 1` 与 `MigrationStrategy`）并生成 `app_database.g.dart`，实现 `drift_repositories.dart`（含原子事务结算与故事完成写入）；编写 `app/test/data/drift_database_test.dart` 覆盖 11 表创建、版本校验、事务原子性、异常回滚及重开持久化恢复；验证：`cd app && dart run build_runner build --delete-conflicting-outputs && flutter test test/data/drift_database_test.dart`。
- [x] 4.2 实现 Web 预览轻量本地存储 `app/lib/data/storage/storage_factory_web.dart`（`WebLocalGameStore`：内存 + `localStorage` JSON 快照，零 WASM 依赖）与条件导入工厂 `storage_factory.dart` / `storage_factory_io.dart`；编写共享契约测试 `app/test/data/storage_contract_test.dart` 同时验证 Drift（内存 SQLite）与 `WebLocalGameStore` 行为 100% 对齐；验证：`cd app && flutter test test/data/storage_contract_test.dart`。
- [x] 4.3 实现双轨离线语音服务 `app/lib/data/audio/`（`AudioVoiceService`：本地音频资产优先走 `just_audio`，缺失/planned 降级 `flutter_tts` 并全捕获异常防阻塞）及 Riverpod 全局状态绑定 `app/lib/features/providers/`（启动加载、档案/伙伴/背包/剧情/副本进度响应式 Notifier）；编写 `app/test/data/audio_voice_service_test.dart`；验证：`cd app && flutter test test/data/audio_voice_service_test.dart`。

## 5. 绘本视觉系统、自绘插画与角色/剧情/树屋 UI（`[Game UI/UX]`）

- [x] 5.1 实现温暖护眼绘本风主题与大热区通用组件 `app/lib/features/shared/theme/`（`#FFF9EE` 奶油底色、护眼低饱和森林/天空配色、>=56dp 弹性主按钮、>=72dp 答题卡、300ms 防连点保护）及矢量/Canvas 自绘插画库 `app/lib/features/shared/art/`（`PackArtworkView`、`CompanionIllustration` 覆盖米粒/墨墨/泡泡 × 7 种情绪、橡果森林岛地图画布、魔法木桥舞台画布、秘密树屋与绘本插画）；验证：`cd app && flutter analyze lib/features/shared`。
- [x] 5.2 实现零账号儿童角色创建页 `app/lib/features/onboarding/`（预设昵称词块 + 自定义输入、形象挑选、上海小学 1–5 年级选择、领养内容包 `starter_available: true` 伙伴米粒/墨墨/泡泡）及 GoRouter 启动守卫 `app/lib/app_router.dart` 与 `app/lib/app.dart`；编写 `app/test/features/onboarding_flow_test.dart`（含横屏 1024×600 零溢出与按钮 >=56dp 断言）；验证：`cd app && flutter test test/features/onboarding_flow_test.dart`。
- [x] 5.3 实现 60 秒开场与副本分支剧情剧场 `app/lib/features/story_theater/`（驱动 `sty.g1s1.acorn_opening` 与 `sty.g1s1.forest_bridge_pre` 等全部剧情，支持 1–2 年级默认显示 `pinyin_text`、>=56dp 语音朗读重播按钮、伙伴表情联动、>=72dp 2 选 1 大按钮分支与终态绘本解锁弹窗）；编写 `app/test/features/story_theater_widget_test.dart`；验证：`cd app && flutter test test/features/story_theater_widget_test.dart`。
- [x] 5.4 实现秘密树屋初版 `app/lib/features/treehouse/`（自绘温馨树屋舞台、点击 >=72dp 伙伴热区触发弹跳粒子动效与 `pet_interactions.pet_tap` 语音气泡、已收藏 `storybook_page` 绘本画廊与离线重听朗读）；编写 `app/test/features/treehouse_widget_test.dart`；验证：`cd app && flutter test test/features/treehouse_widget_test.dart`。

## 6. 橡果森林岛迷雾地图与魔法修桥轻游戏副本（`[Game UI/UX]`）

- [x] 6.1 实现橡果森林岛 2D 绘本迷雾地图 `app/lib/features/island_map/`（按 `stories.islands` 与 `dungeons[].map_node` 动态绘制 4 个节点坐标/连线/迷雾层/解锁态、顶部角色等级星尘栏、秘密树屋入口，以及对 M2 玩法节点弹出数据驱动伙伴温和语音预告卡片）；编写 `app/test/features/island_map_widget_test.dart`（覆盖 1024×600 与 1280×800 双平板尺寸零溢出）；验证：`cd app && flutter test test/features/island_map_widget_test.dart`。
- [x] 6.2 实现「魔法修桥 (`bridge_builder`)」轻游戏外壳舞台与 4 种 M1 题型交互组件 `app/lib/features/bridge_dungeon/`（自动衔接战前剧情 `sty.g1s1.forest_bridge_pre`、答对铺设发光彩虹木板并播放伙伴跳跃过河动画、答错轻晃并展示 `error_diagnosis.kid_feedback` 温和鼓励且支持重答、完整渲染 `fill_blank_tiles`/`single_choice_visual`/`true_false_visual`/`audio_listen_pick` 大卡片 >=72dp 与小喇叭朗读按钮）；编写 `app/test/features/bridge_dungeon_widget_test.dart`（含 `audio_listen_pick` 互动渲染验证）；验证：`cd app && flutter test test/features/bridge_dungeon_widget_test.dart`。
- [x] 6.3 实现副本通关结算页（星级弹出动画、经验升级进度条、星尘/道具/锻造材料掉落清单、触发 `story_triggers.victory_story_id` 胜利剧情衔接，以及返回地图触发迷雾消散与后继节点刷新）；编写 `app/test/features/settlement_and_victory_story_test.dart`；验证：`cd app && flutter test test/features/settlement_and_victory_story_test.dart`。

## 7. 端到端集成、双端构建与里程碑验收（`[Integration/QA]`）

- [x] 7.1 编写端到端离线持久化集成测试 `app/test/features/m1_e2e_persistence_test.dart`，完整验证「首次创建角色 → 60 秒开场分支剧场并收藏绘本页 → 进入橡果森林岛地图 → 进入森林数字桥战前剧情 → 含 1 次答错温和鼓励与 3 题通关铺桥 → 结算落库 → 销毁并重建容器模拟杀进程重启 → 验证等级/XP/星尘/锻造材料/3 星迷雾消散/后继节点解锁/树屋绘本页全部保留」；验证：`cd app && flutter test test/features/m1_e2e_persistence_test.dart`。
- [x] 7.2 执行完整 M1 验收门禁命令并确认全部退出码 `0`：`node scripts/sync-starter-pack.mjs --check`、`node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter`、`cd app && flutter analyze`、`cd app && flutter test`、`cd app && flutter build apk --debug`、`cd app && flutter build web` 及 `openspec validate --all`。

## Workflow follow-up

- 待 M1 全部任务实施、代码审查与端到端实机/Web 视觉验收完成后，运行 `openspec-archive-change` 将本变更合入 `openspec/specs/` 并同步更新 `docs/ROADMAP.md` 中 M1 里程碑状态。
