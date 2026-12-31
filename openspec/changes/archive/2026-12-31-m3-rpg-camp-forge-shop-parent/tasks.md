# Tasks — M3 (`m3-rpg-camp-forge-shop-parent`)

> 协作指引：按波次与角色标签 `[Domain/Data]`、`[Game UI/UX]`、`[Integration/QA]` 小步实施，每勾选一项前必须先跑通对应真实校验命令。严格遵守内容与引擎分离（不修改 `content/packs/sh-2026-g1s1-starter/` 与 `content-spec/schemas/`）。

## 1. 依赖白名单、Drift v1→v2 迁移与双轨存储基线 `[Domain/Data]`

- [x] 1.1 `[Domain/Data]` 在 `app/pubspec.yaml` 引入纯 Dart 离线依赖 `archive` 与 `crypto`，同步更新 `app/test/security/dependency_and_safety_guard_test.dart` 运行时白名单并验证零网络/商业化依赖；验证命令：`cd app && flutter pub get && flutter test test/security/dependency_and_safety_guard_test.dart`。
- [x] 1.2 `[Domain/Data]` 扩展 `app/lib/domain/models/domain_entities.dart`、`app/lib/domain/repositories/game_repositories.dart` 与 `app/lib/domain/repositories/game_storage_bundle.dart`，新增 `StreakStateRecord`、`ShopWeeklyPurchaseRecord`、`DailyPacingStateRecord` 及喂宠/换装/摆件/铁匠铺/星光商城/任务领奖/打卡/护眼时长原子事务请求类型；验证命令：`cd app && flutter analyze lib/domain`。
- [x] 1.3 `[Domain/Data]` 升级 `AppDatabase` 至 `schemaVersion = 2`（幂等新增 `streak_states`、`shop_weekly_purchases`、`daily_pacing_states` 共 14 张表并运行 `build_runner`），双轨实现 `DriftGameStorageBundle` 与 `WebLocalGameStore` 新仓库及原子事务（含 v1 Web 快照兼容与 M2 QA 优化：无 `id` 晋级/已解决 `mistakeUpdates` 走原地 `updateMistake` 防重置），补充 v1→v2 迁移测试与双轨契约测试；验证命令：`cd app && dart run build_runner build --delete-conflicting-outputs && flutter test test/data/drift_database_test.dart test/data/storage_contract_test.dart`。

## 2. 纯 Dart RPG 养成、铁匠铺、商城、任务护眼与家长备份领域引擎 `[Domain/Data]`

- [x] 2.1 `[Domain/Data]` 实现 `EquipmentBonusCalculator`（5 槽位装备+升星微增+宠物技能汇总，硬上限 `free_l1_hint<=1`、`boss_shield_plus_one<=1`、百分比 `<=0.25`、`combo_sparkle_visual<=3`），接入 `PlaySessionFsm` 与 `BossBattleFsm`，并完成 M2 QA 优化 `MistakeDungeonAssembler.buildAllSubjectStationDungeon` 去启航包专属默认 ID 硬编码；新增 `app/test/domain/equipment_bonus_and_linkage_test.dart` 并回归已有领域单测；验证命令：`cd app && flutter test test/domain/equipment_bonus_and_linkage_test.dart test/domain/play_session_fsm_test.dart test/domain/boss_battle_and_director_test.dart test/domain/srs_and_assembler_test.dart`。
- [x] 2.2 `[Domain/Data]` 实现 `ForgeEngine`（`craft`/`upgrade`/`synthesize` 三模式、`guaranteed_success == true` 硬守卫）与 `StarlightShopEngine`（`anti_monetization_declaration` 与纯 `stardust` 硬守卫、本地 `YYYY-MM-DD` 确定性轮换特惠 `<=50%`、ISO 周限购计数）；新增 `app/test/domain/forge_and_shop_engine_test.dart` 覆盖正常交易、材料/星尘不足、周限购与安全异常拦截；验证命令：`cd app && flutter test test/domain/forge_and_shop_engine_test.dart`。
- [x] 2.3 `[Domain/Data]` 实现 `QuestBoardEngine`（本地日期幂等生成 3–5 项每日任务与 3 项周任务、零错题平滑替换、学习自动推进与防重复领奖）、`StreakEngine`（学习驱动自动签到、月度 2 张休息卡自动缓冲、3/7/14/30 天里程碑）与 `PacingController`（20 分钟护眼休息与每日上限体面收尾纯 Dart 状态机）；新增 `app/test/domain/quests_streak_and_pacing_test.dart`；验证命令：`cd app && flutter test test/domain/quests_streak_and_pacing_test.dart`。
- [x] 2.4 `[Domain/Data]` 实现 `ParentGateService`（`sha256$<salt>$<digest>` 加盐常量时间 PIN 校验与随机两位数乘除法算式兜底）与 `LearningReportAggregator`（多学科 `kp_mastery` 热力聚合、错题统计与高频错因 Top 3、近 7 天每日时长与正确率）；新增 `app/test/domain/parent_gate_and_report_test.dart`；验证命令：`cd app && flutter test test/domain/parent_gate_and_report_test.dart`。
- [x] 2.5 `[Domain/Data]` 实现 `BackupArchiveCodec`（ZIP 封装/解包、`backup_manifest.json`、SHA-256 验真、Zip-Slip 路径穿越防护）及双端 `BackupService`（IO 端 SQLite `VACUUM INTO` + 6 步 `.rollback` 原子替换回滚，Web 端规范 JSON 快照原子切换，均暴露可注入字节/临时路径接口）；新增 `app/test/data/backup_restore_test.dart` 验证导出→清库→恢复 100% 一致、v1 旧库升级恢复、篡改/Zip-Slip/未来版本拦截与替换失败零损坏回滚；验证命令：`cd app && flutter test test/data/backup_restore_test.dart`。

