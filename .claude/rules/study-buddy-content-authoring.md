# Study Buddy — AI Content, Question & Video Authoring Rules

当 Codex 或 Antigravity 受托生成教材资料、试题、副本或微课视频内容时，必须严格遵守本规则。

## 1. 权威标准对齐

- 所有内容文件必须严格符合 `content-spec/schemas/*.schema.json`（JSON Schema Draft 2020-12），并遵守：
  - `content-spec/README.md`（目录、命名与版本号规范）
  - `content-spec/SHANGHAI_REFERENCE_SOURCES.md`（`cn-math-taxonomy` 沪教版五四制知识图谱参考、CC BY-NC 4.0 合规与“参考骨架+儿童游戏化重构”红线）
  - `content-spec/PEDAGOGY_AND_CURRICULUM.md`（沪教版 2026 五四制课标与六大场景）
  - `content-spec/QUESTION_AND_GAMEPLAY_SPEC.md`（题型模板、提示梯与错因标签）
  - `content-spec/VIDEO_AND_AUDIO_SPEC.md`（微课分镜、口播脚本与媒体规格）
  - `docs/GAME_DESIGN_AND_PRODUCTION.md`（2D 护眼风格圣经、伙伴表情状态与音频响度规范）

## 2. 沪教版 2026 小学 1–5 年级（五·四学制）准确性

- 每份课程树与内容包必须标注准确的教材版本元数据：
  - `curriculum_system: "shanghai_54"`
  - `edition_year: 2026`
  - `subject` 对应的实际教材体系：语文（统编版五四制）、数学（沪教版五四制）、英语（沪教版/沪教牛津版五四制）、综合素养（新课标跨学科综合素养）。
- 知识点严格控制在对应年级学段能力范围内，严禁超纲（如一年级上册不得出现乘除法或复杂应用文；低年级优先生活具象情境）。
- 题目内容、数学运算结果、拼音声调、英语拼写与语法必须经过逐项自检，**零事实错误、零计算错误、零错别字**。

## 3. 儿童友好与低文字门槛

- **1–2 年级**：题干尽量 <= 25 个汉字（英语题用简单指令），必须提供 `voice_script`（完整朗读脚本）与高频生字拼音提示；优先使用图形/点选/连线/排序/听音选图等互动题型，避免手写打字。
- **3–5 年级**：可逐步增加简短阅读材料、分步应用题与综合素养探究题，仍保留语音播报与温和伙伴对话。
- **语气规范**：温暖、好奇、鼓励、平等，禁止说教、讽刺或考试压迫感用语。

## 4. 3 级提示梯与错因诊断（强制）

- 每一道可作答题目都必须包含 `hint_ladder`（至少 2 级，作业辅导与难度 >= 2 题目强制 3 级）：
  - `level 1`（方向启发）：帮孩子看清题目关键信息，**绝不能泄露答案**。
  - `level 2`（方法拆解）：给出解题策略或辅助图示/口诀，**绝不能直接说出最终选项/数值**。
  - `level 3`（关键示范）：展示倒数关键一步或类似小例子的推演过程，引导孩子完成最后判断。
- 每个主要干扰项（distractor）应关联具体 `error_tag` 与面向孩子的温和错因解释（`feedback`），不能只写“答错了”。

## 5. 视频微课分镜与离线资源规范

- 生成视频内容前必须先产出符合 `video-lesson.schema.json` 的结构化脚本与分镜（`status: "draft_script"` 或 `"storyboard_ready"`）。
- 单节微课时长控制在 **60–180 秒**，按「引入悬念 → 核心演示 → 互动暂停小问 → 总结口诀」4 拍设计，每屏画面文字不超过 15 字。
- 所有图片/音频/视频/字幕路径一律使用内容包内相对路径（如 `assets/audio/...`、`assets/video/...`），**严禁写入任何外部 HTTP/HTTPS URL**。

## 6. 生成后强制自检

每次新增或修改内容包后，必须执行：
1. JSON Schema 校验（全部文件 0 报错）。
2. 引用完整性检查（所有 `kp_id`、`material_id`、`question_id`、`video_id`、`reward_id` 均可解析，无悬空引用）。
3. 安全扫描（全包无 `http://`、`https://`、广告词或负面用语）。
4. 教学抽检（数学算式验算、语文拼音校对、英语语法校对、L1/L2 提示防剧透检查）。
