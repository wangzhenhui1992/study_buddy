# Design — M3 树屋养成、星光铁匠铺与商城、任务护眼及家长端备份

## Context

动机与范围见 `proposal.md`。截至 M2 归档，应用已具备稳固的 4 层单体离线基线（`domain/`、`content_engine/`、`data/`、`features/`）：
- `LoadedContentPack` 已完整解析并索引启航包全部 9 份 JSON（含 `starter-catalog.json` 中的 3 阶段进化宠物/5 槽位装备/树屋摆件/任务模板，`g1s1-starter-shop-forge.json` 中的叮当熊铁匠铺 5 条配方与松鼠阿栗商城 9 件商品/4 项每日轮换特惠，`g1s1-starter-stories.json` 中的 `sty.g1s1.mili_bond_story` 伙伴小剧场）。
- 本地持久化采用 `GameStorageBundle` 双轨契约：Android/VM 使用 Drift SQLite（`schemaVersion = 1`，11 张表），Web 预览使用零 WASM 的 `WebLocalGameStore`（JSON 快照）。
- M3 需要在**不修改 `content/packs/sh-2026-g1s1-starter/` 与 `content-spec/schemas/`** 的前提下，将上述声明式 RPG 养成、经济、任务护眼、家长守护与 `.sbk` 原子备份恢复全部落入可运行的离线闭环，同时完成 M2 QA 遗留的 3 项小优化。

## Goals / Non-Goals

**Goals:**
1. 所有 RPG 核心数值与状态机（装备增益上限、铁匠铺 100% 成功、星光商城离线轮换与限购、任务生成、打卡休息卡、护眼时长、家长门禁、学情聚合、`.sbk` ZIP 编解码与验真）全部沉淀在纯 Dart `app/lib/domain/`，可无模拟器 100% 确定性单测并驱动 30 天多画像跑测机器人。
2. Drift SQLite（`schemaVersion 1 → 2`）与 `WebLocalGameStore` 保持 100% 双轨契约一致，所有跨表写入（喂宠进化、换装、锻造、商城购入、任务领奖、签到里程碑）单事务原子提交，异常完整回滚。
3. `.sbk` 备份导出与恢复在 Android/VM（SQLite `VACUUM INTO`）与 Web（规范 JSON 快照）均提供可注入字节/临时路径的接口，确保防 Zip-Slip、SHA-256 验真、版本校验与失败无损回滚。
4. 平板横屏（`1024×600` / `1280×800`）全部儿童界面零溢出、主操作热区 `>= 56dp`，家长入口低调 2 秒长按防误触。

**Non-Goals:**
- 不引入任何网络请求、云备份、账号体系、广告、真钱内购、盲盒抽卡或原生重型第三方插件（如 `file_picker` / `fl_chart`）。
- 不实现离线 MP4 微课播放器与外部 `.sbp` 内容包导入管理（留给 M4，本次引入的 `archive` + `crypto` 将在 M4 直接复用）。
- 不修改 `content/packs/sh-2026-g1s1-starter/` 或 `content-spec/schemas/`。

---

## Decisions

### Decision 1: 引入纯 Dart 离线依赖 `archive` 与 `crypto`（兼供 M3 `.sbk` 与 M4 `.sbp`）

- **决策**：在 `app/pubspec.yaml` 运行时依赖新增 `archive`（如 `^3.6.1` 或与当前 Dart 3.14 兼容的稳定版 `^4.0.2`）与 `crypto`（`^3.0.6`），并同步更新 `app/test/security/dependency_and_safety_guard_test.dart` 白名单。不引入 `file_picker` 等原生平台插件，文件导出/导入采用轻量 `BackupFileGateway` 抽象（默认读写应用本地 `backups/` 目录，支持传入任意本地文件路径或内存字节以供平板拷贝与自动化测试）。
- **选型理由**：
  1. `archive` 与 `crypto` 均为 100% 纯 Dart 实现，**零 Android/iOS 原生代码、零额外权限声明、零网络调用**，同时在 Android APK、Linux VM 单测与 Flutter Web 预览三端开箱即用。
  2. `crypto` 提供标准 RFC-6234 SHA-256，既服务于 `.sbk` `files_sha256` 完整性验真，又服务于家长 4 位 PIN 的加盐哈希（`sha256$<hexSalt>$<hexDigest>`），杜绝手写散列漏洞。
  3. M4 导入外部 `.sbp` 离线内容包同样需要 ZIP 解压、Zip-Slip 路径防护与 SHA-256 清单验真，现在引入一举两得，零重复建设。
