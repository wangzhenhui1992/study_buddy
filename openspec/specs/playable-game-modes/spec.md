# playable-game-modes Specification

## Purpose

为 Study Buddy 定义将 11 种互动题型包装为真正好玩儿童轻游戏的声明式玩法外壳标准（扩展 `content-spec/schemas/dungeon.schema.json` 与 `gamification-catalog.schema.json`），覆盖 5 大可玩游戏外壳、岛屿迷雾地图节点与可互动秘密树屋槽位，确保“同一套题库驱动多种好玩小游戏”且引擎与内容完全解耦。

## Requirements

### Requirement: 5 大轻游戏副本外壳声明契约（Game Mode Wrappers）
`content-spec/schemas/dungeon.schema.json` SHALL 向后兼容支持可选的 `game_mode` 配置对象，声明当前副本采用的可玩游戏外壳类型：
- `bridge_builder`（魔法修桥：答对铺板过桥，兼容单选/判断/填空/连线/排序）
- `magic_kitchen`（魔法厨房：选对材料煮出宠物点心，兼容填空/单选/多选/判断/分类/分步）
- `bubble_sorting`（泡泡/传送带分拣：拖放与听音点破泡泡，兼容分类/连线/听音选图/跟读/判断）
- `boss_beam_battle`（回合制搞笑 Boss 战：蓄力星光射线破盾，兼容全部题型且强制用于 Boss 战）
- `treasure_hunt`（星空寻宝：绘本场景找点与解谜开箱，兼容看图点选/单选/判断/连线/听音选图）

#### Scenario: 学科副本绑定魔法修桥与综合素养副本绑定泡泡分拣
- **GIVEN** `dng.g1s1.math.u01_forest_bridge` 配置 `game_mode.kind: "bridge_builder"`，`dng.g1s1.literacy.u01_green_island` 配置 `game_mode.kind: "bubble_sorting"`
- **WHEN** 通过 `dungeon.schema.json` 与 `content-kit validate` 校验
- **THEN** 副本配置合法通过，且其中引用的全部题目 `gameplay_type` 均在该外壳兼容列表内

#### Scenario: 旧版未填写 `game_mode` 的 v1.0 副本保持向后兼容
- **GIVEN** 一个已有的 v1.0 副本 JSON 未声明 `game_mode` 字段
- **WHEN** 通过升级后的 `dungeon.schema.json` 校验
- **THEN** 校验依然通过（引擎自动回退到默认标准闯关表现），零破坏性变更

### Requirement: 岛屿迷雾地图节点与剧情触发绑定
`content-spec/schemas/dungeon.schema.json` SHALL 支持可选的 `map_node`（含 `island_id`、地图百分比坐标 `x_pct`/`y_pct`、`fog_radius_pct`、节点图标与前置连线）及 `story_triggers`（`before_story_id`、`victory_story_id`），使副本能够直接渲染在 2D 绘本岛屿地图上并在通关后驱散迷雾、触发剧情剧场。

#### Scenario: 副本声明地图坐标与前后剧情触发器
- **GIVEN** 副本配置 `map_node`（`x_pct: 28, y_pct: 55`）与 `story_triggers.before_story_id`
- **WHEN** 运行 `content-kit validate`
- **THEN** 坐标范围（`0–100`）合法且所引用的 `island_id`、`story_id` 全部可在内容包内闭环解析

### Requirement: 可互动秘密树屋槽位与伙伴响应契约
`content-spec/schemas/gamification-catalog.schema.json` SHALL 支持声明树屋可摆放槽位（`treehouse_slots`，如墙面灯笼、书桌摆件、窗外风景、地毯）及伙伴互动反应脚本（`pet_interactions`：摸头 `pet_tap`、喂食 `feed_snack`、换装 `equip_gear` 的动画表情与慢速语音台词），保证低龄孩子在树屋点击伙伴与摆件获得即时有声正向陪伴反馈。

#### Scenario: 树屋摆件与伙伴摸头/喂食互动配置合法
- **GIVEN** 养成目录中为「小狐狸米粒」配置 `pet_interactions` 与树屋灯笼摆件的 `treehouse_slot`
- **WHEN** 通过 `gamification-catalog.schema.json` 校验
- **THEN** 所有互动台词具备儿童友好 `voice_script` 且零外部 URL
