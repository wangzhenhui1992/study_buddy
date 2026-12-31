# starlight-forge-and-shop Specification

## Purpose

定义叮当熊 100% 成功无焦虑星光铁匠铺（`/forge`）与松鼠阿栗纯星尘星光冒险商城（`/shop`）的纯 Dart 领域引擎与绘本平板交互体验，严格落地 `content-spec/schemas/shop-forge.schema.json` 与儿童安全零氪金零盲盒铁律。

## Requirements

### Requirement: 叮当熊 100% 成功星光铁匠铺领域引擎（ForgeEngine）
纯 Dart 领域层 SHALL 实现 `ForgeEngine`（对齐 `content-spec/schemas/shop-forge.schema.json#forge`），支持 `craft`（锻造装备/宠物装备/树屋摆件）、`upgrade`（已有装备 Lv.1→Lv.5 升星）与 `synthesize`（材料合成）三模式。运行时 MUST 强制检验 `guaranteed_success == true`（拒绝任何失败率或爆装），校验 `unlock_level`、原料余量、星尘余额与升星前置等级，并输出单事务原子扣料发货计划。

#### Scenario: 锻造星光计算魔杖并合成星光橡木后将魔杖 100% 升星至 Lv.2
- **GIVEN** 角色为 Lv.2 且持有 `stardust = 100`、`rew.mat.acorn_wood = 6`、`rew.mat.star_ore = 5`
- **WHEN** 依次执行 `rec.g1s1.craft_star_calc_wand`（`craft`）、`rec.g1s1.synth_starlight_oak`（`synthesize`）与 `rec.g1s1.upgrade_star_calc_wand_lv2`（`upgrade`）
- **THEN** 每次均 100% 成功，最终星尘余 `20`、橡果木片余 `0`、星辰矿石余 `0`、星光橡木余 `0`，背包持有 `rew.equip.star_calc_wand` 且 `upgrade_level == 2`

#### Scenario: 拦截非 guaranteed_success 配方及原料/星尘不足时零扣减
- **GIVEN** 构造一条 `guaranteed_success == false` 的非法测试配方，或合法配方但角色星尘/原料不足
- **WHEN** 调用 `ForgeEngine.evaluate` 或 `ForgeEngine.execute`
- **THEN** 非法配方抛出 `ForgeSafetyException` 被硬拦截；原料或星尘不足返回明确缺口原因且不扣除任何背包物品或星尘

### Requirement: 叮当熊铁匠铺敲锤星光互动工坊（/forge）
应用 SHALL 提供 `/forge` 绘本工坊页面，渲染自绘叮当熊铁匠立绘、`greeting_voice` 朗读按钮、背包锻造材料栏与三模式配方卡片（全部主按钮热区 >= `56dp`）。确认打造后进入按 `forge.hammer_taps` 拍数（如 3 拍）敲锤星光互动环节，敲满拍数后通过单次本地事务原子落库并展示 100% 成功欢庆卡片与快捷穿戴入口，事务异常时自动回滚并恢复按钮可点。

#### Scenario: 儿童敲击 3 下星光小锤 100% 锻造绿叶披风并跨重启保留
- **GIVEN** 角色拥有 `rew.mat.acorn_wood = 2` 与 `stardust = 30`，进入 `/forge` 并选中 `rec.g1s1.craft_leaf_cloak`
- **WHEN** 点击「开始敲锤」并依次点击大号星光锤按钮 3 次（匹配 `hammer_taps == 3`），随后重启应用
- **THEN** 每次敲击播放木琴音效与星光粒子，第 3 拍原子扣除 2 木片与 25 星尘并产出 `rew.equip.leaf_cloak`，重启后背包与星尘余额准确一致

### Requirement: 松鼠阿栗纯星尘星光商城引擎（StarlightShopEngine）
纯 Dart 领域层 SHALL 实现 `StarlightShopEngine`（对齐 `content-spec/schemas/shop-forge.schema.json#shop`），运行时 MUST 强制校验 `anti_monetization_declaration` 全为 `true` 且每件商品 `currency == "stardust"`（零真钱、零盲盒、零广告）。引擎支持本地日期 `YYYY-MM-DD` 纯离线确定性轮换特惠（折扣上限 `<= 50%`，原价 `> 0` 商品折后保底 `>= 1` 星尘）、ISO 周限购计数校验与原子购入。

#### Scenario: 纯离线本地日期确定性轮换特惠与折扣上限校验
- **GIVEN** `StarlightShopEngine` 加载 `g1s1-starter-shop-forge.json` 的 `daily_rotation_pool`（4 项特惠候选）
- **WHEN** 分别传入同一本地日期 `2026-12-30` 两次与跨天日期 `2026-12-31` 计算当日特惠价，并对原价 `1` 星尘享 `50%` 折扣及原价 `0` 星尘商品调用 `computeDiscountedPrice`
- **THEN** 同一日期两次结果 100% 一致、零联网依赖，所有特惠折扣不超过 `50%`，原价 `1` 星尘折后保底返回 `1` 星尘（原价 `0` 仍为 `0`），跨天自动确定性轮换

#### Scenario: 周限购计数持久化校验与防超买保护
- **GIVEN** 商品 `shp.g1s1.acorn_wood_bundle` 设定 `stock_limit_per_week = 3`，角色星尘充足
- **WHEN** 在同一周内连续购买 3 次后尝试第 4 次购买，并测试跨周后重新校验
- **THEN** 前 3 次均原子扣币并各入库 3 份 `rew.mat.acorn_wood`，第 4 次被拦截提示「本周已换完」且零扣币；进入下一周后限购自动刷新可再次兑换

#### Scenario: 企图加载非星尘货币或非合规声明商城数据被运行时硬拦截
- **GIVEN** 测试夹具将某商品设为 `currency: "cny"` 或 `anti_monetization_declaration.no_gacha_or_lootbox = false`
- **WHEN** `StarlightShopEngine` 验证并执行商品查询或购买
- **THEN** 引擎立即抛出 `ShopSafetyException` 阻断交易，绝不展示或执行非儿童安全交易

### Requirement: 星光冒险商城 4 大货架绘本界面（/shop）
应用 SHALL 提供 `/shop` 星光冒险商城页面，展示松鼠阿栗掌柜自绘立绘、`greeting_voice` 朗读、「纯学习星尘明码标价 · 零真钱零盲盒」标识、「今日星光特惠」区与 4 大货架分区（`pet_supplies`/`equipment_cosmetics`/`forge_blueprints`/`treehouse_decor`），严禁倒计时逼单或随机抽卡元素，全部操作按钮热区 MUST >= `56dp` 并以 `try/catch/finally` 保障原子购买体验。

#### Scenario: 在松鼠阿栗商城换购零食与树屋地球仪并在树屋立即可用
- **GIVEN** 角色持有 `stardust = 150` 并进入 `/shop`
- **WHEN** 在 `pet_supplies` 货架换购 `shp.g1s1.honey_pinecone` 并在 `treehouse_decor` 货架换购 `shp.g1s1.acorn_desk_globe`
- **THEN** 每次换购在单次本地事务中扣减对应星尘（特惠项按折后价）、增加库存并记录本周购买计数，跳转 `/treehouse` 后可立即喂食零食与摆放地球仪