## 3. 全局状态编排、绘本分层美术与秘密树屋深度养成 `[Game UI/UX]`

- [x] 3.1 `[Game UI/UX]` 扩展 `service_providers.dart`、`game_state_providers.dart`（`AppGameState` 与 `GameSessionController` 接入装备增益、喂宠进化、伙伴领养切换、5 槽位换装、树屋摆件、铁匠铺、星光商城、任务打卡自动联动、护眼时长、家长配置与 `.sbk` 备份重载，异步提交统一 `try/catch/finally` 保护）及 `app_router.dart`（注册 `/forge`、`/shop`、`/quests` 及带 Parent Gate 一次性令牌守卫的 `/parent`）；验证命令：`cd app && flutter analyze lib/features/providers lib/app_router.dart`。
- [x] 3.2 `[Game UI/UX]` 升级自绘儿童绘本美术组件：扩展 `TreehouseBackdropPainter` 按 `treehouse_slot`（`wall_lantern`/`desk_prop`/`window_view`/`floor_rug`）动态绘制摆件；扩展 `ExplorerAvatarIllustration` 与 `CompanionIllustration` 实时叠加 5 槽位穿戴装备；新增叮当熊铁匠与松鼠阿栗掌柜自绘立绘；落实 M2 QA 优化使 `BossBeamBattleStageCanvas` 动态渲染 `bossConfig.bossVisual`；补充对应 Widget 测试；验证命令：`cd app && flutter test test/features/boss_and_hint_ladder_widget_test.dart test/features/game_mode_stages_widget_test.dart`。
- [x] 3.3 `[Game UI/UX]` 深度升级 `TreehouseScreen`（`/treehouse`）：新增大标签页支持「伙伴喂养与 3 阶段进化」（喂食动效/语音、进化欢庆弹窗、免费领养切换伙伴、亲密度达标入口触发 `sty.g1s1.mili_bond_story`）、「5 槽位装备与换装」（角色 4 槽位+装扮+宠物装备+增益总览）、「树屋装扮」（4 摆件槽位即时预览）、「绘本与徽章墙」（收藏绘本朗读+全徽章状态+成长时间轴）；更新并扩充 `app/test/features/treehouse_widget_test.dart`；验证命令：`cd app && flutter test test/features/treehouse_widget_test.dart`。

## 4. 叮当熊铁匠铺、松鼠阿栗星光商城、任务板与主岛导航升级 `[Game UI/UX]`

- [x] 4.1 `[Game UI/UX]` 实现 `StarlightForgeScreen`（`/forge`）：叮当熊立绘与语音问候、锻造材料背包条、`craft`/`upgrade`/`synthesize` 三模式配方卡、按 `hammer_taps` 拍数敲锤星光互动弹窗与 100% 成功欢庆快捷穿戴；新增 `app/test/features/forge_screen_widget_test.dart`；验证命令：`cd app && flutter test test/features/forge_screen_widget_test.dart`。
- [x] 4.2 `[Game UI/UX]` 实现 `StarlightShopScreen`（`/shop`）：松鼠阿栗立绘与纯星尘无盲盒声明、今日确定性离线特惠区、4 大货架分区（`pet_supplies`/`equipment_cosmetics`/`forge_blueprints`/`treehouse_decor`）、每周限购余量显示与原子购买确认；新增 `app/test/features/shop_screen_widget_test.dart`；验证命令：`cd app && flutter test test/features/shop_screen_widget_test.dart`。
- [x] 4.3 `[Game UI/UX]` 实现 `QuestBoardScreen`（`/quests`：3–5 项每日任务与 3 项周任务进度/领奖、温和打卡进度条、月度 2 张休息卡余量与 3/7/14/30 天里程碑）并升级 `IslandMapScreen` 接入 `/forge`、`/shop`、`/quests`（含可领奖角标）及角落长按 2 秒触发的家长门禁按钮；新增 `app/test/features/quests_and_island_hud_widget_test.dart` 并回归 `island_map_widget_test.dart` 验证 `1024×600` 与 `1280×800` 横屏零溢出；验证命令：`cd app && flutter test test/features/quests_and_island_hud_widget_test.dart test/features/island_map_widget_test.dart`。

