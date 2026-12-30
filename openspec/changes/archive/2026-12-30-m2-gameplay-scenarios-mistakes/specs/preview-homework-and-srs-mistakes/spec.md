# preview-homework-and-srs-mistakes Specification

## Purpose

定义预习侦察导学卡、作业辅导「学伴实验室」与 3 级不剧透提示梯 UI、错题自动归集与 5 阶 SRS 间隔复习调度（`+1/3/7/14/30` 天）、动态错题迷雾副本组装器及「错题清雾站」/「素养探索」核心学习场景闭环。

## ADDED Requirements

### Requirement: 预习侦察导学卡与微自测闭环（Preview Mode）
应用 SHALL 实现离线预习侦察页（对齐 `content-spec/schemas/learning-material.schema.json`），渲染 `slides[]` 分页图文导学卡、1–2 年级默认拼音、慢速语音朗读、`key_takeaway` 与全部 4 类 `interactive_action`（`count_tap`/`tap_reveal`/`listen_repeat`/`flip_card`），衔接 `quick_check_question_ids` 微自测，完成后发放轻量探索奖励、写入 `session_logs`（`scenario_type: "preview"`）并一键跳转对应副本。

#### Scenario: 完成数学预习侦察卡分页互动、微自测并一键跳转森林数字桥
- **GIVEN** 角色在主岛进入预习侦察并打开 `mat.g1s1.math.u01_add10_preview`（2 张导学卡 + 2 道微自测题）
- **WHEN** 依次完成 `count_tap` 与 `tap_reveal` 互动操作、点击语音朗读并答完 2 道微自测题
- **THEN** 本地原子发放轻量探索 XP/星尘并写入 `session_logs`（`scenario_type == "preview"`），展示「去挑战森林数字桥」一键跳转按钮且重启后奖励保留

#### Scenario: 绿色小岛安全故事导学卡离线可学并衔接素养副本
- **GIVEN** 角色通过素养探索或预习入口打开 `mat.g1s1.literacy.u01_sorting_story`
- **WHEN** 翻阅湿垃圾与可回收物 2 张拼音导学卡并完成内嵌微自测 `q.g1s1.literacy.u01_kp01_001`
- **THEN** 完成探索结算并可一键跳转至 `dng.g1s1.literacy.u01_green_island` 泡泡分拣副本

### Requirement: 作业辅导「学伴实验室」与 3 级不剧透渐进提示梯
答题页右下角 SHALL 固定 >= `56dp`「伙伴提示」按钮，严格按 `hint_ladder` 逐级解锁 L1 方向启发（显式标示免费不扣满星，`hint_l1_penalty == false`）→ L2 方法拆解 → L3 关键示范，L1/L2 严禁泄露最终答案；独立「学伴实验室」（`/homework`）支持按学科/知识点练习包内全部题目并查看完整 `error_diagnosis` 与 `remediation_tip`。

#### Scenario: 答题页右下角逐级解锁 3 级提示且 L1 提示不扣满星
- **GIVEN** 儿童正在作答配备 3 级 `hint_ladder` 的 `q.g1s1.math.u01_kp02_002`
- **WHEN** 依次点击右下角「伙伴提示」按钮解锁 L1、L2、L3 并重听朗读
- **THEN** 提示严格按 L1→L2→L3 顺序展开且不跳过级别，L1 明确标示「免费启发不扣星」，仅使用 L1 首次答对仍可获得 3 星满星

#### Scenario: 在学伴实验室按学科练习全题库并查看错因补救提示
- **GIVEN** 儿童从主岛探索坞进入「学伴实验室」切换数学、语文、英语与素养标签
- **WHEN** 分别演练语文象形字连线、英语跟读或数学分步题，并故意提交一次错误答案
- **THEN** 界面完整展示 `kid_feedback`、`remediation_tip` 及可选「去看导学卡」跳转按钮，同时将错题自动归集至本地 `mistake_records`