- **备选方案对比**：
  - *备选 A：纯 Dart 手写 ZIP 编码器 + SHA-256* — ZIP 规范（CRC32、UTF-8 旗标、中央目录、Deflate）与密码学哈希极易埋边界缺陷，且 M4 仍需解压 `.sbp`，性价比极低。
  - *备选 B：引入 `file_picker` + `share_plus`* — 额外拉入多套 Android 原生插件与存储/Intent 权限配置风险，且在无模拟器 `flutter test` 中不易端到端验证；后续如确需系统 SAF 选择器可在 `BackupFileGateway` 上渐进叠加，无需在 M3 膨胀依赖。
- **风险与缓解**：验证 `flutter pub get` 与合并后 Android 清单确认 `archive`/`crypto` 零传递网络权限；静态守卫测试仍硬拦截所有网络/广告/支付/WebView 包。

### Decision 2: Drift SQLite `schemaVersion 1 → 2` 增量幂等迁移（新增 3 张表）与槽位单一事实来源

- **决策**：将 `AppDatabase.currentSchemaVersion` 从 `1` 升级为 `2`，在 `onUpgrade(from, to)` 当 `from < 2` 时以幂等 `m.createTable(...)` 新增 3 张专用持久化表（共 14 张表），原有 11 张表结构零破坏变更：
  1. `streak_states`（PK: `profile_id`）：
     - `profile_id` TEXT PK
     - `current_streak` INT DEFAULT 0
     - `longest_streak` INT DEFAULT 0
     - `last_checkin_date_key` TEXT NULL（`YYYY-MM-DD`）
     - `rest_card_month_key` TEXT（`YYYY-MM`）
     - `rest_cards_remaining` INT DEFAULT 2
     - `checked_in_dates_json` TEXT DEFAULT `'[]'`（近期已签到日期列表）
     - `rest_card_used_dates_json` TEXT DEFAULT `'[]'`（休息卡守护日期列表）
     - `claimed_milestones_json` TEXT DEFAULT `'[]'`（已领取的 `3/7/14/30` 里程碑）
     - `updated_at` INT
  2. `shop_weekly_purchases`（PK: `profile_id, week_key, shop_item_id`）：
     - `profile_id` TEXT
     - `week_key` TEXT（ISO 周 `YYYY-Www`）
     - `shop_item_id` TEXT
     - `purchased_count` INT DEFAULT 0
     - `updated_at` INT
  3. `daily_pacing_states`（PK: `profile_id, date_key`）：
     - `profile_id` TEXT
     - `date_key` TEXT（`YYYY-MM-DD`）
     - `accumulated_sec` INT DEFAULT 0（今日累计学习秒数）
     - `continuous_sec` INT DEFAULT 0（距上次护眼休息连续秒数）
     - `extra_granted_minutes` INT DEFAULT 0（家长当日临时延长分钟数）
     - `eye_rest_breaks_taken` INT DEFAULT 0
     - `updated_at` INT
- **槽位持久化单一事实来源（零双写漂移）**：
  - 角色 4 槽位装备（`head`/`cloak`/`weapon_tool`/`backpack`）、装扮（`outfit`）与树屋 4 槽位摆件（`wall_lantern`/`desk_prop`/`window_view`/`floor_rug`）统一复用已有 `inventory_items.equipped_slot` 列；同一槽位穿戴新物品时在单事务中清空旧物品的 `equipped_slot` 并写入新物品。
  - 宠物专属槽位（`pet_gear`）以已有 `companion_states.equipped_pet_gear_id` 为唯一事实来源（按活跃伙伴独立穿戴，不混写 `inventory_items.equipped_slot`），避免切换伙伴时状态冲突。
  - 家长 PIN 以自描述格式 `sha256$<32hexSalt>$<64hexDigest>` 存入已有 `parent_settings.pin_hash`，无需修改表列。
- **双轨存储 `mistakeUpdates` 无 `id` 晋级记录防御（M2 QA 优化 #3）**：
  - 在 `DriftGameStorageBundle` 与 `WebLocalGameStore` 的 `completePreviewTransaction` / `runSettlementTransaction` 中，将 `mistakeUpdates` 路由判断由 `if (update.id != null)` 强化为 `if (update.id != null || update.srsStage > 0 || update.resolvedAt != null)`，均走 `updateMistake`（内部已支持按 `(profileId, questionId)` 兜底查找更新），彻底消除无 `id` 晋级记录被 `upsertMistakeOnWrong` 误重置回阶段 0 的隐患。
