# rpg-pets-forge-shop Specification

## Purpose

为 Study Buddy 定义儿童安全、100% 离线、零氪金零焦虑的 RPG 养成与经济标准（扩展 `content-spec/schemas/gamification-catalog.schema.json`、`dungeon.schema.json` 并新增 `shop-forge.schema.json`），涵盖 3 阶段进化宠物与宠物技能、5 大角色/宠物装备槽位、100% 成功敲锤铁匠铺（锻造/升星/合成）以及纯学习星尘明码标价的星光冒险商城。

## Requirements

### Requirement: 3 阶段进化宠物与宠物专属装备/技能契约
`content-spec/schemas/gamification-catalog.schema.json` SHALL 支持为每只宠物（`companions[]`）声明：
- 3 阶段正向进化路径（`evolution_stages[]`：幼年期 → 成长体 → 星光觉醒体，按累计亲密度 `min_bond_points` 自然解锁，绝不因断签降级或饥饿扣分）；
- 宠物专属学习辅助技能（`pet_skill`：`material_drop_boost` | `free_l1_hint` | `slow_voice_echo` | `boss_shield_plus_one`）；
- 可穿戴的宠物专属装备槽位（`allowed_gear_slot: "pet_gear"`）。

#### Scenario: 宠物配置 3 阶段进化与专属学习辅助技能
- **GIVEN** `starter-catalog.json` 中的「小狐狸米粒」配置 3 个按 `min_bond_points` 递增的进化阶段与 `pet_skill`
- **WHEN** 通过 `gamification-catalog.schema.json` 与 `content-kit validate` 校验
- **THEN** 进化阶段门槛严格递增、插画路径均为本地相对路径且全部校验通过

### Requirement: 5 大装备槽位、锻造材料与温和学习增益契约
`content-spec/schemas/gamification-catalog.schema.json` SHALL 支持 `category` 包含 `"equipment"` 与 `"craft_material"`，并允许装备声明 `equipment_config`（5 大槽位 `head`/`cloak`/`weapon_tool`/`backpack`/`pet_gear`、品质 `common`/`rare`/`epic`、最高 5 级强化与非破坏公平的温和学习辅助增益）；同时 `dungeon.schema.json` SHALL 支持 `rewards.material_drops[]` 声明副本掉落的锻造材料与数量区间。

#### Scenario: 装备声明槽位、最高 5 级强化与温和学习增益
- **GIVEN** 养成目录新增「星光计算魔杖」（`slot: "weapon_tool"`, `rarity: "rare"`, `max_upgrade_level: 5`）、「米粒绿叶围巾」（`slot: "pet_gear"`）与锻造材料「橡果木片」（`category: "craft_material"`）
- **WHEN** 通过 Schema 与引用校验
- **THEN** 装备与副本材料掉落全部闭环校验通过

### Requirement: 100% 成功无焦虑铁匠铺配方契约（Starlight Forge）
`content-spec/schemas/shop-forge.schema.json` SHALL 定义铁匠铺（`forge`）声明式配置，包括拟人化铁匠 NPC（含语音问候与敲锤动画拍数 `hammer_taps`）以及配方数组 `recipes[]`：
- 支持 3 种工坊模式 `recipe_type`：`craft`（锻造新装备/宠物装备/树屋摆件）、`upgrade`（已有装备升星 Lv.1→Lv.5）、`synthesize`（基础材料合成为高阶材料）；
- 每条配方 MUST 声明 `guaranteed_success: true`（严禁强化失败、爆装销毁或概率惩罚）；
- 消耗仅允许本地学习掉落的 `ingredients[]`（`reward_id` + `quantity`）与可选 `stardust_cost`（纯学习币）。

#### Scenario: 叮当熊铁匠铺锻造、升星与材料合成配方合法通过
- **GIVEN** `shop_forge/g1s1-starter-shop-forge.json` 定义 1 条 `craft` 配方（橡果木片+星辰矿石+星尘打造星光计算魔杖）、1 条 `upgrade` 配方与 1 条 `synthesize` 配方，均设 `guaranteed_success: true`
- **WHEN** 运行 `content-kit validate`
- **THEN** 所有原料 ID 与产出 ID 在养成目录闭环存在且校验通过

#### Scenario: 企图配置强化失败率或爆装惩罚被 Schema 与校验器硬拦截
- **GIVEN** 某铁匠铺配方将 `guaranteed_success` 设为 `false` 或新增未允许的失败概率字段
- **WHEN** 运行 `content-kit validate`
- **THEN** 校验器返回非零退出码并阻断该反儿童心理安全配置

### Requirement: 零真钱、零盲盒的离线星光冒险商城契约（Starlight Shop）
`content-spec/schemas/shop-forge.schema.json` SHALL 定义星光冒险商城（`shop`）声明式配置，包括拟人化掌柜 NPC（语音台词）、4 大货架分区（`pet_supplies` | `equipment_cosmetics` | `forge_blueprints` | `treehouse_decor`）、固定明码标价商品 `items[]` 与纯离线本地日期确定性轮换特惠池 `daily_rotation_pool[]`：
- 货币字段 MUST 固定为 `currency: "stardust"`（纯学习行为产出）；
- MUST 显式声明 `anti_monetization_declaration`（`no_real_money: true`、`no_gacha_or_lootbox: true`、`no_ads_unlock: true`）；
- 每件商品必须明确指向单一确定的 `reward_id` 与数量 `quantity`（严禁随机抽奖箱）。

#### Scenario: 松鼠阿栗星光商城 4 大货架与每日轮换池通过离线校验
- **GIVEN** `shop_forge/g1s1-starter-shop-forge.json` 定义覆盖 4 大货架的明码星尘商品与本地轮换特惠池
- **WHEN** 运行 `content-kit validate`
- **THEN** 所有商品的 `reward_id` 闭环存在、价格为非负整数星尘且 `anti_monetization_declaration` 全为 `true`

#### Scenario: 商城包含真钱货币或随机盲盒配置被硬拦截
- **GIVEN** 某商城商品设置 `currency: "cny"` 或 `anti_monetization_declaration.no_gacha_or_lootbox: false`
- **WHEN** 运行 `content-kit validate`
- **THEN** 校验器返回非零退出码并明确标记商业化/暗黑经济违规
