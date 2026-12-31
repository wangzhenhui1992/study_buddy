# treehouse-pets-equipment Specification

## Purpose

定义秘密树屋（`/treehouse`）的深度离线 RPG 养成系统，完整涵盖 3 阶段正向进化宠物喂养与伙伴切换、亲密度伙伴小剧场触发、5 大角色/宠物装备槽位与装扮换装、纯 Dart 全局上限增益计算器（`EquipmentBonusCalculator`）与副本/Boss 真实联动，以及树屋 4 槽位摆件装饰、徽章墙与成长画册。

## ADDED Requirements

### Requirement: 宠物喂食、正向 3 阶段进化欢庆与伙伴切换领养
树屋页 SHALL 支持消耗背包 `pet_snack` 喂食当前伙伴（对齐 `content-spec/schemas/gamification-catalog.schema.json`），最爱零食增加更多亲密度并受 `companion_bond_boost` 加成，同步播放 `pet_interactions.feed_snack` 语音动效；累计 `bond_points` 达 `evolution_stages[].min_bond_points` 时自动正向进化并弹欢庆弹窗，绝不饿死或降级；同时支持免费领养与切换包内 `starter_available: true` 伙伴。

#### Scenario: 喂食蜂蜜松果触发小狐狸米粒 2 阶段进化欢庆并持久化
- **GIVEN** 活跃伙伴 `cmp.mili_fox` 当前 `bond_points = 80`（阶段 1）且背包有 1 份 `rew.pet_snack.honey_pinecone`
- **WHEN** 儿童在树屋点击喂食蜂蜜松果（`favorite_snacks` 基础 `+25` 亲密度）并随后重启应用
- **THEN** 事务原子扣减 1 份零食并将亲密度升至 `105`、进化为阶段 2（「森林小侦探米粒」），播报 `pet_interactions.feed_snack` 语音并弹出进化欢庆弹窗，重启后新阶段与背包余量完整保留

#### Scenario: 免费领养与切换初始伙伴并刷新专属技能
- **GIVEN** 角色初始领养 `cmp.mili_fox`，`starter-catalog.json` 另声明 `cmp.momo_owl` 与 `cmp.paopao_dolphin`
- **WHEN** 儿童在树屋伙伴面板免费领养并切换活跃伙伴为 `cmp.momo_owl`
- **THEN** 本地写入 `companion_states` 并更新 `profile.active_companion_id`，活跃宠物技能立即切换为 `free_l1_hint`（「猫头鹰小线索」），无需任何星尘或付费

#### Scenario: 亲密度达标解锁并触发伙伴专属树屋小剧场
- **GIVEN** `cmp.mili_fox` 亲密度达到伙伴小剧场门槛（`>= 50`）且 `sty.g1s1.mili_bond_story` 尚未完成
- **WHEN** 儿童点击树屋亮起的伙伴小剧场邀请按钮并走完分支对话
- **THEN** 顺利播放 `sty.g1s1.mili_bond_story`（对齐 `content-spec/schemas/story-chapter.schema.json`）并收藏第 3 页绘本 `pg.g1s1.mili_treehouse_tea` 至树屋画廊

### Requirement: 5 槽位角色与宠物装备换装及立绘实时呈现
树屋页 SHALL 支持角色 4 大装备槽位（`head`/`cloak`/`weapon_tool`/`backpack`）、`outfit` 装扮与活跃宠物专属槽位（`pet_gear`）的穿戴、同槽位替换与卸下（对齐 `gamification-catalog.schema.json#rewards[].equipment_config`）。角色槽位持久化在 `inventory_items.equipped_slot`，宠物槽位持久化在 `companion_states.equipped_pet_gear_id`，穿戴 `pet_gear` 播报 `pet_interactions.equip_gear`，且自绘立绘实时呈现穿戴视觉。

