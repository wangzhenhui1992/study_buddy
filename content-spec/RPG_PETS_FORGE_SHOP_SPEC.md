# 儿童安全离线 RPG 养成、宠物进化、铁匠铺与星光商城标准（RPG Pets, Forge & Shop Spec v1.0）

本规范与 `schemas/gamification-catalog.schema.json`（宠物进化/技能/装备槽位/锻造材料扩展）、`schemas/dungeon.schema.json`（`rewards.material_drops` 扩展）及 `schemas/shop-forge.schema.json` 一一对应。

核心目标：**把传统 RPG 中最让孩子着迷的“养宠物进化 + 收集材料敲锤锻造 + 逛小店换装备装扮树屋”完整引入离线学习系统，同时用 Schema 与校验器双重硬锁彻底清除商业化氪金、随机盲盒与强化失败焦虑。**

---

## 1. 儿童安全离线 RPG 六大铁律（Hard Invariants）

1. **零真钱与零充值**：游戏内唯一通用代币是纯学习行为产出的**星尘（`stardust`）**；Schema 中 `shop.items[].currency` 硬编码 `const: "stardust"`，且 `anti_monetization_declaration` 强制 `no_real_money: true`。
2. **零盲盒与零抽卡概率**：商城每件商品必须一对一指向确定的 `reward_id` 与 `quantity`，严禁随机抽奖箱、扭蛋或保底概率表（`no_gacha_or_lootbox: true`）。
3. **零广告解锁**：禁止任何“看广告领双倍/免费复活/解锁商品”设计（`no_ads_unlock: true`）。
4. **100% 成功无焦虑锻造**：铁匠铺所有 `craft`/`upgrade`/`synthesize` 配方强制 `guaranteed_success: true`，且 `additionalProperties: false` 机械禁止任何失败率或爆装惩罚字段。
5. **宠物只成长不惩罚**：宠物按累计亲密度 `min_bond_points` 正向 3 阶段进化，绝不因断签挨饿、生病、掉好感或退化。
6. **零装备 100% 公平通关**：装备与宠物技能仅提供温和的学习体验辅助，**孩子不穿任何装备也能 3 星通关全部学科关卡与 Boss 战**。

---

## 2. 3 阶段进化宠物与宠物专属技能（`gamification-catalog.schema.json#companions[]`）

### 2.1 正向 3 阶段进化（`evolution_stages[]`）

每只宠物可声明 1–3 个成长形态（幼年期 → 成长体 → 星光觉醒体）：
- `stage`：`1` | `2` | `3`，必须严格递增；
- `min_bond_points`：解锁所需累计亲密度（整数 `>= 0`），必须严格递增（由 `content-kit` 校验 `COMPANION_EVOLUTION_ORDER`），推荐参考节奏：
  - Stage 1（幼年期）：`0` 亲密度（领养即拥有）
  - Stage 2（成长体）：`100` 亲密度（约坚持学习 5–7 天喂食与互动解锁）
  - Stage 3（星光觉醒体）：`300` 亲密度（约 3–4 周长期陪伴解锁）
- `visual`（`MediaRef`）：各阶段专属绘本立绘本地相对路径。

### 2.2 宠物专属学习辅助技能（`pet_skill`）

每只宠物可配置 1 个温和且有明确学习帮助的专属技能（`skill_code`）：

| `skill_code` | 技能定位 | 实际学习辅助作用 |
|---|---|---|
| `material_drop_boost` | 寻宝好帮手（如小狐狸米粒） | 副本通关后材料掉落数量取上限或额外 +1，鼓励持续闯关 |
| `free_l1_hint` | 思路小导师（如小猫头鹰墨墨） | 每场副本额外赠送 1 次免费 L1 方向启发提示 |
| `slow_voice_echo` | 慢速清晰回声（如小海豚泡泡） | 英语听辨与题干语音支持更舒缓的慢速重点复读 |
| `boss_shield_plus_one` | 安心护盾伙伴 | 单元 Boss 战额外提供 1 格容错护盾，降低低龄儿童紧张感 |

