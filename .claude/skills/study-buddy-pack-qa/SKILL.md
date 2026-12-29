---
name: study-buddy-pack-qa
description: Audit and cross-review any Study Buddy content pack for JSON Schema compliance, cross-file ID integrity, child-safety zero-URL rules, non-spoiler hint ladders, factual accuracy (math/Chinese/English), and G1-G5 readability. Use after authoring or modifying files under content/packs/.
---

# Study Buddy Content Pack QA Skill

本 Skill 适用于 **Claude Code、Antigravity、Codex** 三端，用于对任意 `content/packs/<pack_id>/` 执行机器门禁校验与人工/交叉复核（建议由不同于生成方的 Agent 执行交叉审阅）。

## 一键机器校验与离线打包命令（首步必跑）

```bash
# 1. 全量校验内容包（Draft 2020-12 Schema + 跨文件引用 + 11题型答案 + 零外链 + 防剧透 + 微课时间轴）
node tools/content-kit/bin/content-kit.mjs validate content/packs/<pack_id>

# （可选）输出机器可读 JSON 报告或指定依赖包根目录
node tools/content-kit/bin/content-kit.mjs validate content/packs/<pack_id> --json --packs-root content/packs

# 2. 打包为确定性 .sbp 离线内容包并执行离线验真（含 SHA-256 与防 Zip-Slip）
node tools/content-kit/bin/content-kit.mjs package content/packs/<pack_id> --out /tmp/<pack_id>.sbp
node tools/content-kit/bin/content-kit.mjs verify-sbp /tmp/<pack_id>.sbp
```

> 首次在全新环境运行若未安装依赖，请先在 `tools/content-kit/` 执行 `npm install`。

## 6 项强制审查清单

1. **Schema 严格校验**
   - 确认 `content-kit validate` 0 错误通过（覆盖 `pack.manifest.json`、`curriculum.json`、`materials/*.json`、`questions/*.json`、`dungeons/*.json`、`videos/*.json`、`gamification/*.json`）。
2. **跨文件引用闭环**
   - 确认所有 `kp_id`、`unit_id`、`material_id`、`question_id`、`dungeon_id`、`video_id`、`reward_id`、`companion_id`、`pause_question_id` 均可解析，无重复/悬空引用。
   - 确认每道题的 `answer.value` 与 `interaction` 中定义的选项/词块/配对/分类桶/分步 ID 完全一致。
3. **儿童安全与离线红线**
   - 全包零 `http://`、`https://`、`www.`，零 `assets/.../..` 路径穿越。
   - 确认 `safety_declaration` 全为 `true`，无广告、无内购、无社交、无吓人/羞辱/焦虑惩罚用语。
4. **3 级提示梯防剧透审查**
   - 除机器检查外，人工/模型逐题审读 `hint_ladder`：L1 (`direction`) 与 L2 (`method`) 必须 `reveals_final_answer: false`，且隐式表述也不得直接泄底。
5. **学科事实与年级超纲复核**
   - **数学**：独立重新计算每道算式与应用题，验证干扰项确实不等于正确答案。
   - **语文**：逐字检查拼音声调、多音字读音与笔顺/字形描述。
   - **英语**：检查单词拼写、大小写、冠词与语境自然度。
   - **综合素养**：检查科学/安全/上海垃圾分类等常识准确性。
   - 检查 `warnings[]` 中的 `LOW_GRADE_READABILITY` 告警，确保 1–2 年级低文字门槛、配拼音与慢速语音稿。
6. **视频分镜检查（若有 `videos/`）**
   - 核对场景时间轴 `start_sec + duration_sec` 连续且总时长等于 `target_duration_sec`，每屏 `on_screen_text` 未超字符上限。

## 输出格式

审阅结束必须给出明确结论：**PASS / FAIL**，附上 `content-kit validate`（及必要时 `verify-sbp`）的真实输出；若为 FAIL，按「阻塞项（安全/事实/Schema）→ 建议优化项（语气/多样性）」逐条定位到具体文件与实体 ID。
