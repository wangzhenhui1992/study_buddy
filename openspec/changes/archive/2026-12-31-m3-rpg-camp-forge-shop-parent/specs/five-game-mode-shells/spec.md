# five-game-mode-shells Delta Specification

## MODIFIED Requirements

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
