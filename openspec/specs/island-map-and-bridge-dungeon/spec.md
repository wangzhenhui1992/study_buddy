# island-map-and-bridge-dungeon Specification

## Purpose

定义《星光群岛》橡果森林岛 2D 绘本迷雾地图、纯 Dart 副本答题与结算引擎 `PlaySessionFsm`、首个轻游戏外壳「魔法修桥 (`bridge_builder`)」舞台交互与双轨离线语音播报，构成 M1 完整可玩学习闭环。

## Requirements

### Requirement: 数据驱动的橡果森林岛 2D 绘本迷雾地图
冒险主界面 SHALL 从内容包读取 `stories.islands` 与 `dungeons[].map_node`（对齐 `story-chapter.schema.json` 与 `dungeon.schema.json`），在横屏优先的 2D 自绘绘本岛屿画布按 `x_pct`/`y_pct` 绘制节点、按 `connected_dungeon_ids` 绘制路径、按 `unlock_rule` 计算解锁态并按 `fog_radius_pct` 渲染迷雾。节点热区 MUST >= `56dp`；副本通关后对应迷雾消散并刷新后继节点解锁状态。

#### Scenario: 岛屿地图按内容包坐标渲染全部节点并动态评估解锁规则
- **GIVEN** 角色已进入橡果森林岛（`isl.g1.acorn_forest`）且尚未通关任何副本
- **WHEN** 地图页面渲染 `g1s1-starter-dungeons.json` 中全部 4 个 `map_node`
- **THEN** 「森林数字桥」显示为可挑战开放节点，需前置 1 星的「顽皮松果大王」显示为锁定迷雾节点，无任何硬编码节点坐标

#### Scenario: 点击暂未开放的 M2 游戏外壳节点展示友好语音预告
- **GIVEN** 地图上存在需要 M2 游戏外壳或动态错题源的节点（如 `bubble_sorting` 或 `magic_kitchen`）
- **WHEN** 儿童点击该节点
- **THEN** 引擎按数据能力检测优雅弹出伙伴温和预告卡片（带语音朗读与「去森林数字桥」引导按钮），绝不崩溃或白屏

### Requirement: 副本答题与结算领域引擎（PlaySessionFsm）
纯 Dart 领域层 SHALL 实现 `PlaySessionFsm` 与题型判题器（对齐 `question-item.schema.json` 与 `dungeon.schema.json`）：M1 支持 `single_choice_visual`、`true_false_visual`、`audio_listen_pick` 及词块填空 `fill_blank_tiles` 判题；按 `star_rules` 评定 1–3 星，区分首通/重玩 XP，计算星尘、亲密度、固定/满星掉落与确定性区间 `material_drops`，并按正确率更新 `kp_mastery`（区间 `0–100`）。

#### Scenario: 首通森林数字桥 3 题全对结算 3 星、掉落与掌握度
- **GIVEN** 角色首次进入 `dng.g1s1.math.u01_forest_bridge`（依次含 `fill_blank_tiles`、`single_choice_visual`、`true_false_visual` 3 题）
- **WHEN** 依次提交正确答案 `["T4"]`、`"B"`、`"F"` 完成结算
- **THEN** 引擎评定 3 星，发放 `first_clear_xp = 60`、`stardust = 20`、固定与满星掉落、区间的 `rew.mat.acorn_wood`/`rew.mat.star_ore` 材料，并将关联 2 个 `kp_id` 掌握度正向提升

#### Scenario: 重玩已通关副本发放递减经验并保留最高星级
- **GIVEN** 角色已以 3 星通关过 `dng.g1s1.math.u01_forest_bridge`
- **WHEN** 再次游玩该副本并以 2 星成绩结算
- **THEN** 引擎发放 `repeat_clear_xp = 25`（而非首通 60 XP），同时 `dungeon_progress.best_stars` 保持最高记录 3 星且 `clear_count` 加 1

