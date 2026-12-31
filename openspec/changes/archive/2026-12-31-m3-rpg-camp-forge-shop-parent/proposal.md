# Proposal

## Why

M1 与 M2 已打通「开场剧情 → 橡果森林岛地图 → 预习导学 → 11 种互动题型与 5 大轻游戏外壳 → 错题 5 阶 SRS 自动清雾」核心学习闭环，但孩子每天持续打开 App 的长期动力引擎与家庭安心护航系统尚未落地：树屋暂仅支持摸头与绘本浏览，尚不能喂宠进化、穿戴 5 槽位装备与装饰房间；启航内容包中已就绪的「叮当熊铁匠铺」与「松鼠阿栗星光商城」尚未可玩；日常/周任务、温和打卡、20 分钟护眼休息、每日时长上限、家长门禁与本地学情报告/备份恢复也待实现。在 **M3** 里程碑中，我们将完整落地离线 RPG 养成经济循环与家长守护体系，形成真正可长期自主游玩的完整闭环。

## What Changes

- **对应里程碑**：`M3`（树屋宠物进化 + 装备铁匠铺 + 星光商城 + 任务护眼 + 家长备份，见 `docs/ROADMAP.md`）。
- **秘密树屋深度养成（宠物 3 阶段进化、5 槽位装备、树屋装扮与伙伴小剧场）**：
  - 升级 `/treehouse`：支持消耗背包 `pet_snack` 喂食伙伴（播放 `pet_interactions.feed_snack` 语音与爱心粒子）、按 `evolution_stages[].min_bond_points`（`0 / 100 / 300`）自然正向 3 阶段进化并触发欢庆弹窗（绝不降级）、切换与免费领养包内初始伙伴，以及亲密度达标后触发伙伴专属小剧场（如 `sty.g1s1.mili_bond_story`，完成后收藏第 3 页绘本 `pg.g1s1.mili_treehouse_tea`）。
  - 实现角色 4 槽位装备（`head`/`cloak`/`weapon_tool`/`backpack`）、装扮（`outfit`）与宠物专属槽位（`pet_gear`）穿戴换装，自绘角色与伙伴立绘实时呈现穿戴效果；新增纯 Dart `EquipmentBonusCalculator` 汇总增益并严格执行全局上限（`free_l1_hint <= 1`、`boss_shield_plus_one <= 1`、`mistake_xp_boost <= 0.25`、`stardust_bonus <= 0.25`、`companion_bond_boost <= 0.25`、`combo_sparkle_visual <= 3`），真实联动至副本结算、提示梯与 Boss 战。
  - 支持按 `treehouse_slot`（`wall_lantern`/`desk_prop`/`window_view`/`floor_rug`）摆放 `room_decor` 摆件并在自绘树屋画布直观呈现；补充徽章墙与成长时间轴画册。
- **叮当熊 100% 成功星光铁匠铺（`/forge`）**：
  - 新增纯 Dart `ForgeEngine` 与绘本工坊 UI，100% 数据驱动读取 `pack.forge`：支持 `craft`（锻造新装备/宠物装备/树屋摆件）、`upgrade`（装备 Lv.1→Lv.5 升星）与 `synthesize`（基础材料合成高阶材料）。
  - 运行时强制校验 `guaranteed_success == true`（零失败、零爆装）；提供按 `hammer_taps` 拍数敲锤星光互动仪式，单事务原子扣除原料与星尘并发货落库。
- **松鼠阿栗纯星尘星光冒险商城（`/shop`）**：
  - 新增纯 Dart `StarlightShopEngine` 与 4 大货架 UI（`pet_supplies`/`equipment_cosmetics`/`forge_blueprints`/`treehouse_decor`），运行时强制校验 `anti_monetization_declaration` 全真与 `currency == "stardust"`（零真钱、零盲盒、零广告）。
  - 实现纯离线本地日期确定性轮换特惠池（`daily_rotation_pool`，折扣 `<= 50%`，零联网、零倒计时逼单）、每周限购计数持久化校验与单事务原子扣币发货。