- **选型理由与备选对比**：
  - *备选 A：维持 `schemaVersion = 1`，把打卡、商城限购、时长状态塞进 `parent_settings` 或 `daily_quests` 伪造行* — 违反关系语义、查询脆弱且污染学情/任务表。
  - *采用增量 `schemaVersion 1 → 2`* — 全部为纯新增表，零 `ALTER TABLE` 风险，同时端到端验证 Drift 真实版本迁移机制与 `.sbk` 恢复旧版 v1 备份的自动迁移能力。

### Decision 3: 纯 Dart RPG 经济与增益引擎（`EquipmentBonusCalculator`、`ForgeEngine`、`StarlightShopEngine`）

- **1. `EquipmentBonusCalculator`（`app/lib/domain/equipment/equipment_bonus_calculator.dart`）**：
  - 输入：已穿戴英雄装备（4 槽位）、活跃伙伴 `equippedPetGearId` 对应宠物装备、活跃伙伴 `pet_skill`、背包已拥有 `skill` 类物品（如 `rew.skill.leaf_shield`）以及 `rewardsById` 目录。
  - 升星微增规则（温和非破坏公平）：基础 `stat_bonuses` 上，升星等级 `upgradeLevel > 1` 仅对百分比类增益每级温和 `+0.02`（`+2%`），对 `combo_sparkle_visual` 每级 `+1`，**最终严格钳位在全局硬上限内**：
    - `freeL1Hint`: `clamp(0, 1)`（来自 `rew.equip.star_calc_wand` 或 `cmp.momo_owl` 技能）
    - `bossShieldPlusOne`: `clamp(0, 1)`（来自 `rew.equip.leaf_cloak`、`rew.skill.leaf_shield` 或 `boss_shield_plus_one` 宠物技能）
    - `mistakeXpBoost`: `clamp(0.0, 0.25)`（来自 `rew.equip.star_headband` 等）
    - `stardustBonus`: `clamp(0.0, 0.25)`（来自 `rew.equip.pinecone_pack` 等）
    - `companionBondBoost`: `clamp(0.0, 0.25)`（来自 `rew.equip.mili_leaf_scarf` 等）
    - `comboSparkleVisual`: `clamp(0, 3)`（纯视觉连击特效等级）
    - `materialDropBoost`: `bool`（来自 `cmp.mili_fox` 技能）
    - `slowVoiceEcho`: `bool`（来自 `cmp.paopao_dolphin` 技能）
  - **与副本引擎的真实联动**：
    - `PlaySessionFsm.start` 接收 `EffectiveEquipmentBonuses`（默认全零，向后兼容既有测试）：
      - `bossShieldPlusOne > 0` 时给 `BossBattleFsm` 提供 1 格护盾叶子（`helperSkillAllowed == true`）。
      - `freeL1Hint > 0` 时本关首次请求 L1 提示标记为「免费启发守护」：保留 `hintMasteryCoefficient = 1.0`（而非 `0.95`），且继续保持 L1 零扣满星。
      - 结算时：`stardustEarned = (baseStardust * (1 + bonuses.stardustBonus)).round()`；错题副本 `xpEarned = (baseXp * (1 + bonuses.mistakeXpBoost)).round()`；`companionBondEarned = (baseBond * (1 + bonuses.companionBondBoost)).round()`。
      - 树屋喂食同样应用 `companionBondBoost`（最爱零食基础 `+25`，其他零食基础 `+15`）。
      - 零装备时全部加成为 `0`，所有关卡与 Boss 战 100% 可 3 星通关。
- **2. `ForgeEngine`（`app/lib/domain/forge/forge_engine.dart`）**：
  - 严格执行儿童安全铁律：若 `recipe.guaranteedSuccess != true` 直接抛出 `ForgeSafetyException`。
  - 三模式判定：
    - `craft`：检查 `unlockLevel`、星尘与原料；若产出为唯一持久类（`equipment`/`room_decor`/`outfit`）且已拥有则标记 `alreadyOwned` 防止误浪费材料。
    - `upgrade`：检查产出为 `equipment` 且已拥有、`targetLevel` 位于 `2..maxUpgradeLevel` 且当前 `upgradeLevel < targetLevel`（严禁降级或重复满级消耗）。
    - `synthesize`：检查原料与星尘即可重复合成高阶材料（如 3 橡果木片 + 1 星辰矿石 + 10 星尘 → 1 星光橡木）。
  - 通过单事务 `GameStorageBundle.executeForgeTransaction` 原子扣减星尘/原料并写入产出或升星等级。