## 5. 全局护眼时长守卫与家长端（门禁/配置/学情报告/`.sbk` 备份）`[Game UI/UX]`

- [x] 5.1 `[Game UI/UX]` 实现全局 `PacingGuardOverlay` 与 `DailyCompletedScreen` 并挂载于 `StudyBuddyApp` 顶层，联动 `PlaySessionScreen`/`PreviewGuideScreen` 活跃关卡态与前后台生命周期持久化：20 分钟触发柔和伙伴护眼远眺弹层（支持家长门禁跳过），每日上限到点时关卡中允许体面打完领奖，退出后平滑进入「今日冒险圆满结束」页（支持家长门禁延长 `+15` 分钟）；新增 `app/test/features/pacing_overlay_widget_test.dart`；验证命令：`cd app && flutter test test/features/pacing_overlay_widget_test.dart`。
- [x] 5.2 `[Game UI/UX]` 实现 `ParentGateDialog`（2 秒长按唤起、4 位 PIN 键盘 + 忘记 PIN 算式验证兜底）与 `ParentHubScreen`（`/parent` 3 标签页：配置中心、纯自绘离线学情报告含掌握度热力条/错因 Top 3/近 7 天图表/打卡统计、`.sbk` 离线一键导出与列表/路径原子恢复）；新增 `app/test/features/parent_hub_widget_test.dart`；验证命令：`cd app && flutter test test/features/parent_hub_widget_test.dart`。

## 6. 30 天多画像跑测机器人、M3 端到端闭环与全量构建验收 `[Integration/QA]`

- [x] 6.1 `[Integration/QA]` 扩充 `app/test/domain/simulation_30day_test.dart` 跑通全部 3 种 30 天确定性虚拟玩家画像（画像 A 一年级慢热生含任务/喂宠进化/锻造/商城、画像 B 三年级学霸含递减 XP/增益硬上限/周限购、画像 C 断签触发月度 2 张休息卡 + 每日时长体面收尾 + `.sbk` 导出清库恢复一致及损坏包零损坏验证）；验证命令：`cd app && flutter test test/domain/simulation_30day_test.dart`。
- [x] 6.2 `[Integration/QA]` 新增 `app/test/features/m3_e2e_rpg_parent_backup_test.dart` 端到端验收测试，串联闯关掉落 → 铁匠铺敲 3 锤锻造魔杖 → 星光商城换购零食与地球仪 → 树屋喂宠进化与 `sty.g1s1.mili_bond_story` 收藏第 3 页绘本、5 槽位穿戴与树屋装扮 → 任务自动签到领奖 → 护眼与每日时长体面收尾 → 家长门禁查看学情报告并导出 `.sbk` 清库恢复后重启一致；验证命令：`cd app && flutter test test/features/m3_e2e_rpg_parent_backup_test.dart`。
- [x] 6.3 `[Integration/QA]` 执行 M3 全量质量门禁与双端构建验收：校验启航内容包、静态分析、全套自动化测试、Android Debug APK 与 Web 预览构建，并核验合并后 Android 清单零活跃网络权限；验证命令：`node scripts/sync-starter-pack.mjs --check && node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter && cd app && flutter analyze && flutter test && flutter build apk --debug && flutter build web`。

## Workflow follow-up

- M3 全部任务实现并通过独立 QA 裁决 `SHIP` 后，使用 `openspec-archive-change` 将本变更 4 项新规格与 3 项增量规格合入 `openspec/specs/` 并归档至 `openspec/changes/archive/`。
- 归档完成后同步更新 `docs/ROADMAP.md` 中 M3 状态为「已完成（已归档）」，并在 `docs/ARCHITECTURE.md` 同步已落地的 `archive`/`crypto` 离线依赖与 14 表 SQLite 架构基线。
