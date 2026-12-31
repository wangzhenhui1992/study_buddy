# five-game-mode-shells Specification

## Purpose

定义统一策略分发的副本游玩引擎（`play_session`），支持 `content-spec/schemas/dungeon.schema.json` 声明的全部 5 大轻游戏外壳与 v1.0 标准兜底舞台，集成 `BossBattleFsm`、双轨音频闪避（Audio Ducking）、交互 SFX 钩子与本地规则型自适应导演基础版。

## Requirements

### Requirement: 统一策略分发副本引擎与 5 大轻游戏外壳舞台
应用 SHALL 将副本页面演进为策略分发架构 `play_session`（完全兼容既有 `/dungeon/:dungeonId` 路由），依据 `dungeon.game_mode.kind` 渲染全部 5 大轻游戏舞台：`bridge_builder`（魔法修桥）、`magic_kitchen`（魔法厨房）、`bubble_sorting`（泡泡分拣）、`boss_beam_battle`（搞笑 Boss 战）与 `treasure_hunt`（星空寻宝），未配置 `game_mode` 的 v1.0 副本自动回退标准闯关舞台。

#### Scenario: 不同副本按 game_mode.kind 自动渲染对应轻游戏舞台
- **GIVEN** 启航包内 4 个副本分别声明 `bridge_builder`、`boss_beam_battle`、`magic_kitchen` 与 `bubble_sorting`，另有测试夹具声明 `treasure_hunt` 与省略 `game_mode` 的 v1.0 副本
- **WHEN** 引擎通过 `/dungeon/:dungeonId` 依次进入各副本
- **THEN** 上方舞台分别渲染彩虹木桥、Boss 护盾战、魔法熬汤锅、漂浮分拣泡泡、星空寻宝脚印及标准星光进度舞台，源码零硬编码副本 ID 分支

#### Scenario: 魔法厨房、泡泡分拣与星空寻宝随答题推进呈现温和正向动效
- **GIVEN** 儿童分别在 `magic_kitchen`（错题迷雾山谷）、`bubble_sorting`（绿色家园分类大冒险）与 `treasure_hunt` 舞台作答
- **WHEN** 每答对 1 题推进进度直至完成全部题目
- **THEN** 魔法锅投入食材冒出彩虹泡泡驱散迷雾、彩色分拣泡泡点破入篮、星空脚印逐格点亮并在终题开启宝箱，所有动效柔和无刺眼频闪

### Requirement: 搞笑 Boss 战领域状态机（BossBattleFsm）与胜利剧场闭环
纯 Dart 领域层 SHALL 实现 `BossBattleFsm`（对齐 `dungeon.schema.json#boss_config`）：维护 `shield_points` 层 Boss 护盾与儿童容错心心，每答对 1 题破盾 1 层；若 `helper_skill_allowed` 为真且拥有 `rew.skill.leaf_shield`、宠物 `boss_shield_plus_one` 技能或穿戴带 `boss_shield_plus_one` 装备（如 `rew.equip.leaf_cloak`），获得最多 1 格护盾叶子抵挡首次答错；舞台画布 MUST 按 `bossConfig.bossVisual` 动态渲染 Boss 视觉而非硬编码角色 ID。

#### Scenario: 击败顽皮松果大王 3 层护盾并解锁胜利剧情与第 2 页绘本
- **GIVEN** 角色已通关森林数字桥并解锁 `dng.g1s1.math.u01_pinecone_boss`（3 层护盾、3 题含 `step_by_step_guided`）
- **WHEN** 儿童依次答对 3 题发射 3 道星光射线击碎全部护盾，在结算页点击「观看胜利故事」并走完分支对话
- **THEN** 顺利播放 `sty.g1s1.pinecone_boss_victory` 剧场、收藏第 2 页绘本 `pg.g1s1.pinecone_king_friends` 并落库持久化，重启后在树屋绘本画廊可见

#### Scenario: 护盾叶子吸收答错冲击且最低保留 1 颗心心永不踢出儿童
- **GIVEN** `BossBattleFsm` 初始化为 3 层 Boss 护盾、3 颗玩家心心与 1 层 `leaf_shield` 护盾叶子
- **WHEN** 儿童在同一道 Boss 题上连续答错 4 次
- **THEN** 第 1 次答错由护盾叶子无伤吸收且心心不变，后续答错最多降至最低 1 颗温暖心心并提示伙伴陪伴重答，绝不出现「挑战失败」踢出界面

