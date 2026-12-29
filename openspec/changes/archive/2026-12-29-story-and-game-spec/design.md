# Design

## Context

详见 `proposal.md` 的 Why 与已归档的 `openspec/specs/content-pack-validation/spec.md`、`openspec/specs/content-pack-packaging/spec.md`。
M0 已建立 `tools/content-kit/` 校验与 `.sbp` 打包引擎，但在进入 M1（Flutter 安卓平板游戏原型）之前，必须把「剧情对话树 + 5 种轻游戏外壳 + 宠物进化/装备/铁匠铺/纯星尘商城」的声明式契约补齐，使 M1 引擎从第一天起就按真游戏架构驱动，同时不破坏任何已有 v1.0 Schema 与内容包。

## Goals / Non-Goals

**Goals:**
- 新增 2 份专职 Schema（`story-chapter.schema.json`、`shop-forge.schema.json`）并以**严格向后兼容（仅增可选字段/新枚举值）**的方式扩展 `common.schema.json`、`pack-manifest.schema.json`、`dungeon.schema.json` 与 `gamification-catalog.schema.json`。
- 确立清晰的内容与引擎边界：`content/` 定义世界观、对话树、轻游戏外壳配置、宠物进化表、装备属性、铁匠铺配方与商城货架；未来 M1–M3 的 Flutter `app/` 仅实现通用渲染器、树屋交互舞台、铁匠铺敲锤状态机与本地 SQLite 背包/星尘账本，零硬编码剧情或商品。
- 在 `tools/content-kit/` 中用自动化图论检查与经济安全门禁守住儿童安全底线（无死循环剧情、无爆装失败、无真钱/无盲盒）。

**Non-Goals:**
- 不在本变更编写 Flutter UI、Drift SQLite 表迁移或 `.sbk` 备份恢复实现（SQLite 新增表如 `story_progress`、`equipment_inventory`、`pet_bonds`、`shop_purchases` 随 M1/M3 应用变更设计落地，且本设计已保证实体 ID 与之对齐）。
- 不引入复杂动态数值脚本引擎（如 Lua/JS 表达式）——全部装备增益、宠物技能与配方采用枚举化声明式字段，易校验、零安全风险。

## Decisions

### Decision 1: 拆分独立的 `story-chapter.schema.json` 与 `shop-forge.schema.json`，避免把 `gamification-catalog.schema.json` 塞成巨石文件
- **选择理由**：剧情对话树（`stories/*.json`）通常按单元/岛屿拆分，由不同协作者/Agent 并行创作；铁匠铺与商城（`shop_forge/*.json`）属于经济/配方配置，独立文件可按主题扩展并方便做专项安全审计（如商城零真钱、铁匠铺 100% 成功）。`gamification-catalog.schema.json` 则专注物品/装备/宠物/阶段/任务实体定义（唯一物品注册表）。
- **备选方案**：把剧情、配方、商城全部塞进 `gamification-catalog.schema.json` → 会导致单文件数千行、多人并发冲突频繁且职责混杂，故拒绝。

### Decision 2: 轻游戏外壳（`game_mode`）与 11 种题型（`gameplay_type`）采用静态兼容矩阵校验
- **选择理由**：同一道题（如 `fill_blank_tiles`）既可以在 `bridge_builder` 里充当修桥木板，也可以在 `magic_kitchen` 里充当魔法锅食材，但在 `bubble_sorting` 里让孩子拖拽长篇分步应用题体验会很差。在 `tools/content-kit/src/game-mode-compat.mjs`（或 `ref-checker.mjs`）定义权威兼容表，编译期即可防呆：
  - `bridge_builder`: `single_choice_visual`, `true_false_visual`, `fill_blank_tiles`, `matching_pairs`, `ordering_sequence`
  - `magic_kitchen`: `fill_blank_tiles`, `single_choice_visual`, `multi_choice_visual`, `true_false_visual`, `sorting_buckets`, `step_by_step_guided`
  - `bubble_sorting`: `sorting_buckets`, `matching_pairs`, `audio_listen_pick`, `speak_repeat`, `true_false_visual`
  - `boss_beam_battle`: 全部 11 种题型（由回合制蓄力舞台统一承载）
  - `treasure_hunt`: `spot_and_tap`, `single_choice_visual`, `true_false_visual`, `matching_pairs`, `audio_listen_pick`