- **3. `StarlightShopEngine`（`app/lib/domain/shop/starlight_shop_engine.dart`）**：
  - 运行时强制校验 `shop.antiMonetizationDeclaration.isFullyCompliant` 与全部商品 `currency == 'stardust'`、`price >= 0`，违规立即抛出 `ShopSafetyException`。
  - **离线每日确定性轮换**：基于 FNV-1a 64-bit 哈希 `'$packId::$dateKey'` 从 `daily_rotation_pool` 确定性选取最多 2 项当日特惠，折扣 `discountPct` 钳位 `0..50`，折后星尘 `max(0, (price * (100 - discountPct) / 100).round())`（原价 `> 0` 时最低 `1` 星尘），零联网、零倒计时焦虑条。
  - **周限购与防重购**：按 ISO 周键 `YYYY-Www` 查询 `shop_weekly_purchases`，达到 `stock_limit_per_week` 返回 `weeklyLimitReached`；单次限购的持久类装备/摆件若已拥有返回 `alreadyOwned`。通过 `GameStorageBundle.executeShopPurchaseTransaction` 原子扣星尘、入背包并递增本周购买计数。

### Decision 4: `QuestBoardEngine`、`StreakEngine` 与全局 `PacingController` 架构

- **1. `QuestBoardEngine`（`app/lib/domain/quest/quest_board_engine.dart`）**：
  - 严格对齐 `gamification-catalog.schema.json#quest_templates`：
    - 每日任务（`cadence: "daily"`, `date_key: "YYYY-MM-DD"`）：优先选用内容包 `daily` 模板（按 `enabledSubjects` 过滤；若本地无未解决错题，`mistake_review` 模板自动替换为巩固任务避免无法完成）。当家长设定的 `dailyQuestTarget`（3–5）超出包内模板数（例如启航包有 4 项日模板而家长设 5），使用**零学科/零包 ID 硬编码的通用学习习惯目标**（如「今日完成 2 次任意探索冒险」，仅引用通用 `trigger_scenario`）补齐；同一 `dateKey` 幂等返回既有行。
    - 每周任务（`cadence: "weekly"`, `date_key: "YYYY-Www"`）：优先选用包内 `weekly` 模板（如 `qt.weekly.five_adventures`），不足 3 项时以无学科硬编码的通用每周习惯目标补足至 3 项（如「本周攻克 6 道错题迷雾」「本周完成 2 次素养探索」）。
  - **自动联动**：在 `GameSessionController` 的 `settleDungeonSession`、`completePreview` 与作业实验室答完后自动推进匹配任务 `progressCount` 并触发当日自动签到（`StreakEngine`），无需额外空点签到按钮。
- **2. `StreakEngine`（`app/lib/domain/quest/streak_engine.dart`）**：
  - 跨月自动将 `rest_cards_remaining` 刷新为 `2`（记录 `rest_card_month_key = YYYY-MM`）。
  - 日历差 `gapDays = today.difference(lastCheckin).inDays`：
    - `gapDays <= 0`：同日幂等，无变化。
    - `gapDays == 1`：`currentStreak += 1`。
    - `gapDays > 1` 且 `missedDays = gapDays - 1 <= restCardsRemaining`：自动消耗 `missedDays` 张休息卡、记录 `restCardUsedDates` 并延续 `currentStreak += 1`。
    - `missedDays > restCardsRemaining`：温和从 `1` 重新累计，保留 `longestStreak`，零进度惩罚。
  - 里程碑 `3 / 7 / 14 / 30` 天：首次达成记录至 `claimed_milestones_json`，发放阶梯 XP/星尘，并在第 7 天检查当前内容包是否存在 `rew.badge.streak_7days` 动态颁发徽章。
