# Proposal

## Why

M0 已落地 `tools/content-kit` 内容校验与打包工具链，但当前内容标准仍缺少让孩子真正每天想打开玩的“游戏灵魂”——包括主线世界观与分支对话剧情、把做题包装为趣味互动小游戏的外壳标准，以及完整的 RPG 养成循环（多阶段进化宠物、角色/宠物装备槽位、收集材料敲锤锻造的铁匠铺、以及纯学习币兑换的星光冒险商城）。在启动 M1（Flutter 可玩安卓平板原型）前，我们需要通过本变更把**剧情 + 轻游戏玩法 + 宠物/装备/铁匠铺/商城**的数据契约、校验规则与一年级完整样例一次性定型，让后续 Claude Code、Antigravity 与 Codex 能够批量产出真正好玩的剧情章节、装备配方、商城货架与小游戏副本，且 M1 引擎可直接按标准驱动。

## What Changes

- **对应里程碑**：`M0.5`（位于 M0 之后、M1 Flutter 游戏原型之前，见 `docs/ROADMAP.md`）。
- **新增剧情与游戏玩法标准规范文档**：
  - `content-spec/STORY_AND_GAME_MODE_SPEC.md`：定义《星光群岛冒险记》1–5 年级五岛世界观、绘本式分支对话剧场规则、5 种轻游戏玩法外壳（修桥、魔法厨房、泡泡分拣、回合制搞笑 Boss 战、星空寻宝）与互动树屋规范。
  - `content-spec/RPG_PETS_FORGE_SHOP_SPEC.md`：定义儿童安全离线 RPG 养成与经济标准——3 阶段进化宠物（含宠物技能与宠物专属装备）、5 大装备槽位（头饰/披风/学习魔杖工具/书包/宠物装备）与温和学习向增益、**叮当熊铁匠铺**（锻造/升星/合成，100% 成功无爆装焦虑）以及**松鼠阿栗星光商城**（纯学习星尘明码标价、4 大货架、本地日期确定性轮换特惠、零真钱/零盲盒）。
- **新增与向后兼容扩展 Draft 2020-12 JSON Schema（零破坏性升级 v1.0 兼容）**：
  - 新增 `content-spec/schemas/story-chapter.schema.json`（岛屿世界观节点、绘本分支对话树、开场教学/单元/Boss/亲密度触发器与可收集冒险故事书页）。
  - 新增 `content-spec/schemas/shop-forge.schema.json`（铁匠铺 `craft`/`upgrade`/`synthesize` 配方表与星光商城货架/本地轮换池配置）。
  - 向后兼容扩展 `common.schema.json`、`pack-manifest.schema.json`、`dungeon.schema.json` 与 `gamification-catalog.schema.json`：支持 `stories[]`、`shop_forge[]`、副本轻游戏外壳 `game_mode` / 地图迷雾节点 `map_node` / 剧情触发器 `story_triggers` / 锻造材料掉落 `material_drops`，以及宠物 3 阶段进化、5 大装备槽位、锻造材料与树屋摆件槽位。
- **升级黄金样例包 `content/packs/sh-2026-g1s1-starter/`**：
  - 新增 `stories/g1s1-starter-stories.json`（60 秒开场教学剧场 + 橡果森林岛数字桥单元剧情 + 击败松果大王过场 + 伙伴亲密度小剧场 + 可收集故事书页）。
  - 新增 `shop_forge/g1s1-starter-shop-forge.json`（叮当熊铁匠铺锻造/升星/合成配方 + 松鼠阿栗星光商城 4 大货架与每日轮换池）。
  - 升级 `gamification/starter-catalog.json`（宠物 3 阶段进化与技能、锻造材料、角色/宠物装备槽位与增益）及 `dungeons/g1s1-starter-dungeons.json`（绑定轻游戏外壳、岛屿地图坐标、剧情触发与材料掉落）。
- **扩展 `tools/content-kit/` 校验与打包器及三端 Skills**：
  - 支持校验 `story-chapter.schema.json` 与 `shop-forge.schema.json`；
  - 新增剧情分支对话图完整性检查（入口节点存在、分支目标无悬空、所有分支可达且必有安全终态无死循环）；
  - 新增副本 `game_mode` 与题目 `gameplay_type` 兼容性检查；
  - 新增铁匠铺配方原料/产出 ID 闭环与 `guaranteed_success: true` 强约束检查、商城明码纯星尘/零真钱/零随机盲盒检查；
  - 同步更新 `study-buddy-content-author`、`study-buddy-pack-qa` Skills、`content-spec/README.md` 与 `docs/GAME_DESIGN_AND_PRODUCTION.md`。

