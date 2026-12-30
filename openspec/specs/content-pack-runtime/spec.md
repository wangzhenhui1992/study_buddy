# content-pack-runtime Specification

## Purpose

定义声明式内容包从 `content/packs/` 到 Flutter 离线资产目录的确定性同步流程，以及运行时 `PackRepository` 对全部 9 份内容包 JSON 的解析、只读跨文件索引与儿童安全防线，保证引擎源码与学科内容彻底分离。

## Requirements

### Requirement: 确定性内容包资产同步与漂移校验
仓库 SHALL 提供离线同步脚本 `scripts/sync-starter-pack.mjs`，先调用 `tools/content-kit` 校验 `content/packs/sh-2026-g1s1-starter/`，通过后将全部声明 JSON 与包内静态资源确定性同步到 `app/assets/packs/sh-2026-g1s1-starter/`。脚本 MUST 支持 `--check` 校验模式，若源包与目标资产目录存在文件增删或字节差异则返回非零退出码。

#### Scenario: 合法启航内容包确定性同步并零漂移通过
- **GIVEN** `content/packs/sh-2026-g1s1-starter/` 通过 `content-kit validate` 全部校验
- **WHEN** 依次执行 `node scripts/sync-starter-pack.mjs` 与 `node scripts/sync-starter-pack.mjs --check`
- **THEN** 同步脚本退出码为 `0`，目标资产目录与源目录全部 9 份 JSON 字节级一致，且 `--check` 返回退出码 `0`

#### Scenario: 内容包资产发生人为漂移时校验模式阻断
- **GIVEN** `app/assets/packs/sh-2026-g1s1-starter/` 内任意 JSON 被手动篡改或缺少文件
- **WHEN** 执行 `node scripts/sync-starter-pack.mjs --check`
- **THEN** 脚本返回非零退出码并明确输出漂移的文件路径，防止源码资产与权威内容库脱节

### Requirement: 运行时全 9 文件内容包解析与只读索引
`PackRepository` SHALL 按 `pack.manifest.json` 的 `files` 清单离线加载并强类型解析全部 9 份内容 JSON（严格对齐 `content-spec/schemas/` 中全部 10 份 Schema），构建按 ID 快速查询的只读内存索引（unit、kp、material、question、dungeon、video、companion、reward、island、story、forge、shop）并登记至 `installed_packs`。应用源码 MUST 零硬编码题目、剧情或养成条目。

#### Scenario: 运行时完整解析内置启航包全部 9 份 JSON 并构建索引
- **GIVEN** `app/assets/packs/sh-2026-g1s1-starter/` 包含清单及全部 8 类数据文件
- **WHEN** `PackRepository.loadBuiltinPack()` 在完全断网环境下执行
- **THEN** 成功返回强类型 `LoadedContentPack`，索引包含 4 个单元、5 个知识点、2 份导学资料、8 道题目、4 个副本、1 个微课分镜、3 只伙伴、19 项奖励、1 座岛屿、4 章剧情及完整铁匠铺与商城目录

#### Scenario: 按副本与剧情 ID 跨文件解析关联实体
- **GIVEN** `LoadedContentPack` 已完成初始化索引
- **WHEN** 引擎按 `dng.g1s1.math.u01_forest_bridge` 查询其题目列表、战前剧情 `sty.g1s1.forest_bridge_pre` 与掉落奖励详情
- **THEN** 索引准确解析出全部 3 道题目、战前剧情节点树及对应 `craft_material`/徽章/零食元数据

### Requirement: 运行时儿童安全零外链与反商业化防线
`PackRepository` 在解析任意内容包数据时 SHALL 执行运行时安全守卫：递归拦截任何含 `http://`、`https://` 或 `www.` 的字符串，拦截任何含 `..` 路径穿越或非 `assets/` 开头的资源路径，并对 `shop_forge` 强制校验所有配方 `guaranteed_success == true` 且商城 `anti_monetization_declaration` 全为 `true`、货币仅为 `stardust`。任意违规 MUST 抛出 `PackSecurityException` 并中止加载。

#### Scenario: 含外部链接或路径穿越的篡改包在运行时被阻断
- **GIVEN** 测试夹具将某剧情台词改为含 `https://bad.example` 或将插画路径改为 `assets/../leak.webp`
- **WHEN** 调用 `PackRepository` 解析该测试内容包
- **THEN** 抛出 `PackSecurityException` 且拒绝将违规数据注入内存索引

#### Scenario: 反儿童安全经济配置在运行时被阻断
- **GIVEN** 测试夹具将某铁匠铺配方改为 `guaranteed_success: false` 或将商城货币改为 `cny`
- **WHEN** 调用 `PackRepository` 解析该测试内容包
- **THEN** 抛出 `PackSecurityException` 并明确定位违规字段，守住零失败焦虑与零氪金底线
