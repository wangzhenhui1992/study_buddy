---
name: study-buddy-content-author
description: Author a new Study Buddy (沪教版 2026 小学 1-5 年级) unit content pack including curriculum tree, preview study materials, interactive questions, dungeons, and optional micro-lesson video storyboards. Use when asked to generate learning materials, question banks, dungeons, or video scripts for any grade/unit/subject.
---

# Study Buddy Content Authoring Skill

本 Skill 适用于 **Claude Code、Antigravity、Codex** 三端，用于按统一标准批量生产「沪教版 2026 五·四学制小学 1–5 年级」离线学习内容包。

## 前置必读（开始生成前先读）

1. `content-spec/README.md` — 目录规范、ID 命名格式与 6 项准入门禁
2. `content-spec/SHANGHAI_REFERENCE_SOURCES.md` — `cn-math-taxonomy` 沪教映射查询与 CC BY-NC 4.0 非商业规范
3. `content-spec/PEDAGOGY_AND_CURRICULUM.md` — 沪教版 2026 五四制课标与学段低文字规范
4. `content-spec/QUESTION_AND_GAMEPLAY_SPEC.md` — 11 种互动题型契约、3 级不剧透提示梯与错因标签
5. `content-spec/VIDEO_AND_AUDIO_SPEC.md` — 微课 4 拍结构与分镜规范（若需产出视频分镜）
6. 黄金样例模板：`content/packs/sh-2026-g1s1-starter/`

## 执行步骤

1. **确定内容包边界与目录**
   - 选定唯一 `pack_id`（格式 `sh-2026-g<1-5>s<1|2>-<subject-or-scope>`），创建 `content/packs/<pack_id>/`。
   - 与其他协作者按不同 `pack_id` 目录隔离，避免多人并发冲突。
2. **核对上海课标与先修图谱**
   - 优先查阅 `cn-math-taxonomy` 的 `data/mappings/hujiao-math.json` / `hujiao-english.json`（或通过其 MCP 工具查询 `search_topics` / `get_topic`）。
   - 将每个知识点映射为规范 `kp_id`（`sh54.g<1-5>.<s1|s2|all>.<subject>.u<01-99>.kp<01-99>`），保留硬先修 `prerequisites`、软先修 `soft_prerequisites` 及纯 ID 溯源 `external_refs`（**绝不在 JSON 中写入任何 `http://`/`https://` 链接**）。
   - 若对应册次在参考源中标 `provisional` 或无官方目录，在 `pack.manifest.json` 的 `edition_note` 中如实注明待纸质教材复核。
3. **编写声明式内容文件（严禁生搬硬套原题）**
   - `pack.manifest.json`：声明教材版本、文件列表与 `safety_declaration`。
   - `curriculum.json`：单元故事主题 + 知识点列表 + 掌握度标准。
   - `materials/*.json`：每个核心知识点配 1 张低文字、带 `voice_script` 的预习导学卡/故事卡。
   - `questions/*.json`：每个知识点至少配 4–6 题，覆盖预习/巩固/作业辅导/错题复习，混合至少 3–4 种儿童互动玩法（禁止清一色单选）；**每题配 2–3 级 `hint_ladder`（L1/L2 严禁泄露答案且 `reveals_final_answer: false`）**、针对性 `error_diagnosis` 与温和正向 `explanation_for_kid`。
   - `dungeons/*.json`：配置主线副本、单元 Boss 战（含 `boss_config` 护盾配置）及必要的错题副本模板或素养探索副本，所有奖励引用已存在的 `reward_id`。
   - `videos/*.json`（如需）：按 4 拍结构产出 `storyboard_ready` 分镜（每屏文字 <= 15 字、时间轴无缝连续、含中段 `pause_question_id`、`fallback_slideshow_ready: true`）。
4. **强制验证（缺一不可）**
   - 独立验算所有数学题答案、核对语文拼音声调与英语拼写语法。
   - 校验全部 JSON 文件符合 `content-spec/schemas/*.schema.json` 且跨文件 ID 引用 100% 闭环、零外链。
   - 如有 `tools/content-kit`，运行 `content-kit validate content/packs/<pack_id>` 并贴出真实通过结果；M0 工具就绪前可使用校验脚本验证。
