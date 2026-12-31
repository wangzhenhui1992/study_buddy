# starlight-forge-and-shop Spec Delta

## MODIFIED Requirements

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
