---
name: study-buddy-pack-qa
description: Audit and cross-review any Study Buddy content pack for JSON Schema compliance, cross-file ID integrity, child-safety zero-URL rules, non-spoiler hint ladders, factual accuracy (math/Chinese/English), and G1-G5 readability. Use after authoring or modifying files under content/packs/.
---

# Study Buddy Content Pack QA Skill

本 Skill 适用于 **Claude Code、Antigravity、Codex** 三端，用于对任意 `content/packs/<pack_id>/` 执行交叉复核与上线前质量门禁检查（建议由不同于生成方的 Agent 执行交叉审阅）。

## 6 项强制审查清单

1. **Schema 严格校验**
   - 核对 `pack.manifest.json`、`curriculum.json`、`materials/*.json`、`questions/*.json`、`dungeons/*.json`、`videos/*.json`、`gamification/*.json` 均 100% 通过 `content-spec/schemas/*.schema.json`（Draft 2020-12）。
2. **跨文件引用闭环**
   - 确认 manifest 列出的所有文件真实存在。
   - 确认所有 `kp_id`、`unit_id`、`material_id`、`question_id`、`dungeon_id`、`video_id`、`reward_id`、`companion_id`、`pause_question_id` 均可解析，无悬空引用。
   - 确认每道题的 `answer.value` 与 `interaction` 中定义的选项/词块/配对/分类桶/分步 ID 完全一致。
3. **儿童安全与离线红线**
   - 全包扫描确认零 `http://`、`https://`、`www.`，零 `assets/.../..` 路径穿越。
   - 确认 `safety_declaration` 全为 `true`，无广告、无内购、无社交、无吓人/羞辱/焦虑惩罚用语。
4. **3 级提示梯防剧透审查**
   - 逐题人工/模型审读 `hint_ladder`：L1 (`direction`) 与 L2 (`method`) 必须 `reveals_final_answer: false`，且文本**不可直接说出最终得数或正确选项编号**。
5. **学科事实与年级超纲复核**
   - **数学**：独立重新计算每道算式与应用题，验证干扰项确实不等于正确答案。
   - **语文**：逐字检查拼音声调、多音字读音与笔顺/字形描述。
   - **英语**：检查单词拼写、大小写、冠词与语境自然度。
   - **综合素养**：检查科学/安全/上海垃圾分类等常识准确性。
   - 确认内容符合目标年级（如 1–2 年级低文字、配拼音与慢速语音稿），未超纲。
6. **视频分镜检查（若有 `videos/`）**
   - 核对场景时间轴 `start_sec + duration_sec` 连续且总时长等于 `target_duration_sec`。
   - 核对每屏 `on_screen_text` 不超过 `style_guide.max_on_screen_chars_per_scene`。

## 输出格式

审阅结束必须给出明确结论：**PASS / FAIL**，列出已运行的校验命令结果，若为 FAIL 则按「阻塞项（安全/事实/Schema）→ 建议优化项（语气/多样性）」逐条定位到具体文件与实体 ID。
