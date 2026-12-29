---
name: study-buddy-content-author
description: Author a new Study Buddy (沪教版 2026 小学 1-5 年级) unit content pack including curriculum tree, preview study materials, interactive questions, dungeons, and optional micro-lesson video storyboards. Use when asked to generate learning materials, question banks, dungeons, or video scripts for any grade/unit/subject.
---

# Study Buddy Content Authoring Skill

本 Skill 适用于 **Claude Code、Antigravity、Codex** 三端，用于按统一标准批量生产「沪教版 2026 五·四学制小学 1–5 年级」离线学习内容包。

## 前置必读（开始生成前先读）

1. `content-spec/README.md` — 目录规范、ID 命名格式与准入门禁
2. `content-spec/SHANGHAI_REFERENCE_SOURCES.md` — `cn-math-taxonomy` 沪教映射查询与 CC BY-NC 4.0 非商业规范
3. `content-spec/PEDAGOGY_AND_CURRICULUM.md` — 沪教版 2026 五四制课标与学段低文字规范
4. `content-spec/QUESTION_AND_GAMEPLAY_SPEC.md` — 11 种互动题型契约、3 级不剧透提示梯与错因标签
5. `content-spec/STORY_AND_GAME_MODE_SPEC.md` — 《星光群岛》5 岛世界观、分支对话剧场、5 大轻游戏外壳兼容矩阵与互动树屋规范
6. `content-spec/RPG_PETS_FORGE_SHOP_SPEC.md` — 3 阶段进化宠物、5 大装备槽位、100% 成功铁匠铺与纯星尘星光商城标准
7. `content-spec/VIDEO_AND_AUDIO_SPEC.md` — 微课 4 拍结构与分镜规范（若需产出视频分镜）
8. 黄金样例模板：`content/packs/sh-2026-g1s1-starter/`

## 执行步骤

1. **确定内容包边界与目录**
   - 选定唯一 `pack_id`（格式 `sh-2026-g<1-5>s<1|2>-<subject-or-scope>`），创建 `content/packs/<pack_id>/`。
   - 与其他协作者按不同 `pack_id` 目录隔离，避免多人并发冲突。
2. **核对上海课标与先修图谱**
   - 优先查阅 `cn-math-taxonomy` 的 `data/mappings/hujiao-math.json` / `hujiao-english.json`（或通过其 MCP 工具查询 `search_topics` / `get_topic`）。
   - 将每个知识点映射为规范 `kp_id`（`sh54.g<1-5>.<s1|s2|all>.<subject>.u<01-99>.kp<01-99>`），保留硬先修 `prerequisites`、软先修 `soft_prerequisites` 及纯 ID 溯源 `external_refs`（**绝不在 JSON 中写入任何 `http://`/`https://` 链接**）。
   - 若对应册次在参考源中标 `provisional` 或无官方目录，在 `pack.manifest.json` 的 `edition_note` 中如实注明待纸质教材复核。
3. **编写声明式内容文件（严禁生搬硬套原题）**
   - `pack.manifest.json`：声明教材版本、文件列表（含可选 `stories[]`、`shop_forge[]`）与 `safety_declaration`。
   - `curriculum.json`：单元故事主题 + 知识点列表 + 掌握度标准。
   - `materials/*.json`：每个核心知识点配 1 张低文字、带 `voice_script` 的预习导学卡/故事卡。
   - `questions/*.json`：每个知识点至少配 4–6 题，覆盖预习/巩固/作业辅导/错题复习，混合至少 3–4 种儿童互动玩法（禁止清一色单选）；**每题配 2–3 级 `hint_ladder`（L1/L2 严禁泄露答案且 `reveals_final_answer: false`）**、针对性 `error_diagnosis` 与温和正向 `explanation_for_kid`。
   - `dungeons/*.json`：配置主线副本、单元 Boss 战（含 `boss_config` 护盾配置）及错题/素养副本；推荐配置轻游戏外壳 `game_mode`（严格对齐题型兼容矩阵）、岛屿迷雾节点 `map_node`、`story_triggers` 及 `rewards.material_drops`（仅引用 `craft_material`）。
   - `stories/*.json`（推荐）：编写岛屿元数据、60 秒开场教学/单元/Boss/亲密度分支对话剧场与可收集 `storybook_page`；所有对话节点配慢速 `voice_script`、构成有向无环图（DAG）且每个分支最终到达 `is_ending: true`。
   - `gamification/*.json`（按需）：配置角色成长阶段、3 阶段正向进化宠物（`min_bond_points` 严格递增、`pet_skill`、`allowed_gear_slot: "pet_gear"`、`pet_interactions`）、锻造材料（`craft_material`）、5 大槽位装备（`equipment` + 温和 `stat_bonuses`）与树屋摆件槽位（`treehouse_slot`）。
   - `shop_forge/*.json`（按需）：配置铁匠铺 `craft`/`upgrade`/`synthesize` 配方（**强制 `guaranteed_success: true`**，`upgrade` 目标必为装备且不超 `max_upgrade_level`）与星光商城 4 大货架及本地每日轮换池（**强制 `currency: "stardust"` 与 `anti_monetization_declaration` 全为 `true`**）。
   - `videos/*.json`（如需）：按 4 拍结构产出 `storyboard_ready` 分镜（每屏文字 <= 15 字、时间轴无缝连续、含中段 `pause_question_id`、`fallback_slideshow_ready: true`）。
4. **强制验证（缺一不可）**
   - 独立验算所有数学题答案、核对语文拼音声调与英语拼写语法。
   - 运行 `node tools/content-kit/bin/content-kit.mjs validate content/packs/<pack_id>` 确认 10 份 Schema、跨文件引用、剧情 DAG、轻游戏兼容矩阵及铁匠铺/商城安全门禁 0 报错，并贴出真实通过结果。