### Requirement: 纯 Dart 错题自动归集与 5 阶 SRS 间隔复习调度（SrsScheduler）
纯 Dart 领域层 SHALL 实现 `SrsScheduler` 管理 `mistake_records` 生命周期：首次答错入库 `srs_stage = 0`（`next_review_at = now + 1 天`）；错题复习首答正确晋升阶段并依次排期 `+1 → +3 → +7 → +14 → +30` 天，第 5 阶通过后写入 `resolved_at` 标记已掌握；复习再错回退 `srs_stage = 0`（`+1` 天）并合并去重 `error_tags`。Drift SQLite 与 `WebLocalGameStore` MUST 保持双轨契约一致。

#### Scenario: 错题连续 5 次复习首答正确依次晋级直至掌握
- **GIVEN** 一条新入库错题位于 `srs_stage = 0`（`+1` 天到期）
- **WHEN** 依次在 5 次错题复习中首答正确并交由 `SrsScheduler.onReviewCorrect` 计算
- **THEN** 阶段依次推进为 `1(+3天) → 2(+7天) → 3(+14天) → 4(+30天) → 5(resolved_at != null)` 并标记已掌握

#### Scenario: 错题复习再错回退第 0 阶并合并错因标签且双轨存储去重一致
- **GIVEN** 某错题处于 `srs_stage = 2` 且已有 `error_tags: ["counting_off_by_one"]`，分别在 Drift SQLite 与 `WebLocalGameStore` 中持久化
- **WHEN** 复习再次答错并触发 `make_ten_split_error`，执行事务更新
- **THEN** 两端存储均原地更新为 `srs_stage = 0`、`next_review_at = now + 1 天`、`resolved_at = null` 且 `error_tags` 去重合并为 2 个标签，不新增重复活跃记录

### Requirement: 动态错题迷雾副本组装器（MistakeDungeonAssembler）与错题清雾站
纯 Dart 领域层 SHALL 实现 `GameModeCompat`（对齐 `tools/content-kit/src/game-mode-compat.mjs`）与 `MistakeDungeonAssembler`：针对 `mode == "dynamic_mistakes"` 副本按兼容题型、到期优先（不足时补入未解决错题）、题型穿插组装 5–8 题（按配置与实际错题数弹性收敛），零错题时展示温和「迷雾已清空」祝贺与热身选项；通关推进 SRS 并显著提升 `kp_mastery`。独立「错题清雾站」提供总览与全题型一键清雾入口。

#### Scenario: 故意答错后进入错题迷雾山谷自动组装并通关推进 SRS
- **GIVEN** 儿童在「森林数字桥」故意答错 2 道数学题并完成通关，随后点击地图节点 `dng.g1s1.math.u01_mistake_mist`（`magic_kitchen`）
- **WHEN** `MistakeDungeonAssembler` 动态组装这 2 道兼容错题，且儿童在魔法厨房舞台首答全对通关
- **THEN** 两条 `mistake_records` 原子晋升至 `srs_stage = 1`（`+3` 天）、关联 `kp_mastery` 显著提升，杀进程重启后进度与 SRS 状态一致

#### Scenario: 零未解决错题时展示温和迷雾清空祝贺与自选热身选项
- **GIVEN** 当前角色无任何未解决的兼容错题
- **WHEN** 儿童进入 `dng.g1s1.math.u01_mistake_mist` 或打开「错题清雾站」
- **THEN** 界面展示伙伴温暖祝贺「迷雾已全部清空！」及「返回地图」「巩固热身」大按钮，绝不出现空列表崩溃或白屏

#### Scenario: 错题清雾站聚合高频错因并支持跨学科全题型一键清雾
- **GIVEN** 本地错题本包含语文连线错题（`matching_pairs`）与数学填空错题（`fill_blank_tiles`）
- **WHEN** 儿童打开「错题清雾站」查看待清雾/已掌握统计与高频错因列表，并点击「一键清雾挑战」
- **THEN** 页面清晰呈现错因统计与补救提示，启动的全题型兼容清雾副本完整包含语文与数学全部未解决错题