- **3. 全局 `PacingController`（`app/lib/domain/pacing/pacing_controller.dart` + `features/pacing/`）**：
  - 纯 Dart 有限状态机 `PacingPhase`：`active` → `eyeRestDue` → `eyeRestBreak` → `dailyCapGracefulFinish` → `dailyCompleted`。
  - 在 `StudyBuddyApp` 顶层通过 `MaterialApp.router(builder: ...)` 叠加全局 `PacingGuardOverlay`：
    - `PlaySessionScreen` 与 `PreviewGuideScreen` 进入/退出时向 `pacingControllerProvider` 上报 `setInActivePlaySession(true/false)`。
    - 应用退后台（`AppLifecycleState.paused/inactive`）暂停秒表并落盘 `daily_pacing_states`，避免熄屏误计时；回前台按新本地日期自动跨天清零。
    - 连续达 `eyeRestIntervalMinutes`（默认 20 分）弹出温柔护眼远眺层（伙伴 `rest_stretch` 表情 + 20 秒倒数伸展 + 「家长跳过」接 Parent Gate）。
    - 今日累计达 `dailyLimitMinutes + extraGrantedMinutes`（默认 40 分）时：若 `isInActivePlaySession == true`，仅在顶部展示非阻塞提醒条，**允许孩子体面完成本关并领取全部奖励**；待离开关卡结算页后立即平滑进入「今日冒险圆满结束」页，仅可经 Parent Gate 临时延长（`+15` 分钟写入 `daily_pacing_states.extra_granted_minutes`）。

### Decision 5: 家长门禁、纯自绘离线学情报告与 `.sbk` 6 步原子备份恢复

- **1. Parent Gate（`app/lib/domain/parent/parent_gate_service.dart`）**：
  - 入口：主岛角落低调图标，使用自定义 2 秒长按交互器（带环形进度动效，松手早于 2 秒立即归零，杜绝低龄儿童误点）。
  - PIN 哈希：`sha256$<32hexSalt>$<64hexDigest>`，使用 `crypto.sha256` 与 `Random.secure()` 生成盐值，比对采用定长字节异或常量时间函数；严禁日志或数据库出现明文 PIN。
  - 算式挑战：未设 PIN 或点「忘记 PIN」时生成两位数 × 一位数（如 `14 × 7`）或整除两位数除法（如 `96 ÷ 8`），支持注入 `Random` 便于测试确定性验证。
- **2. 离线学情报告（`app/lib/domain/parent/learning_report_aggregator.dart`）**：
  - 纯 Dart 聚合器，输入 `LoadedContentPack`、`kp_mastery`、`mistake_records`、`session_logs`、`streak_states` 与 `nowMs`：
    - 学科掌握度热力条（按 `chinese`/`math`/`english`/`literacy` 分组，关联 `pack.knowledgePointsById` 名称，计算均分与逐项进度）；
    - 错题统计（待清雾/到期/已掌握）与高频错因 Top 3（复用 `SrsScheduler.topErrorTags` 并从 `pack.questions` 映射中文补救提示）；
    - 近 7 天每日汇总（学习分钟数、会话数、平均正确率），使用纯 Flutter `CustomPainter` 绘本风柱状/折线图呈现，零第三方图表库依赖。
- **3. `.sbk` 备份与 6 步原子恢复（`domain/backup/` + `data/backup/`）**：

```mermaid
flowchart LR
    A["导入 .sbk 字节/文件"] --> B["1. ZIP解码与防Zip-Slip路径检查"]
    B --> C["2. 解析backup_manifest.json并核验SHA-256"]
    C --> D["3. 校验backup_schema_version与db_schema_version<=2"]
    D --> E["4. 写入临时Staging库并打开验完整性(自动迁移v1->v2)"]
    E --> F["5. 关闭活库->复制.rollback回滚点->原子替换->重开验可读"]
    F -->|"成功"| G["清理.rollback并重载Riverpod全局状态"]
    F -->|"任何异常"| H["从.rollback无损恢复原库并重开->原数据零损坏"]
```

- **导出一致性**：
  - Android/VM（SQLite）：使用 `await db.customStatement("VACUUM INTO ?", [tempSnapshotPath])` 生成单一事务一致、无 WAL 残留的完整 SQLite 文件，再与 `backup_manifest.json` 打包为标准 `.sbk` ZIP。
  - Web（`WebLocalGameStore`）：导出规范 JSON 快照 `study_buddy_snapshot.json`（含 `schema_version: 2` 与全部 14 集合）+ `backup_manifest.json`（`storage_format: "web_json"`），执行同样 SHA-256 与 Zip-Slip 防护，并在内存克隆草稿校验通过后才原子切换 `_state` 与 `localStorage`。