- **日常/周任务、温和打卡（月度 2 张休息卡）、20 分钟护眼与每日时长上限（`/quests` + 全局 Pacing）**：
  - 新增纯 Dart `QuestBoardEngine` 与 `StreakEngine`：按本地日期幂等生成 3–5 项每日任务与 3 项周任务，学习完成自动更新进度并触发自动签到，支持领取任务奖励；实现 `3/7/14/30` 天连续打卡里程碑与每月 2 张「温和休息卡」自动缓冲保护断签不清零。
  - 新增纯 Dart `PacingController` 与全局护眼/时长守卫：追踪连续使用时长（默认 20 分钟触发柔和伙伴远眺/伸展护眼休息弹层，可经家长门禁跳过）与今日累计时长上限（默认 40 分钟，可调 15–90 分钟；到点允许孩子**体面完成当前正在进行的关卡并领取全部奖励**，随后平滑切入「今日冒险圆满结束」画面，仅可经家长门禁延长）。
  - 升级橡果森林岛 HUD 与导航，支持便捷直达树屋、铁匠铺、星光商城、日常任务板（含可领奖角标）及角落低调长按 2 秒触发的家长门禁入口，保持平板横屏零溢出。
- **家长门禁、家长配置中心、离线学情报告与 `.sbk` 原子备份恢复（`/parent`）**：
  - 实现 **Parent Gate**：角落图标长按 2 秒触发；支持 4 位本地 PIN（加盐 SHA-256 哈希，不存明文）及未设/忘 PIN 时的随机两位数乘除法算式校验（如 `14 × 7 = ?`）。
  - 实现家长配置中心（年级/学期、启用学科、每日时长上限、护眼间隔、每日任务数、BGM/SFX/自动朗读开关、4 位 PIN 设置与修改）及本地可视化学情报告（学科 `kp_mastery` 热力条、错题统计与高频错因 Top 3、近 7 天学习时长/正确率自绘图表与打卡概览）。
  - 引入纯 Dart 离线包 `archive` 与 `crypto`（零网络权限、零原生平台依赖，同步为 M4 `.sbp` 离线包解压复用），实现 `.sbk` ZIP + SHA-256 备份导出（Android/VM 用 SQLite `VACUUM INTO` 快照，Web 用规范 JSON 快照）及 6 步原子恢复流程（防 Zip-Slip → 校验清单与 SHA-256 → 校验版本兼容 → 临时演练验可读 → 当前库落回滚点原子替换 → 失败无损回滚零损坏）。
- **数据库平滑升级（`schemaVersion 1 → 2`）、30 天多画像跑测机器人与 M2 QA 3 项小优化**：
  - Drift SQLite 执行干净的增量幂等迁移 `schemaVersion 1 → 2`，新增 `streak_states`、`shop_weekly_purchases`、`daily_pacing_states` 3 张表（共 14 张表）并配套迁移与回滚测试；`WebLocalGameStore` 同步双轨演进并向后兼容 v1 快照。
  - 扩充 `app/test/domain/simulation_30day_test.dart` 完整跑通慢热生、学霸、断签休息卡+时长锁+`.sbk` 备份恢复 3 种画像 30 天确定性模拟。
  - 顺手落地 M2 QA 3 项非阻塞优化：`MistakeDungeonAssembler.buildAllSubjectStationDungeon` 去包级默认 ID 硬编码、`BossBeamBattleStageCanvas` 支持动态 `bossConfig.bossVisual` 渲染、双轨存储 `mistakeUpdates` 加固无 `id` 晋级记录原地更新防御。

### Scope 边界

- **In Scope**：
  - 互动树屋完整养成（喂宠、3 阶段进化欢庆、伙伴切换/领养、亲密度剧情、5 槽位装备与换装、`EquipmentBonusCalculator` 全局上限及副本/Boss 真实联动、4 槽位树屋摆件、徽章墙与成长画册）。
  - 叮当熊 100% 成功星光铁匠铺（`/forge`）与松鼠阿栗纯星尘星光冒险商城（`/shop`）。
  - 日/周任务板（`/quests`）、温和连续打卡与月度 2 张休息卡、全局 20 分钟护眼休息与每日时长体面收尾守卫、主岛导航与角落 2 秒长按家长入口。
  - 家长门禁（PIN 哈希 + 随机两位数乘除法）、家长配置中心、本地可视化学情报告、`.sbk` 导出与原子恢复（含可注入字节/临时路径服务接口）。
  - `archive` + `crypto` 纯 Dart 白名单引入、Drift `schemaVersion 1 → 2` 幂等迁移、`WebLocalGameStore` 双轨同步、30 天 3 画像跑测机器人与 M2 QA 3 项小优化。