#### Scenario: 穿戴 5 槽位装备与宠物围巾实时更新立绘并跨重启保留
- **GIVEN** 背包已拥有 `rew.equip.star_headband`（`head`）、`rew.equip.star_calc_wand`（`weapon_tool`）与 `rew.equip.mili_leaf_scarf`（`pet_gear`）
- **WHEN** 儿童依次穿戴上述装备，随后杀进程重启应用进入树屋与岛屿地图
- **THEN** 穿戴围巾时播报 `cmp.mili_fox.pet_interactions.equip_gear` 语音，角色与伙伴自绘立绘实时显示头箍、魔杖与绿叶围巾，重启后全部槽位穿戴状态完整恢复

#### Scenario: 同槽位更换新装备原子卸载旧装备
- **GIVEN** 角色已在 `head` 槽位穿戴一件头饰装备，且背包拥有另一件 `head` 槽位装备
- **WHEN** 儿童点击穿戴第二件 `head` 装备
- **THEN** 本地事务原子清空旧装备的 `equipped_slot` 并将新装备绑定至 `head`，任何时刻同一槽位最多仅有 1 件生效装备

### Requirement: 全局上限装备增益计算器（EquipmentBonusCalculator）与副本真实联动
纯 Dart 领域层 SHALL 实现 `EquipmentBonusCalculator` 汇总已穿戴 5 槽位装备 `stat_bonuses`、升星微增与活跃伙伴 `pet_skill`，严格强制全局硬上限：`free_l1_hint <= 1`、`boss_shield_plus_one <= 1`、`mistake_xp_boost <= 0.25`、`stardust_bonus <= 0.25`、`companion_bond_boost <= 0.25`、`combo_sparkle_visual <= 3`。增益 MUST 真实生效于副本结算与 Boss 战，且零装备始终可 3 星公平通关。

#### Scenario: 叠加多件高星装备与技能时严格执行全局增益上限
- **GIVEN** 测试同时穿戴带 `free_l1_hint`、`boss_shield_plus_one`、`stardust_bonus: 0.25`、`mistake_xp_boost: 0.25` 的 5 级装备并携带 `cmp.momo_owl` 与 `rew.skill.leaf_shield`
- **WHEN** `EquipmentBonusCalculator.compute` 汇总生效增益
- **THEN** 结果严格钳位为 `freeL1Hint == 1`、`bossShieldPlusOne == 1`、`stardustBonus <= 0.25`、`mistakeXpBoost <= 0.25`、`companionBondBoost <= 0.25` 与 `comboSparkleVisual <= 3`

#### Scenario: 穿戴星光计算魔杖、松果书包与星星头箍真实联动副本与错题结算
- **GIVEN** 角色穿戴 `rew.equip.star_calc_wand`（`free_l1_hint: 1`）、`rew.equip.pinecone_pack`（`stardust_bonus: 0.1`）与 `rew.equip.star_headband`（`mistake_xp_boost: 0.15`）
- **WHEN** 通关基础星尘 `20` 的副本或错题迷雾副本，并在首次请求 L1 提示时触发免费守护
- **THEN** 本关结算星尘按 `10%` 加成提升为 `22`，错题副本经验按 `15%` 提升，首次 L1 提示不扣星且掌握度保留系数保持 `1.0`

### Requirement: 树屋 4 槽位摆件装扮、徽章墙与成长画册
树屋页 SHALL 支持按 `treehouse_slot`（`wall_lantern`/`desk_prop`/`window_view`/`floor_rug`）摆放与收起已拥有的 `room_decor` 摆件并在自绘树屋画布实时绘制，同时提供徽章墙（展示全部包内 `badge` 的已解锁/未解锁状态）与成长画册（整合已收藏 `storybook_page` 与里程碑成长记录），全部交互热区 MUST >= `56dp`。

#### Scenario: 摆放森林星光灯笼与橡果地球仪在树屋画布直观呈现并持久化
- **GIVEN** 背包已拥有 `rew.room_decor.star_lantern`（`wall_lantern`）与 `rew.room_decor.acorn_desk_globe`（`desk_prop`）
- **WHEN** 儿童在树屋装扮页将两件摆件放入对应槽位并重启应用
- **THEN** `TreehouseBackdropPainter` 立即渲染挂壁星光灯笼与书桌地球仪，重启后摆件布局完整保留；切换到徽章墙与绘本页可离线重听所有收藏绘本朗读
