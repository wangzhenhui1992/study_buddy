# content-pack-runtime Specification

## Purpose

定义声明式内容包从 `content/packs/` 到 Flutter 离线资产目录的确定性同步流程，以及运行时 `PackRepository` 对全部 9 份内容包 JSON 的解析、只读跨文件索引与儿童安全防线，保证引擎源码与学科内容彻底分离。

内容契约使用 `content-spec/schemas/` 中的 `pack-manifest.schema.json`、`curriculum-tree.schema.json`、`question-item.schema.json`、`learning-material.schema.json`、`dungeon.schema.json`、`video-lesson.schema.json`、`story-chapter.schema.json`、`gamification-catalog.schema.json`、`shop-forge.schema.json` 与 `common.schema.json`。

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
`PackRepository` SHALL 按 `pack.manifest.json` 离线强类型解析全部 9 份内容 JSON（对齐 `content-spec/schemas/` 全部 10 份 Schema），支持传入 `dependencyPacks` 解析跨包引用并完整校验微课时间轴/`pause_question_id`、导学卡引用与剧情 DAG 无环可达终局；`LoadedContentPack.merge` MUST 将内置包与全部外部 `.sbp` 包合并为统一只读索引，记录每个实体的所属 `packId` 与 `PackLocation` 以透明加载多来源本地图/音/视频，并拦截跨包实体 ID 冲突。

#### Scenario: 运行时完整解析内置启航包全部 9 份 JSON 并构建索引
- **GIVEN** `app/assets/packs/sh-2026-g1s1-starter/` 包含清单及全部 8 类数据文件
- **WHEN** `PackRepository.loadBuiltinPack()` 在完全断网环境下执行
- **THEN** 成功返回强类型 `LoadedContentPack`，索引包含 4 个单元、5 个知识点、2 份导学资料、8 道题目、4 个副本、1 个微课分镜、3 只伙伴、19 项奖励、1 座岛屿、4 章剧情及完整铁匠铺与商城目录

#### Scenario: 按副本与剧情 ID 跨文件解析关联实体
- **GIVEN** `LoadedContentPack` 已完成初始化索引
- **WHEN** 引擎按 `dng.g1s1.math.u01_forest_bridge` 查询其题目列表、战前剧情 `sty.g1s1.forest_bridge_pre` 与掉落奖励详情
- **THEN** 索引准确解析出全部 3 道题目、战前剧情节点树及对应 `craft_material`/徽章/零食元数据

#### Scenario: 合并内置包与外部 .sbp 包并按实体定位各自 PackLocation
- **GIVEN** 已加载内置启航包 `sh-2026-g1s1-starter` 与依赖启航包的外部 `.sbp` 扩展包 `sh-2026-g2s1-ext`（含新岛屿、新副本、新题目与新微课）
- **WHEN** 执行 `LoadedContentPack.merge(builtin, [external])` 并分别查询启航包微课与扩展包微课的资源定位
- **THEN** 合并索引完整聚合两个包的单元、题目、副本、微课、岛屿、铁匠铺与商城条目；查询各自实体时准确返回对应的 `PackLocation`（`builtinAsset` vs 本地目录/内存资产源）

#### Scenario: 拦截缺少前置依赖、剧情死循环、微课时间轴错乱或跨包 ID 冲突
- **GIVEN** 分别构造 4 个非法外部包：声明未安装 `dependencies`、剧情节点成环、微课 `scenes[].start_sec` 断裂、或与内置包冲突的重复 `dungeon_id`
- **WHEN** 调用 `PackParser.parseFromSource` 与 `LoadedContentPack.merge`
- **THEN** 4 类违规均抛出 `PackFormatException` 并明确定位出错实体或依赖包 ID，拒绝合并进运行时索引

### Requirement: 运行时儿童安全零外链与反商业化防线
`PackRepository` 与 `PackSecurityGuard` 在解析内置或外部内容包时 SHALL 执行完整儿童安全守卫：递归拦截 `http://`/`https://`/`www.`、商业引流诱导词及含 `..` 或非 `assets/` 的路径；校验 L1/L2 提示 `reveals_final_answer == false` 且文案不直接剧透答案；校验铁匠铺 `guaranteed_success == true` 且商城 `anti_monetization_declaration` 全为 `true`、货币仅为 `stardust`。任意违规 MUST 抛出 `PackSecurityException` 中止加载。

#### Scenario: 含外部链接或路径穿越的篡改包在运行时被阻断
- **GIVEN** 测试夹具将某剧情台词改为含 `https://bad.example`、含「立即充值」商业诱导词或将插画路径改为 `assets/../leak.webp`
- **WHEN** 调用 `PackRepository` 解析该测试内容包
- **THEN** 抛出 `PackSecurityException` 且拒绝将违规数据注入内存索引

#### Scenario: 反儿童安全经济配置在运行时被阻断
- **GIVEN** 测试夹具将某铁匠铺配方改为 `guaranteed_success: false` 或将商城货币改为 `cny`
- **WHEN** 调用 `PackRepository` 解析该测试内容包
- **THEN** 抛出 `PackSecurityException` 并明确定位违规字段，守住零失败焦虑与零氪金底线

#### Scenario: L1/L2 提示文本直接剧透答案在运行时被阻断
- **GIVEN** 测试夹具将某题目 L1 提示文本改为「正确答案就是 B」（即便 `reveals_final_answer` 标为 `false`）
- **WHEN** 调用 `PackRepository` 解析该测试内容包
- **THEN** 抛出 `PackSecurityException` 并定位违规提示层级，守住非剧透提示梯底线

### Requirement: 多岛屿切换与外部内容包儿童端即时可见
当合并后的 `LoadedContentPack` 包含 `>= 2` 座岛屿（例如导入 2 年级外部 `.sbp` 包新增岛屿）时，`IslandMapScreen` SHALL 自动展示 `>= 56dp` 热区的岛屿切换选择器；儿童切换岛屿后即时刷新对应岛屿背景、迷雾与副本节点且在 `1024×600` 与 `1280×800` 横屏零溢出；仅存在单座岛屿时界面保持简洁不显示冗余切换栏。

#### Scenario: 导入多岛屿外部包后在主岛自由切换岛屿并进入外部副本
- **GIVEN** 合并内容包包含 `isl.g1.acorn_forest` 与外部扩展包新增的 `isl.g2.windmill_valley`（含 1 个可玩副本节点）
- **WHEN** 儿童在 `1024×600` 横屏平板的主岛点击岛屿切换选择器切换至 `isl.g2.windmill_valley` 并点击新副本节点
- **THEN** 地图画布零溢出平滑切换为目标岛屿并呈现对应副本节点，点击节点可正常进入外部包副本游玩；卸载外部包后切换器自动收起并安全回落至启航岛屿
