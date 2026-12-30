# Tasks — M2 六大场景、11 种题型、5 大游戏外壳与错题 SRS 引擎

> 角色分工标识：`[Domain/Data]`（纯 Dart 领域、SRS、双轨存储与音频状态机）、`[Game UI/UX]`（11 题型渲染器、5 大舞台与六大场景 UI）、`[Integration/QA]`（权限与异常加固、端到端集成测试与双端构建验收）。

## 1. 纯 Dart 领域引擎：11 题型、兼容矩阵、Boss 状态机与自适应导演

- [x] 1.1 `[Domain/Data]` 新增 `app/lib/domain/dungeon/game_mode_compat.dart`（与 `tools/content-kit/src/game-mode-compat.mjs` 兼容矩阵 100% 对齐）并升级 `dungeon_capability_checker.dart` 支持全部 5 大 `game_mode`、v1.0 无 `game_mode` 标准兜底、全 11 题型与 `dynamic_mistakes` 动态源（仅对未知未来模式返回预告）；编写 `app/test/domain/game_mode_compat_and_capability_test.dart`，运行 `cd app && flutter test test/domain/game_mode_compat_and_capability_test.dart` 全部通过。
- [x] 1.2 `[Domain/Data]` 扩展 `app/lib/domain/dungeon/question_evaluator.dart` 完整支持全部 11 种 `gameplay_type` 判题（多选无序集合、连线/分类键值映射、排序/填空/分步有序数组、热点集合、`speak_repeat` 离线自评确认、`evaluateGuidedStep` 单步判题及 `error_diagnosis` 匹配）；编写 `app/test/domain/question_evaluator_11_types_test.dart`，运行 `cd app && flutter test test/domain/question_evaluator_11_types_test.dart` 全部通过。
- [x] 1.3 `[Domain/Data]` 新增 `app/lib/domain/dungeon/boss_battle_fsm.dart`（`shield_points` 破盾、星光射线计数、`leaf_shield` 护盾叶子吸收首次答错、最低保留 1 颗心心永不踢出与搞笑表情状态）及 `app/lib/domain/dungeon/adaptive_director.dart`（同题连错 2 次触发免费 L1 启发邀请气泡与可选导学卡建议）；编写 `app/test/domain/boss_battle_and_director_test.dart`，运行 `cd app && flutter test test/domain/boss_battle_and_director_test.dart` 全部通过。

## 2. 错题 SRS 5 阶调度、动态组装器、双轨存储扩展与音频闪避

- [x] 2.1 `[Domain/Data]` 新增 `app/lib/domain/srs/srs_scheduler.dart`（首次答错入库 `stage = 0` `+1` 天，复习首答正确依次晋级 `+1 → +3 → +7 → +14 → +30` 天、满 5 阶写 `resolved_at`，复习再错回退 `stage = 0` 并去重合并 `error_tags`）与 `app/lib/domain/srs/mistake_dungeon_assembler.dart`（按 `GameModeCompat`、到期优先 + 未解决补位、题型穿插组装 5–8 题与零错题热身回退）；编写 `app/test/domain/srs_and_assembler_test.dart`，运行 `cd app && flutter test test/domain/srs_and_assembler_test.dart` 全部通过。
- [x] 2.2 `[Domain/Data]` 扩展 `app/lib/domain/dungeon/play_session_fsm.dart` 集成全 11 题型、`BossBattleFsm`、`AdaptiveDirector`、提示梯掌握度系数（L1 免费不扣满星）与错题副本首答清雾显著掌握度提升及 `mistakeSrsUpdates` 结算输出；扩充 `app/test/domain/play_session_fsm_test.dart` 并运行 `cd app && flutter test test/domain/play_session_fsm_test.dart` 验证全绿。
- [x] 2.3 `[Domain/Data]` 扩展 `MistakeRecord`、`DungeonProgressRepository` 与 `GameStorageBundle`（新增 `listActiveMistakes`/`listDueMistakes`/`upsertMistakeOnWrong`/`updateMistake`、`DungeonSettlementWriteRequest.mistakeUpdates` 与 `completePreviewTransaction`），在 `DriftGameStorageBundle` 与 `WebLocalGameStore` 双轨对等实现（保持 `schemaVersion = 1`），并同步更新 `GameSessionController`；扩充 `app/test/data/storage_contract_test.dart` 与 `app/test/data/drift_database_test.dart`，运行 `cd app && flutter test test/data/storage_contract_test.dart test/data/drift_database_test.dart` 验证双端一致与回滚安全。
- [x] 2.4 `[Domain/Data]` 新增纯 Dart 可单测的 `app/lib/data/audio/audio_ducking_controller.dart`（朗读时 BGM 闪避至 `0.25`、结束后平滑恢复 `1.0`、遵守静音开关），并扩展 `AudioVoiceService`、`AudioVoiceImpl`、`RecordingAudioVoiceService` 支持 `SfxCue` 温和音效钩子与 `speak()` `try/finally` 自动恢复；更新 `app/test/data/audio_voice_service_test.dart`，运行 `cd app && flutter test test/data/audio_voice_service_test.dart` 验证通过。