- **可测试服务接口**：`BackupService` 直接接收/输出 `Uint8List`（`exportBackupBytes()` / `importBackupBytes(Uint8List bytes)`）并配 `BackupFileGateway` 读写本地文件，测试可直接注入内存字节、临时文件、篡改字节、Zip-Slip 恶意 ZIP 与模拟替换异常，100% 端到端覆盖。

### Decision 6: 保持内容与引擎严格分离及 3 项 M2 QA 清理

- **内容边界**：所有宠物进化门槛（`0/100/300`）、伙伴小剧场（`sty.g1s1.mili_bond_story`）、5 槽位装备数值、铁匠铺配方、星光商城货架与轮换池、树屋摆件槽位、徽章与任务模板 100% 从 `LoadedContentPack` 读取。
  - 伙伴小剧场解锁规则采用内容无关的递增亲密度门槛序列 `[50, 100, 300]` 映射至该伙伴按 `story_id` 排序的 `trigger_type == "companion_bond"` 剧情列表（不硬编码 `sty.g1s1.mili_bond_story`）。
- **M2 QA 3 项优化落地**：
  1. `MistakeDungeonAssembler.buildAllSubjectStationDungeon`：移除硬编码默认值 `'sh54.g1.s1.math.u01.kp01'`、`'rew.pet_snack.honey_pinecone'` 与 `'rew.mat.star_ore'`，改为显式接收调用方从 `LoadedContentPack` 动态解析的 `kpIds`、`guaranteedDrops`、`materialDrops`（省略时为空集合）。
  2. `BossBeamBattleStageCanvas`：新增 `bossVisual: MediaRef?` 与 `packRootPath: String?` 参数（由 `GameModeStageFactory` 从 `dungeon.bossConfig?.bossVisual` 传入），优先经 `PackArtworkView` 渲染，保留 `npc.pinecone_king` 自绘兜底仅在 `bossVisual` 匹配松果大王或无资产时的通用绘本 Boss 占位，彻底支持 2–5 年级任意新 Boss。
  3. 双轨存储 `mistakeUpdates` 晋级防御（见 Decision 2）。

---

## 模块与路由增量蓝图

```text
app/lib/
├── domain/
│   ├── equipment/
│   │   └── equipment_bonus_calculator.dart     # 5槽位+技能+升星汇总与全局硬上限
│   ├── forge/
│   │   └── forge_engine.dart                   # craft/upgrade/synthesize + guaranteed_success 守卫
│   ├── shop/
│   │   └── starlight_shop_engine.dart          # 纯星尘/反氪金守卫 + 离线日轮换 + 周限购
│   ├── quest/
│   │   ├── quest_board_engine.dart             # 日3-5/周3幂等生成、自动推进与领奖
│   │   └── streak_engine.dart                  # 自动签到、月2张休息卡、3/7/14/30里程碑
│   ├── pacing/
│   │   └── pacing_controller.dart              # 20分护眼与40分体面收尾纯Dart FSM
│   ├── parent/
│   │   ├── parent_gate_service.dart            # 加盐SHA-256 PIN + 随机两位数乘除算式
│   │   └── learning_report_aggregator.dart     # 掌握度热力、错因Top3、近7天统计
│   └── backup/
│       ├── backup_models.dart                  # BackupManifest、ProfileSummary、结果枚举
│       └── backup_archive_codec.dart           # ZIP打包/解包、防Zip-Slip、SHA-256验真
├── data/
│   ├── db/
│   │   ├── app_database.dart                   # schemaVersion = 2 (新增3表共14表)
│   │   └── drift_repositories.dart             # 新增经济/任务/打卡/时长事务 + 无id错题防御
│   ├── storage/
│   │   └── web_local_game_store.dart           # v2双轨同步 + v1快照向后兼容 + 快照导出/恢复
│   └── backup/
│       ├── backup_service.dart                 # 统一导出/6步原子恢复接口
│       ├── backup_service_io.dart              # SQLite VACUUM INTO + .rollback 原子替换
│       └── backup_service_web.dart             # Web JSON 快照 + 内存原子切换
└── features/
    ├── treehouse/                              # 升级：喂宠进化、伙伴切换、5槽位装备、4槽位摆件、绘本与徽章墙
    ├── forge/                                  # 新增 `/forge` 叮当熊敲锤铁匠铺
    ├── shop/                                   # 新增 `/shop` 松鼠阿栗纯星尘商城
    ├── quests/                                 # 新增 `/quests` 日/周任务板与温和打卡日历
    ├── pacing/                                 # 新增 全局护眼弹层 + 今日冒险圆满结束页
    ├── parent/                                 # 新增 ParentGateDialog + `/parent` 配置/报告/备份中心
    └── shared/art/                             # 扩展 装备叠层、树屋4摆件绘制、叮当熊与松鼠阿栗立绘
```