- **Out of Scope（留给 M4 / M5）**：
  - 离线 MP4 微课视频播放器（含分镜图文+语音降级播放与中段暂停互动题）与家长端外部 `.sbp` 离线内容包导入/升级/卸载管理 → **M4**。
  - 1–5 年级全学科内容包批量生产与发布签名打包 → **M5**。

### 儿童安全与离线可用性检查

- **100% 本地离线与零网络权限**：仅新增纯 Dart 离线包 `archive` 与 `crypto`（零网络请求、零原生权限声明）；`AndroidManifest.xml` 继续保持零 `INTERNET`、零 `RECORD_AUDIO` 并用 `tools:node="remove"` 剥离传递依赖 `ACCESS_NETWORK_STATE`。
- **零账号、零社交、零广告、零内购、零外链**：无账号登录、无社交排行榜、无广告与真钱支付；铁匠铺强制 `guaranteed_success == true`，星光商城强制 `currency == "stardust"` 与 `anti_monetization_declaration` 全真，零盲盒、零逼单倒计时。
- **儿童心理与隐私安全**：宠物亲密度只增不减、绝不饿死或掉级；零装备永远可 3 星通关全部关卡；断签不扣已有进度且有每月 2 张休息卡缓冲；每日时长到点允许体面打完当前关并领奖；家长 PIN 以加盐 SHA-256 哈希仅存本地；所有儿童交互热区 `>= 56dp`。

### 可运行验收标准

