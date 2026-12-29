# Tasks

## 1. 剧情、轻游戏与 RPG 经济标准文档及 Schema

- [x] 1.1 编写 `content-spec/STORY_AND_GAME_MODE_SPEC.md` 与 `content-spec/RPG_PETS_FORGE_SHOP_SPEC.md`，完整定义《星光群岛》5 岛世界观、分支对话剧场、5 大轻游戏外壳兼容矩阵、互动树屋、宠物 3 阶段进化与技能、5 大装备槽位、100% 成功铁匠铺与零真钱/零盲盒星光商城规范；验证：文档链接与命名规则对齐 `content-spec/README.md`。
- [x] 1.2 向后兼容扩展 `common.schema.json`、`pack-manifest.schema.json`、`dungeon.schema.json`、`gamification-catalog.schema.json` 并新增 `story-chapter.schema.json` 与 `shop-forge.schema.json`（总计 10 份 Draft 2020-12 Schema）；验证：`tools/content-kit` 的 `schema-validator.test.mjs` 更新覆盖 10 份 Schema 且全部通过。

## 2. 扩展 `tools/content-kit` 校验引擎

- [x] 2.1 更新 `tools/content-kit/src/schema-validator.mjs` 与 `validate-pack.mjs` 加载 10 份 Schema 及清单中的可选 `stories[]`、`shop_forge[]`，并新增 `tools/content-kit/src/story-checker.mjs` 实现分支对话图检查（入口节点、防死循环、终态可达、孤立节点告警）；验证：编写 `tools/content-kit/test/story-checker.test.mjs` 覆盖合法分支、悬空 `next_node_id`、死循环与孤立节点并全部通过。
- [x] 2.2 扩展 `tools/content-kit/src/ref-checker.mjs` 与 `safety-pedagogy.mjs`，增加：1) 副本 `game_mode` 与题目 `gameplay_type` 兼容矩阵检查；2) 副本 `map_node`、`story_triggers`、`material_drops`（必须为 `craft_material`）跨文件引用检查；3) 铁匠铺原料/产出引用、`upgrade` 目标类型与等级上限检查、`guaranteed_success: true` 门禁；4) 商城商品引用、轮换池引用及零真钱/零盲盒校验；验证：新增 `tools/content-kit/test/rpg-economy.test.mjs` 并确保 `npm --prefix tools/content-kit test` 全部通过。

## 3. 升级一年级黄金样例内容包（`sh-2026-g1s1-starter`）

- [x] 3.1 升级 `content/packs/sh-2026-g1s1-starter/gamification/starter-catalog.json`（补齐宠物 3 阶段进化、宠物专属技能、树屋交互反应、锻造材料「橡果木片/星辰矿石/星光橡木」及角色/宠物装备「星光计算魔杖/绿叶披风/米粒绿叶围巾」）与 `dungeons/g1s1-starter-dungeons.json`（绑定 `game_mode`、`map_node`、`story_triggers` 与 `material_drops`）；验证：`content-kit validate` 对应文件 0 报错。
- [x] 3.2 新增 `content/packs/sh-2026-g1s1-starter/stories/g1s1-starter-stories.json`（橡果森林岛元数据 + 60 秒开场教学剧情 + 森林数字桥战前剧情 + 击败松果大王过场 + 伙伴亲密度小剧场 + 可收集故事绘本页）、`shop_forge/g1s1-starter-shop-forge.json`（叮当熊铁匠铺 `craft`/`upgrade`/`synthesize` 配方 + 松鼠阿栗星光商城 4 大货架与每日轮换池），并更新 `pack.manifest.json`；验证：`node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 绿灯通过。

## 4. 同步三端 Harness Skills 与全局文档

- [x] 4.1 更新 `.agents/skills/study-buddy-content-author/SKILL.md`、`.agents/skills/study-buddy-pack-qa/SKILL.md`、`content-spec/README.md`、`docs/GAME_DESIGN_AND_PRODUCTION.md` 与 `AGENTS.md`，纳入剧情、轻游戏外壳、宠物进化、装备、铁匠铺与星光商城生产与审查指引，并运行 `node scripts/harness/sync-harness.mjs` 同步至 `.claude/`；验证：`node scripts/harness/check-harness.mjs` 全部通过。

## 5. 端到端集成验收

- [x] 5.1 运行完整验收命令：`npm --prefix tools/content-kit test`、`node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter`、`package` → `verify-sbp`（并清理临时 `.sbp`）、`openspec validate --all` 与 `node scripts/harness/check-harness.mjs`，确认全部退出码 `0`。