#### Scenario: 英语听音选图题型判题与错因反馈匹配
- **GIVEN** 引擎加载 `q.g1s1.english.u01_kp01_001`（`audio_listen_pick`）
- **WHEN** 提交错误选项 `"B"` 后再提交正确选项 `"A"`
- **THEN** 首次提交命中 `error_diagnosis` 中 `trigger_value == "B"` 的温和鼓励反馈，再次提交 `"A"` 判定正确并推进流程

### Requirement: 魔法修桥轻游戏外壳舞台与温和儿童交互
进入 `bridge_builder` 副本时 SHALL 先检查并播放 `story_triggers.before_story_id` 战前剧情（如 `sty.g1s1.forest_bridge_pre`），随后进入自绘溪流木桥舞台。每答对 1 题铺设发光彩虹木板并触发伙伴跳跃过河动画；答错时严禁刺耳惩罚或红叉羞辱，仅轻晃选项并展示 `error_diagnosis.kid_feedback` 温和鼓励且允许重答。答题卡高度 MUST >= `72dp`、间距 >= `12dp` 并带 `300ms` 防连点保护。

#### Scenario: 魔法修桥全流程答对铺设 3 块彩虹木板并通关
- **GIVEN** 儿童在橡果森林岛点击「森林数字桥」节点
- **WHEN** 完成战前剧情 `sty.g1s1.forest_bridge_pre` 后，依次答对 3 道题（含数字词块填空、单选与判断）
- **THEN** 每答对 1 题对应木板发光落位且伙伴向前跳跃一格，3 块木板全部铺齐后进入通关结算页

#### Scenario: 答错题目时给予伙伴温和鼓励且不阻塞继续闯关
- **GIVEN** 儿童在魔法修桥第 2 题误选错误答案 `"A"`
- **WHEN** 引擎判定该次作答未命中标准答案
- **THEN** 选项卡轻微摇晃并弹出伙伴温和鼓励气泡（读取 `error_diagnosis` 的 `kid_feedback`），儿童可重新选择正确答案继续铺设木板

### Requirement: 通关结算页、胜利剧情衔接与双轨离线语音
副本完成后 SHALL 在单次本地事务中保存角色升级、星尘、掉落物、伙伴亲密度、副本进度、`kp_mastery` 与 `session_logs`，并展示通关结算页（星级弹出、XP 进度条与掉落物展示）；若副本配置 `story_triggers.victory_story_id` 则支持衔接播放胜利剧情。语音服务 SHALL 遵循本地预置音频优先（`just_audio`）、缺失自动降级离线 TTS（`flutter_tts`），任意平台缺失 TTS 时静默安全降级绝不阻塞答题。

#### Scenario: 结算页落库后重启应用全部进度完整保留
- **GIVEN** 儿童在「森林数字桥」结算页领取 3 星、60 XP、20 星尘与锻造材料后返回地图
- **WHEN** 杀进程并重新启动应用
- **THEN** 角色等级/经验、星尘、背包材料数量、森林数字桥 3 星迷雾消散状态及后继节点解锁状态与重启前完全一致

#### Scenario: 配置了胜利剧情的副本在结算后顺利触发胜利剧场
- **GIVEN** 任意通关副本配置了有效的 `story_triggers.victory_story_id`（如 `sty.g1s1.pinecone_boss_victory`）
- **WHEN** 儿童在结算页点击继续冒险按钮
- **THEN** 应用自动衔接进入对应胜利分支剧情剧场并在完成后收藏其故事绘本页

#### Scenario: 离线音频缺失时语音服务自动降级不中断交互
- **GIVEN** 当前台词或 `audio_listen_pick` 题目的 `audio_status` 为 `"tts_only"` 或 `"planned"`（本地音频文件尚未生成）
- **WHEN** 页面自动朗读或儿童点击小喇叭按钮
- **THEN** `AudioVoiceService` 自动降级调用本地 TTS（若无 TTS 引擎则安全无操作并保持视觉字幕高亮），零异常崩溃