### 2.3 宠物专属装备与互动反应

- `allowed_gear_slot`：固定为 `"pet_gear"`，允许穿戴宠物围巾、小眼镜、海贝挂饰等专属宠物装备。
- `pet_interactions`：声明 `pet_tap`、`feed_snack`、`equip_gear` 三种树屋互动 `VoiceScript`。

---

## 3. 5 大装备槽位、锻造材料与温和学习增益

### 3.1 新增物品分类（`rewards[].category`）与命名规范

在保留 `outfit`、`pet_snack`、`room_decor`、`badge`、`title`、`skill` 全部 6 种 v1.0 分类的基础上，向后兼容新增 2 种 RPG 核心分类：
- `equipment`（可穿戴并可升星至 Lv.5 的角色/宠物装备），命名推荐 `rew.equip.<slug>`；
- `craft_material`（副本掉落与铁匠铺合成使用的基础/高阶锻造材料），命名推荐 `rew.mat.<slug>`。

### 3.2 5 大装备槽位（`EquipmentSlot`）与品质（`Rarity`）

| 槽位 `slot` | 中文名称 | 归属 | 典型物品示例 |
|---|---|---|---|
| `head` | 头饰 | 小冒险家 | 星星探索头箍、森林花环帽 |
| `cloak` | 披风 | 小冒险家 | 绿叶披风、星尘暖暖斗篷 |
| `weapon_tool` | 学习魔杖/工具 | 小冒险家 | 星光计算魔杖、彩虹点读笔 |
| `backpack` | 探索书包 | 小冒险家 | 松果探索书包、云朵小书包 |
| `pet_gear` | 宠物专属装备 | 宠物伙伴 | 米粒绿叶围巾、墨墨星光小镜框 |

品质 `rarity` 分 3 档：`common`（常见）| `rare`（稀有）| `epic`（星光典藏）；最高升星上限 `max_upgrade_level` 为 `1..5`。

### 3.3 温和学习辅助增益（`stat_bonuses[]`）与公平上限

| `code` | 含义 | 推荐单件数值上限 | 防数值崩坏说明 |
|---|---|---|---|
| `free_l1_hint` | 每次副本额外免费 L1 方向提示次数 | `1`（整数） | 仅启发方向，绝不泄底 |
| `boss_shield_plus_one` | Boss 战额外容错护盾格数 | `1`（整数） | 仅增强容错心态，不影响答题准确率要求 |
| `mistake_xp_boost` | 错题迷雾副本经验加成比例 | `0.10 – 0.25`（+10%~25%） | 鼓励孩子主动复习错题 |
| `stardust_bonus` | 副本星尘产出加成比例 | `0.10 – 0.25`（硬上限 `<= 0.25`） | 防止星尘快速膨胀 |
| `companion_bond_boost` | 喂食与剧情亲密度加成比例 | `0.10 – 0.25`（+10%~25%） | 加快宠物成长陪伴感 |
| `combo_sparkle_visual` | 连对时的专属星星视觉特效等级 | `1 – 3`（整数） | 纯视觉喜悦感，零数值压力 |

### 3.4 副本锻造材料掉落（`dungeon.schema.json#rewards.material_drops`）

副本可通过可选数组 `rewards.material_drops[]`（`reward_id`、`min_qty`、`max_qty`）声明通关后固定区间掉落的锻造材料：
- `reward_id` **必须**指向 `gamification-catalog` 中 `category === "craft_material"` 的实体；
- 必须满足 `1 <= min_qty <= max_qty`，确保每次认真通关都有稳定可见的材料收获。

---

## 4. 100% 成功无焦虑铁匠铺（`shop-forge.schema.json#forge`）

以拟人化伙伴「**叮当熊铁匠**」主持星光铁匠铺，孩子集齐副本掉落材料后，伴随 `hammer_taps`（2–5 拍）清脆木琴敲击节奏即可 **100% 必定成功** 打造出新装备或提升星级。