## 3. 全 11 种互动题型儿童平板渲染器与防溢出布局

- [x] 3.1 `[Game UI/UX]` 拆分模块化题型渲染目录 `app/lib/features/play_session/question_renderers/`，将既有 4 题型（含 5+ 词块 `fill_blank_tiles`）升级为响应式 `Wrap`/自适应分栏防溢出布局，并新增 `multi_choice_visual`（多选确认）与 `ordering_sequence`（排序接龙与移位调整）；编写 `app/test/features/question_renderers_part1_test.dart` 覆盖 `1024×600` 零溢出与 `>= 72dp` 热区，运行 `cd app && flutter test test/features/question_renderers_part1_test.dart` 通过。
- [x] 3.2 `[Game UI/UX]` 实现 `matching_pairs_renderer.dart`（彩色贝塞尔弧线点击连线与撤销）与 `sorting_buckets_renderer.dart`（点选分配 + `Draggable`/`DragTarget` `+16dp` 磁吸双模式与桶内撤回）；使用启航包 `q.g1s1.chinese.u01_kp01_001` 与 `q.g1s1.literacy.u01_kp01_001` 编写 `app/test/features/question_renderers_part2_test.dart`，运行 `cd app && flutter test test/features/question_renderers_part2_test.dart` 通过。
- [x] 3.3 `[Game UI/UX]` 实现 `step_by_step_renderer.dart`（分步引导解构与单步 `step_hint`）、`spot_and_tap_renderer.dart`（绘本画布百分比热点坐标命中）与 100% 离线 `speak_repeat_renderer.dart`（慢速示范语音 + `>= 72dp` 大麦克风柔和声波动画 +「再听示范」「我读好啦」自评确认）；使用 `q.g1s1.math.u01_kp02_002`、`q.g1s1.english.u01_kp01_002` 与热点夹具编写 `app/test/features/question_renderers_part3_test.dart`，运行 `cd app && flutter test test/features/question_renderers_part3_test.dart` 通过。

## 4. 统一 `play_session` 引擎、5 大轻游戏外壳舞台与 3 级渐进提示梯

- [x] 4.1 `[Game UI/UX]` 在 `app/lib/features/play_session/stages/` 实现 `GameModeStageFactory` 与 5 套新舞台：`MagicKitchenStageCanvas`、`BubbleSortingStageCanvas`、`BossBeamBattleStageCanvas`（松果大王 3 层护盾 + 星光射线 + 护盾叶子与心心）、`TreasureHuntStageCanvas`（星空脚印 + 开箱动画）及 v1.0 兜底 `StandardAdventureStageCanvas`；编写 `app/test/features/game_mode_stages_widget_test.dart` 验证全部 6 种舞台分发与零溢出，运行 `cd app && flutter test test/features/game_mode_stages_widget_test.dart` 通过。
- [x] 4.2 `[Game UI/UX]` 构建统一 `PlaySessionScreen`（保持 `BridgeDungeonScreen` 与 `/dungeon/:dungeonId` 兼容，并支持 `/mistake-session`），实现右下角固定 `>= 56dp`「伙伴提示」`HintLadderPanel`（严格 L1 免费不扣满星 → L2 → L3 逐级解锁）、`AdaptiveDirector` 连错 2 次 L1 温和邀请气泡、零错题「迷雾已清空」祝贺页、SFX 触发及结算 `try/catch/finally` 异常防护；运行 `cd app && flutter test test/features/bridge_dungeon_widget_test.dart test/features/boss_and_hint_ladder_widget_test.dart` 全部通过。