### Scope 边界

- **In Scope**：
  - 剧情、轻游戏玩法、宠物/装备/铁匠铺/商城规范文档与 JSON Schema。
  - `sh-2026-g1s1-starter` 黄金样例包的完整 RPG 剧情、装备、铁匠铺与商城样例数据。
  - `tools/content-kit/` 校验/打包扩展及完整正/负向自动化测试。
  - 三端 Harness Skills（`.agents/` → `.claude/`）与文档同步。
- **Out of Scope**：
  - 不编写 Flutter `app/` 运行时界面代码（在下一个变更 **M1** 中按本变更确立的标准直接渲染）。
  - 不生成高分辨率插画/配音/MP4 成品二进制文件（保留 `status: "planned"` 与 `generation_prompt` 供多媒体流水线生成）。
  - 不引入任何联网商城、真实支付、第三方广告、抽卡盲盒或强化失败销毁机制。

### 儿童安全与离线可用性检查

- **零商业化与零暗黑经济**：商城仅使用学习行为产出的纯本地星尘（`stardust`），Schema 与校验器强制拒绝任何真钱/充值字段、随机概率抽卡/盲盒配置以及看广告解锁字段。
- **零焦虑锻造与养成**：铁匠铺所有配方强制 `guaranteed_success: true`（100% 成功，无爆装降级）；宠物只增亲密度与进化，永不因断签挨饿或掉级。
- **纯离线声明式剧情**：全部对话树与商城每日轮换均由本地 JSON + 本地日期确定性驱动，零联网、零外链、零实时自由聊天 LLM 幻觉风险。

### 可运行验收标准

1. `npm --prefix tools/content-kit test` 全部单元测试与新增的剧情图/轻游戏/铁匠铺/商城正负向对抗测试绿灯通过。
2. `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 返回退出码 `0`，统计输出新增 `stories`、`forgeRecipes`、`shopItems` 计数。
3. `package` → `verify-sbp` 全链路对升级后的黄金样例包返回退出码 `0`。
4. `node scripts/harness/check-harness.mjs` 与 `openspec validate --all` 全部通过。

## Capabilities

### New Capabilities
- `story-narrative-theater`: 《星光群岛冒险记》世界观、1–5 年级岛屿地图、声明式绘本分支对话剧场、多触发点剧情过场与冒险故事书页收集的标准数据契约。
- `playable-game-modes`: 将 11 种互动题型包装为 5 大轻游戏玩法外壳（修桥、魔法厨房、泡泡分拣、回合制搞笑 Boss 战、星空寻宝）、岛屿迷雾节点及互动秘密树屋的标准配置契约。
- `rpg-pets-forge-shop`: 儿童安全纯离线 RPG 养成与经济标准，涵盖 3 阶段进化宠物与宠物技能、5 大角色/宠物装备槽位、100% 成功铁匠铺（锻造/升星/合成）及纯星尘明码标价星光冒险商城。

### Modified Capabilities
- `content-pack-validation`: 扩展离线内容包校验能力，覆盖新增的 `story-chapter.schema.json` 与 `shop-forge.schema.json`、分支对话图可达性与防死循环、轻游戏外壳与题型兼容性，以及铁匠铺防焦虑/商城零氪金安全门禁。

## Impact

- 新增文档：`content-spec/STORY_AND_GAME_MODE_SPEC.md`、`content-spec/RPG_PETS_FORGE_SHOP_SPEC.md`。
- 新增/扩展 Schema：`content-spec/schemas/story-chapter.schema.json`、`shop-forge.schema.json`，以及向后兼容更新 `common.schema.json`、`pack-manifest.schema.json`、`dungeon.schema.json`、`gamification-catalog.schema.json`。
- 升级样例包：`content/packs/sh-2026-g1s1-starter/`（新增 `stories/`、`shop_forge/` 并丰富 `gamification/`、`dungeons/`、`pack.manifest.json`）。
- 扩展工具链：`tools/content-kit/src/` 与 `tools/content-kit/test/`。
- 同步三端 Skills：`.agents/skills/study-buddy-content-author/SKILL.md`、`.agents/skills/study-buddy-pack-qa/SKILL.md` 及 `.claude/skills/`。