- **备选方案**：不做兼容校验任由运行时降级 → 容易出现作者配错玩法导致平板 UI 拥挤或割裂。

### Decision 3: 剧情对话图采用“有向无环 + 终态可达”静态图校验
- **选择理由**：低龄儿童绝不能在剧情里陷入死循环或点按钮卡死。在 `tools/content-kit/src/story-checker.mjs` 中对每章剧情做 DFS/BFS 检查：
  1. `entry_node_id` 必存在且节点 ID 唯一；
  2. 所有 `next_node_id` 与 `choices[].next_node_id` 指向真实节点；
  3. 从 `entry_node_id` 出发无环（防死循环），且每个可达非终态节点至少存在一条路径通向 `is_ending: true`；
  4. 存在不可达孤立节点时输出 `UNREACHABLE_STORY_NODE` 警告（提醒清理废稿）。

### Decision 4: RPG 经济与儿童安全双重硬约束（Schema + 校验器双保险）
- **铁匠铺**：`guaranteed_success` 在 Schema 中设 `const: true`，`additionalProperties: false` 机械阻断 `fail_rate`/`break_chance` 等暗黑字段；`upgrade` 配方校验目标物品 `category === "equipment"` 且 `2 <= target_level <= max_upgrade_level`。
- **星光商城**：`currency` 设 `const: "stardust"`，`anti_monetization_declaration` 强制 `no_real_money: true`、`no_gacha_or_lootbox: true`、`no_ads_unlock: true`；每件商品 `reward_id` 一对一指向确定物品（零盲盒）；`daily_rotation_pool` 仅允许从已定义 `items[]` 中按本地日期哈希抽取展示与温和星尘折扣（`discount_pct <= 50`）。

### Decision 5: 向后兼容与数据边界（内容层 vs 未来本地存储/备份）
- 所有既有 `pack.manifest.json` 无需强制填写 `files.stories` 或 `files.shop_forge`（默认空数组）；既有 `dungeon` 不必填写 `game_mode`/`map_node`/`story_triggers`/`material_drops`；既有 `companion`/`reward` 不必填写新扩展字段。
- 所有新增实体采用稳定规范 ID（`isl.*`、`sty.*`、`rec.*`、`shp.*`、`rew.equip.*`、`rew.mat.*`），未来 M1–M3 本地 SQLite 表与 `.sbk` 备份仅存 ID + 数量/等级/状态，确保内容包升级与备份恢复长期向后兼容。

## Risks / Trade-offs

- **[Risk] 新增两份 Schema 后，创作者（含 AI Agent）配置字段增多可能漏填交叉引用** → **Mitigation**: 同步升级黄金样例包 `sh-2026-g1s1-starter` 作为完整“抄作业模板”，并同步更新 `study-buddy-content-author` 与 `study-buddy-pack-qa` Skills，配合 `content-kit validate` 秒级精确报错。
- **[Risk] 装备增益数值过大可能导致“不穿装备就打不过 Boss”破坏学习公平性** → **Mitigation**: 在 `RPG_PETS_FORGE_SHOP_SPEC.md` 与 Schema 中硬性限制 `stat_bonuses` 仅限温和体验加成（如 Boss 护盾 `+1`、免费 L1 提示 `+1`、经验/星尘 `+10%~25%`），零装备永远可 3 星通关全部关卡。
- **[Risk] `sbp.checksums.json` 是否需要升级版本** → **Mitigation**: 无需升级 `.sbp` 归档格式（继续沿用 `sbp_version: "1.0"`），新增的 `stories/` 与 `shop_forge/` 目录自动被 `packager.mjs` 纳入打包与 SHA-256 校验，零兼容负担。