#### Scenario: 穿戴绿叶披风激活 Boss 护盾叶子且全局上限为 1
- **GIVEN** 角色未持有 `rew.skill.leaf_shield`，但在 `cloak` 槽位穿戴铁匠铺锻造的 `rew.equip.leaf_cloak`（`boss_shield_plus_one: 1`）并进入 Boss 战
- **WHEN** 战斗初始化并在第 1 题首次答错
- **THEN** `BossBattleFsm` 激活并消耗 1 格护盾叶子无伤吸收冲击（叠加技能上限仍恒为 1），心心不减少且儿童可继续破盾通关

#### Scenario: Boss 舞台依据 bossConfig.bossVisual 动态渲染而非硬编码松果大王
- **GIVEN** 测试夹具提供一个自定义 Boss 副本（`bossName: "风车数学精灵"`、`bossVisual.path: "assets/images/boss_windmill_sprite.webp"`）
- **WHEN** `GameModeStageFactory` 渲染 `BossBeamBattleStageCanvas`
- **THEN** 舞台优先通过 `PackArtworkView` 按传入 `bossVisual` 与 `packRootPath` 动态渲染 Boss 形象及名称，不再硬编码 `npc.pinecone_king`

### Requirement: 双轨音频闪避状态机（AudioDucking）与温和交互 SFX 钩子
离线音频层 SHALL 扩展 `AudioVoiceService` 支持温和短音效触发钩子（`SfxCue`：点击、答对、温和重试、提示、舞台推进、射线破盾、通关庆祝）与纯 Dart 可单测的 `AudioDuckingController`：人声朗读启动时自动将 BGM 目标音量闪避至 `25%`（`0.25`），朗读完成或停止后平滑恢复至 `100%`（`1.0`），并尊重 `bgmEnabled`/`sfxEnabled` 静音配置。

#### Scenario: 人声播报自动触发 BGM 闪避至 25% 并在播完平滑恢复
- **GIVEN** `AudioDuckingController` 启用 BGM 且初始目标音量为 `1.0`
- **WHEN** `AudioVoiceService.speak` 开始播报题干并在播完或调用 `stop()` 后结束
- **THEN** 播报期间状态机立即切入闪避态并将 BGM 音量调整为 `0.25`，结束后恢复为 `1.0`；若 `bgmEnabled == false` 则音量恒为 `0.0`

#### Scenario: 缺失本地 SFX 音频文件时静默安全降级不阻塞交互
- **GIVEN** 答题触发 `SfxCue.correct` 或 `SfxCue.beamHit`，但内容包尚未打包对应 SFX 文件
- **WHEN** 调用 `AudioVoiceService.playSfx`
- **THEN** 服务记录触发并安全降级无异常，绝不阻塞答题按钮或打断正在进行的语音朗读

### Requirement: 本地规则型自适应导演基础版（AdaptiveDirector）
纯 Dart 领域层 SHALL 实现 100% 离线确定性规则引擎 `AdaptiveDirector`（严禁接入联网自由聊天 LLM）：当儿童在同一道题连续答错 2 次且尚未查看 L1 提示时，主动弹出伙伴温和启发邀请气泡（若错因关联了 `recommended_material_id` 则附带快捷回看导学卡选项），帮助低龄儿童无压力脱困。

#### Scenario: 同一题连续答错 2 次自动弹出伙伴 L1 温和启发邀请
- **GIVEN** 儿童在某道含 `hint_ladder` 的题目上尚未点开任何提示
- **WHEN** 连续 2 次提交错误答案
- **THEN** `AdaptiveDirector` 产出 `inviteL1Hint` 动作，界面弹出伙伴鼓励邀请气泡，儿童点击一键即可展开免费 L1 方向提示

#### Scenario: 单次答错或已解锁提示后不重复弹窗打扰
- **GIVEN** 儿童仅答错 1 次，或已通过提示按钮展开过 L1 提示
- **WHEN** `AdaptiveDirector` 评估当前答题状态
- **THEN** 返回静默无打扰指令，保持儿童答题专注度