1. `node scripts/sync-starter-pack.mjs --check` 与 `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 退出码均为 `0`。
2. `cd app && flutter analyze` 0 error / 0 warning；安全守卫测试确认白名单仅含受审纯离线依赖（含 `archive`/`crypto`）、零外链、`domain/` 零 UI/IO/Drift 导入且 Android 清单零活跃网络权限。
3. `cd app && flutter test` 全部通过，覆盖：
   - 宠物喂食进化、`EquipmentBonusCalculator` 全局上限与副本/Boss 联动、`ForgeEngine`、`StarlightShopEngine`、`QuestBoardEngine`、`StreakEngine`（含 2 张休息卡）、`PacingController`、`ParentGateService`、`LearningReportAggregator` 单元测试；
   - Drift SQLite `schemaVersion 1 → 2` 迁移测试、双轨存储契约测试（含无 `id` 错题晋级防御）、`.sbk` 备份导出 → 清库 → 原子恢复一致及损坏包/Zip-Slip 拦截零损坏回滚测试；
   - 树屋/铁匠铺/商城/任务板/护眼时长弹层/家长端 Widget 测试与 30 天 3 画像跑测机器人测试。
4. `cd app && flutter build apk --debug` 与 `cd app && flutter build web` 均构建成功。
5. 端到端离线可验收链路：闯关掉落材料与星尘 → 铁匠铺敲 3 锤 100% 锻造「星光计算魔杖」并升星 → 商城按日特惠换购零食与树屋地球仪 → 树屋喂宠触发 Stage 2 进化与 `sty.g1s1.mili_bond_story` 收藏第 3 页绘本、穿戴 5 槽位装备并摆放地球仪 → 任务板自动完成签到领奖 → 触发 20 分钟护眼与每日上限体面收尾 → 长按 2 秒经家长门禁查看学情报告、导出 `.sbk`、清库并原子恢复全部进度。

## Capabilities

### New Capabilities
- `treehouse-pets-equipment`: 互动秘密树屋深度养成（宠物喂食与 3 阶段进化、伙伴切换与领养、亲密度触发伙伴小剧场、5 槽位装备与换装、全局上限增益计算器及副本联动、树屋 4 槽位摆件装饰、徽章墙与成长画册）。
- `starlight-forge-and-shop`: 叮当熊 100% 成功星光铁匠铺（`/forge`，锻造/升星/合成与敲锤星光互动）与松鼠阿栗纯星尘星光冒险商城（`/shop`，4 大货架、零氪金零盲盒校验、纯离线每日确定性轮换特惠与每周限购原子购入）。
- `quests-streak-and-pacing`: 日常与周任务板（`/quests`，本地日期幂等生成、自动推进与自动签到）、温和连续打卡（月度 2 张休息卡与 3/7/14/30 天里程碑），以及全局 20 分钟护眼休息提醒与每日时长上限体面收尾状态机。
- `parent-gate-report-backup`: 家长门禁（角落 2 秒长按 + 加盐 SHA-256 4 位 PIN / 随机两位数乘除法算式）、家长配置中心、离线可视化学情报告，以及 `.sbk` ZIP + SHA-256 备份导出与 6 步防 Zip-Slip 原子恢复回滚机制。

### Modified Capabilities
- `app-foundation-persistence`: 扩展纯 Dart 离线依赖白名单（新增 `archive` 与 `crypto`）、执行 Drift SQLite `schemaVersion 1 → 2` 增量幂等迁移（新增 `streak_states`、`shop_weekly_purchases`、`daily_pacing_states` 共 14 张表）及 `WebLocalGameStore` 双轨演进，并加固双轨错题晋级无 `id` 场景防御。
- `island-map-and-bridge-dungeon`: 升级橡果森林岛 HUD 与导航接入铁匠铺/星光商城/任务板及角落 2 秒长按家长入口；在 `PlaySessionFsm` 与结算流程接入装备/宠物增益和每日时长体面收尾钩子；去除 `buildAllSubjectStationDungeon` 包级默认 ID 硬编码。
- `five-game-mode-shells`: 升级 `BossBeamBattleStageCanvas` 支持动态 `bossConfig.bossVisual` 渲染（去硬编码 Boss 角色 ID），并接入 5 槽位穿戴装备 `boss_shield_plus_one` 增益联动 `BossBattleFsm`。

## Impact

- **依赖与安全边界（`app/pubspec.yaml`、`app/test/security/`）**：
  - 引入纯 Dart 离线依赖 `archive` 与 `crypto`，同步更新 `dependency_and_safety_guard_test.dart` 白名单（继续严禁任何网络/广告/内购/WebView 包）。
- **纯 Dart 领域层（`app/lib/domain/`）**：
  - 新增 `domain/equipment/equipment_bonus_calculator.dart`、`domain/forge/forge_engine.dart`、`domain/shop/starlight_shop_engine.dart`、`domain/quest/quest_board_engine.dart`、`domain/quest/streak_engine.dart`、`domain/pacing/pacing_controller.dart`、`domain/parent/parent_gate_service.dart`、`domain/parent/learning_report_aggregator.dart`、`domain/backup/backup_models.dart`、`domain/backup/backup_archive_codec.dart`。
  - 扩展 `domain_entities.dart`、`game_repositories.dart`、`game_storage_bundle.dart`、`play_session_fsm.dart`、`mistake_dungeon_assembler.dart`、`avatar_growth_calculator.dart`。
- **数据与备份层（`app/lib/data/`）**：
  - 升级 `app_database.dart`（`schemaVersion = 2` 新增 3 表并重新生成 `app_database.g.dart`）、扩展 `drift_repositories.dart` 与 `web_local_game_store.dart`，新增 `data/backup/backup_service.dart`（含 SQLite `VACUUM INTO` / Web JSON 快照及 6 步原子恢复回滚）。
- **特性 UI 与路由层（`app/lib/features/`、`app/lib/app_router.dart`、`app/lib/app.dart`）**：
  - 深度升级 `features/treehouse/`、`features/island_map/`、`features/play_session/stages/boss_beam_battle_stage_canvas.dart`、`features/shared/art/`（树屋摆件、装备分层、叮当熊与松鼠阿栗自绘立绘）；
  - 新增 `features/forge/`（`/forge`）、`features/shop/`（`/shop`）、`features/quests/`（`/quests`）、`features/pacing/`（全局护眼弹层与今日圆满结束画布）、`features/parent/`（Parent Gate 弹窗与 `/parent` 配置/报告/备份中心）。
- **只读边界**：不修改 `content-spec/schemas/`、`tools/content-kit/` 与 `content/packs/sh-2026-g1s1-starter/`，保持 100% 内容与引擎分离。