### 4.1 命名规范与 3 种工坊配方（`recipe_type`）

- 配方 ID（`RecipeId`）：`^rec\.[a-z0-9]+(\.[a-z0-9_-]+){1,5}$`（如 `rec.g1s1.craft_star_calc_wand`）。

| `recipe_type` | 模式 | 校验器硬约束 |
|---|---|---|
| `craft` | 锻造新装备 / 宠物装备 / 树屋摆件 | `guaranteed_success === true`；所有 `ingredients[].reward_id` 与 `output.reward_id` 闭环存在 |
| `upgrade` | 已有装备升星（Lv.2 → Lv.5） | `guaranteed_success === true`；`output.reward_id` 必须为 `category === "equipment"`；`output.target_level` 必填且 `2 <= target_level <= max_upgrade_level` |
| `synthesize` | 基础材料合成为高阶材料（如 3 橡果木片 + 1 星辰矿石 → 1 星光橡木） | `guaranteed_success === true`；原料与产出闭环存在 |

---

## 5. 零真钱、零盲盒星光冒险商城（`shop-forge.schema.json#shop`）

以拟人化掌柜「**松鼠阿栗**」经营星光冒险商城，所有商品均用学习攒下的纯本地**星尘（`stardust`）**明码标价兑换。

### 5.1 命名规范、4 大货架与离线每日轮换

- 商品 ID（`ShopItemId`）：`^shp\.[a-z0-9]+(\.[a-z0-9_-]+){1,5}$`（如 `shp.g1s1.honey_pinecone`）。
- **4 大货架（`shelf`）**：
  1. `pet_supplies`（伙伴零食与陪伴补给，参考定价 `15–25 星尘`）
  2. `equipment_cosmetics`（冒险家装扮与实用装备，参考定价 `80–150 星尘`）
  3. `forge_blueprints`（补充锻造材料与工坊补给包，参考定价 `25–50 星尘`）
  4. `treehouse_decor`（秘密树屋灯笼、地球仪、地毯与窗景，参考定价 `100–300 星尘`）
- **纯离线本地日期确定性轮换特惠池（`daily_rotation_pool[]`）**：
  - 仅允许引用本商城 `items[]` 中已存在的 `shop_item_id`（否则校验器报 `DANGLING_REFERENCE`）；
  - 温和折扣 `discount_pct` 限制在 `0–50`（整数百分比）；
  - 运行时仅按设备本地日期 `YYYY-MM-DD` 做确定性哈希抽取当日特惠货架，零联网请求、零倒计时焦虑逼单。

### 5.2 数值节奏参考（衔接 `docs/GAME_DESIGN_AND_PRODUCTION.md`）

| 行为周期 | 自然产出参考 | 可达成的 RPG 里程碑 |
|---|---|---|
| **首日（15 分钟）** | `60–90 星尘` + `3–5 橡果木片` + `2–3 星辰矿石` | 立刻在商店买 1–2 份零食喂宠，并在叮当熊铁匠铺亲手敲出第一件装备（如绿叶披风或星光计算魔杖） |
| **第 3–5 天** | 累计 `250–400 星尘` + 丰富材料 | 合成高阶材料将主武器升到 Lv.2、给树屋添置 1–2 件新摆件、宠物进入 Stage 2 进化 |
| **第 2–4 周** | 持续打卡与跨学科副本 | 集齐 5 大槽位全套装备与树屋主题，宠物迎来 Stage 3 星光觉醒 |

---

## 6. 关联文档

- 目录结构、ID 总表与 CLI 校验命令：[README.md](README.md)
- 星光群岛世界观、剧情剧场与 5 大轻游戏外壳：[STORY_AND_GAME_MODE_SPEC.md](STORY_AND_GAME_MODE_SPEC.md)
- 游戏核心循环与数值平衡总表：[../docs/GAME_DESIGN_AND_PRODUCTION.md](../docs/GAME_DESIGN_AND_PRODUCTION.md)