## 5. 预习侦察、学伴实验室、错题清雾站、素养探索与全可玩地图

- [x] 5.1 `[Game UI/UX]` 实现 `app/lib/features/preview_guide/`（`/preview` 与 `/preview/:materialId`），加载 `mat.g1s1.math.u01_add10_preview` 与 `mat.g1s1.literacy.u01_sorting_story`，完整支持分页图文导学卡、1–2 年级拼音、语音朗读、4 类 `interactive_action`、内嵌 `quick_check_question_ids` 微自测、轻量探索奖励落库及一键跳转对应副本；编写 `app/test/features/preview_guide_widget_test.dart` 并运行 `cd app && flutter test test/features/preview_guide_widget_test.dart` 通过。
- [x] 5.2 `[Game UI/UX]` 实现「学伴实验室」`app/lib/features/homework_lab/`（`/homework`：学科/KP 筛选、包内全部 8 题可练、3 级提示梯与完整 `error_diagnosis`/`remediation_tip`/推荐导学卡跳转且错题入库）、「错题清雾站」`app/lib/features/mistake_station/`（`/mistakes`：待清雾/已掌握统计、高频错因展示与全题型一键清雾）及「素养探索」入口（`/literacy`）；编写 `app/test/features/homework_and_mistake_station_test.dart` 并运行 `cd app && flutter test test/features/homework_and_mistake_station_test.dart` 通过。
- [x] 5.3 `[Game UI/UX]` 升级 `IslandMapScreen` 与 `app_router.dart`：启航包全部 4 个地图节点 100% 可玩，底部新增 `>= 56dp` 探索坞（预习侦察 / 学伴实验室 / 错题清雾站含待清雾角标 / 素养探索）；更新 `app/test/features/island_map_widget_test.dart` 验证 4 节点可玩、未知扩展模式温和预告与 `1024×600`/`1280×800` 零溢出，运行 `cd app && flutter test test/features/island_map_widget_test.dart` 通过。

## 6. M1 QA 安全与异常加固、全链路端到端验证与双端构建

- [x] 6.1 `[Integration/QA]` 在 `app/android/app/src/main/AndroidManifest.xml` 添加 `xmlns:tools` 与 `<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" tools:node="remove" />`，同步更新 `app/test/security/dependency_and_safety_guard_test.dart` 校验零活跃网络权限；审查并为 `OnboardingScreen`、`StoryTheaterScreen`、`PlaySessionScreen`、`PreviewGuideScreen` 全部异步提交补齐 `try/catch/finally` 复位与异常提示，编写 `app/test/features/async_submit_resilience_test.dart` 并运行 `cd app && flutter test test/security/dependency_and_safety_guard_test.dart test/features/async_submit_resilience_test.dart` 通过。
- [x] 6.2 `[Integration/QA]` 编写 M2 端到端持久化闭环测试 `app/test/features/m2_e2e_scenarios_mistakes_test.dart`（预习侦察卡 → 森林数字桥故意答错触发连错 2 次导演邀请并通关 → 顽皮松果大王 Boss 战破盾 + 胜利剧情收藏第 2 页绘本 → 错题迷雾山谷自动组装清雾推进 SRS 与掌握度 → 绿色家园泡泡分拣通关 → 重建容器模拟重启验证全部状态一致）；运行 `cd app && flutter test test/features/m2_e2e_scenarios_mistakes_test.dart` 全绿通过。
- [x] 6.3 `[Integration/QA]` 运行完整里程碑验收门禁：`node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter`、`node scripts/sync-starter-pack.mjs --check`、`cd app && flutter analyze`、`cd app && flutter test`、`cd app && flutter build apk --debug` 与 `cd app && flutter build web`，并核查合并后的 Android 清单不含活跃 `INTERNET`/`ACCESS_NETWORK_STATE` 权限，确认全部退出码为 `0` 且零错误零告警。

## Workflow follow-up

- 待全部任务验收通过后，执行 `openspec-archive-change` 将本次变更规格合入 `openspec/specs/` 并归档至 `openspec/changes/archive/`。
- 归档后同步更新 `docs/ROADMAP.md` 中 M2 里程碑状态为「已完成（已归档）」。