### 新增 GoRouter 路由

- `/forge` → `StarlightForgeScreen`
- `/shop` → `StarlightShopScreen`
- `/quests` → `QuestBoardScreen`
- `/parent` → `ParentHubScreen`（带路由守卫：未持有本次 Parent Gate 一次性通过令牌时自动重定向回 `/island`，防止绕过门禁直达！）

---

## Risks / Trade-offs

- **[Risk] 橡果森林岛顶部 HUD 与底部坞新增入口过多导致 `1024×600` 横屏溢出** → **Mitigation**: 采用紧凑双区设计：顶部 HUD 保留角色头像/星尘 + 紧凑 4 快捷营地按钮（树屋/铁匠/商城/任务，带角标）+ 右上角 2 秒长按低调家长图标；底部探索坞维持原有 4 学习场景按钮；编写 `1024×600` 与 `1280×800` 双分辨率 Widget 零溢出测试。
- **[Risk] SQLite `.sbk` 恢复时旧连接未完全关闭或残留 `-wal`/`-shm` 文件导致数据库损坏** → **Mitigation**: 恢复前显式 `await bundle.close()`，清除同名 `-wal`/`-shm` 文件，先复制到 `.rollback` 再替换，并立即重新打开执行 `PRAGMA integrity_check` + 主表查询验证；任何异常自动还原 `.rollback` 并重开原库。通过单元测试模拟 IO 替换失败验证零损坏回滚。
- **[Risk] Web 预览与 Android 备份文件格式不同（`web_json` vs `sqlite`）** → **Mitigation**: `backup_manifest.json` 显式声明 `storage_format`（`"sqlite"` / `"web_json"`），恢复前清晰校验平台格式兼容性并给出友好中文提示（同时测试对两种格式分别完整验证导出 → 清空 → 恢复）。
- **[Risk] 30 天内装备/任务叠加导致星尘通胀或卡死** → **Mitigation**: 所有百分比增益硬上限 `<= 25%`、重复刷关 XP 递减、每周限购生效，并在 `simulation_30day_test.dart` 用慢热生/学霸/断签恢复 3 画像跑满 30 天验证数值区间健康且永不负值/死锁。
- **[Risk] 家长忘记自设 4 位 PIN 后在纯离线设备上永久无法进入家长端** → **Mitigation**: 门禁弹窗提供「忘记 PIN？改用家长算式验证」切换入口，通过两位数乘除法算式后可直接进入并重设/清除 PIN，兼顾防低龄儿童误入与离线可恢复性。

## Migration Plan

1. **Drift SQLite `v1 → v2` 迁移**：
   - 更新 `app_database.dart` 定义 `StreakStatesTable`、`ShopWeeklyPurchasesTable`、`DailyPacingStatesTable`，`currentSchemaVersion = 2`。
   - `onUpgrade` 当 `from < 2` 时逐表创建 3 张新表，不修改既有 11 表结构。
   - 运行 `dart run build_runner build --delete-conflicting-outputs` 更新 `app_database.g.dart`。
   - 新增真盘 SQLite v1 文件升级至 v2 的迁移单元测试（手工以原始 SQLite DDL 创建 v1 11 表并写入数据，再以 v2 `AppDatabase` 打开并断言 14 表齐全、旧数据无损）。
2. **`WebLocalGameStore` 向后兼容**：
   - 序列化写入 `schema_version: 2` 及 3 个新字段（`streak_states`、`shop_weekly_purchases`、`daily_pacing_states`）；反序列化读取旧 v1 JSON 时缺失字段自动安全初始化为空集合。
3. **`.sbk` 备份向后兼容**：
   - 允许恢复 `1 <= db_schema_version <= AppDatabase.currentSchemaVersion` 的合法 `.sbk`（恢复 v1 SQLite 快照时由 Staging `AppDatabase` 自动执行 v1→v2 迁移并通过完整性校验）；拒绝 `db_schema_version > currentSchemaVersion` 的未来版本备份并保持当前库零改动。
