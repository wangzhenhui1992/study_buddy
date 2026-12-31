# quests-streak-and-pacing Specification

## Purpose

定义离线日常与周任务板（`/quests`）、学习驱动自动签到、温和连续打卡（含每月 2 张休息卡与 3/7/14/30 天里程碑）以及全局防沉迷护眼节奏控制器（`PacingController`：20 分钟护眼休息弹层与可调每日时长上限体面收尾），兼顾长期正向习惯培养与儿童用眼健康保护。

## ADDED Requirements

### Requirement: 每日 3–5 项与每周 3 项任务幂等生成、自动推进与领奖（QuestBoardEngine）
纯 Dart 领域层 SHALL 实现 `QuestBoardEngine`（对齐 `content-spec/schemas/gamification-catalog.schema.json#quest_templates`）：按本地日期 `YYYY-MM-DD` 幂等生成 `dailyQuestTarget`（3–5 项）每日任务，按 ISO 周 `YYYY-Www` 幂等生成 3 项周任务（优先读取内容包模板，零错题时将错题任务平滑替换为巩固任务，模板不足时以无学科硬编码的通用学习习惯目标补齐）。学习完成自动更新进度，满进度可原子领奖且防重复领取。

#### Scenario: 同一自然日重复打开任务板幂等返回相同任务列表
- **GIVEN** 家长设置 `daily_quest_target = 4` 且当前本地日期为 `2026-12-30`
- **WHEN** 首次生成当日任务与当周任务并持久化，随后多次刷新或杀进程重启再加载
- **THEN** 当日始终精准存在 4 项每日任务、当周存在 3 项周任务，不会产生重复记录或丢失既有进度

#### Scenario: 完成预习与副本后自动推进任务进度并原子领取奖励
- **GIVEN** 当日任务包含 `qt.daily.preview_one`（目标 1）与 `qt.daily.clear_one_stage`（目标 1）
- **WHEN** 儿童完成 1 次预习导学卡与 1 次学科副本，随后在 `/quests` 点击「领取奖励」按钮
- **THEN** 两项任务进度自动变为 `1/1` 且显示可领奖角标；点击领奖后单事务写入 `claimed = true` 并发放对应 XP 与星尘，再次点击不再重复发奖

### Requirement: 学习驱动自动签到、月度 2 张温和休息卡与打卡里程碑（StreakEngine）
纯 Dart 领域层 SHALL 实现 `StreakEngine`：完成任意学习任务（预习、副本、错题复习或素养探索）自动为当日签到；每月自动发放 2 张「温和休息卡」（跨月刷新为 2 张），当断签天数为 1–2 天且余卡充足时自动消耗对应休息卡保住连续天数；超额断签温和从 1 天重新起步（保留历史最长记录且零扣分）；达 `3/7/14/30` 天解锁专属里程碑奖励与徽章（如第 7 天 `rew.badge.streak_7days`）。

#### Scenario: 断签 2 天自动消耗 2 张月度休息卡保护连续打卡不断签
- **GIVEN** 角色连续打卡 5 天（最后签到日 `2026-12-10`），本月剩余 2 张温和休息卡
- **WHEN** 孩子生病休养 2 天后于 `2026-12-13` 完成 1 个副本触发自动签到
- **THEN** `StreakEngine` 自动消耗 2 张休息卡（余 `0` 张）衔接 `12-11` 与 `12-12`，连续打卡顺利升至 6 天并展示温暖守护提示

#### Scenario: 连续打卡达第 7 天自动解锁七天小坚持徽章并防重复发放
- **GIVEN** 角色当前连续打卡 6 天且尚未领取 7 天里程碑
- **WHEN** 次日完成学习任务触发第 7 天自动签到
- **THEN** 连续天数升至 7 天，原子发放 `rew.badge.streak_7days` 与里程碑星尘并记录已领 `7` 天里程碑，同日再玩不重复发放

#### Scenario: 休息卡耗尽后断签温和重计且绝不惩罚已有进度
- **GIVEN** 角色本月休息卡余额为 `0`，连续打卡 8 天、Lv.3、星尘 120、宠物亲密度 110
- **WHEN** 间隔 4 天后再次完成学习签到
- **THEN** `current_streak` 温和重置为 `1`、`longest_streak` 保持 `8`，角色等级、星尘、背包与宠物亲密度零扣减

### Requirement: 全局 20 分钟护眼休息提醒与每日时长上限体面收尾（PacingController）
纯 Dart 领域层与全局外壳 SHALL 实现 `PacingController`（状态机 `active -> eyeRestDue -> eyeRestBreak -> dailyCapGracefulFinish -> dailyCompleted`），依据 `parent_settings` 的 `eye_rest_interval_minutes`（默认 20，可调 10–40）与 `daily_limit_minutes`（默认 40，可调 15–90）追踪连续与今日累计时长并持久化至 `daily_pacing_states`：连续达 20 分钟弹出温和护眼远眺弹层（可经家长门禁跳过）；达每日上限时若正在闯关 MUST 允许体面打完本关并领完奖励，随后切入「今日冒险圆满结束」画面（仅可经家长门禁延长）。

#### Scenario: 连续学习满 20 分钟触发温和伙伴护眼休息弹层
- **GIVEN** 家长配置护眼间隔为 20 分钟，角色已连续活跃学习 1200 秒
- **WHEN** `PacingController` 推进计时至 1200 秒
- **THEN** 全局展示柔和的「护眼小休息」弹层（伙伴呈 `rest_stretch` 伸懒腰状态与语音引导远眺），完成短暂休息或通过家长门禁跳过后连续计时清零恢复冒险

#### Scenario: 闯关中途达到每日时长上限允许体面完成本关并领奖后温柔收尾
- **GIVEN** 家长配置每日上限 40 分钟，孩子在第 39 分钟进入森林数字桥并在第 2 题时今日累计达 40 分钟
- **WHEN** `PacingController` 检测到 `isInActivePlaySession == true` 且达到上限
- **THEN** 状态进入 `dailyCapGracefulFinish` 仅展示顶部温和提示不打断答题，待孩子打完第 3 题并领完全部星级/XP/星尘奖励返回后，平滑切入「今日冒险圆满结束」画面；杀进程重启当日仍保持结束态直至家长门禁延长或跨天重置
