# content-pack-validation Specification

## Purpose

为 Study Buddy 提供离线内容包的机器级质量校验能力，确保所有由人工、Claude Code、Antigravity 或 Codex 生成的课标树、学习资料、互动题库、副本、微课视频分镜与养成目录严格遵守 `content-spec/schemas/*.schema.json` 契约、引用闭环、儿童安全零外链红线及教学法底线。

## Requirements

### Requirement: 离线 JSON Schema 全量校验
校验工具 SHALL 在完全离线环境下加载 `content-spec/schemas/` 中的全部 8 份 Draft 2020-12 JSON Schema（`common.schema.json`、`pack-manifest.schema.json`、`curriculum-tree.schema.json`、`learning-material.schema.json`、`question-item.schema.json`、`dungeon.schema.json`、`video-lesson.schema.json`、`gamification-catalog.schema.json`），并对内容包内的 `pack.manifest.json` 及 `files` 声明的全部 JSON 文件执行严格校验。

#### Scenario: 合法黄金样例内容包全量通过
- **GIVEN** 本地目录 `content/packs/sh-2026-g1s1-starter/` 包含符合 Schema v1.0 的清单及全部内容文件
- **WHEN** 用户在断网环境下执行 `content-kit validate content/packs/sh-2026-g1s1-starter`
- **THEN** 校验器返回退出码 `0`
- **AND** 输出通过摘要（包含 unit、kp、material、question、dungeon、video、reward 数量统计）

#### Scenario: 清单声明文件缺失或字段不合 Schema 时报错退出
- **GIVEN** 内容包的 `pack.manifest.json` 声明了一个不存在的文件路径，或某份 JSON 缺少必填字段/枚举越界
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码
- **AND** 报告中精确指出出错文件路径、JSON Pointer 路径及具体错误原因

#### Scenario: 支持 `--json` 机器可读报告输出
- **GIVEN** CI 或多 Agent 自动化脚本调用校验器
- **WHEN** 执行 `content-kit validate <pack-dir> --json`
- **THEN** 标准输出返回单一合法 JSON 对象，包含 `valid` 布尔值、`pack_id`、`stats` 与结构化 `errors[]` / `warnings[]` 数组

### Requirement: 跨文件实体引用闭环与题型答案一致性校验
校验工具 SHALL 构建包内实体索引（`unit_id`、`kp_id`、`material_id`、`question_id`、`dungeon_id`、`video_id`、`reward_id`、`companion_id`），验证全部跨文件引用均可解析，并验证 11 种互动题型的 `answer.value` 与 `interaction` 结构一致；若内容包声明 `dependencies`，SHALL 允许明确标注为外部依赖包提供的引用，但未声明依赖的悬空引用 MUST 判定失败。

#### Scenario: 悬空知识点或题目引用被拦截
- **GIVEN** 某副本的 `challenge_source.question_ids` 引用了包内不存在的 `question_id`，或某题目引用了不存在的 `kp_id`
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码并定位具体悬空引用 ID 与所在文件

#### Scenario: 互动题答案与交互选项不匹配被拦截
- **GIVEN** 一道 `single_choice_visual` 题目的 `answer.value` 为 `"D"`，但 `interaction.options` 仅包含 `A`/`B`/`C`，或 `sorting_buckets` 的映射值指向不存在的 `bucket_id`
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码并指明题目 `question_id` 与答案不匹配明细

#### Scenario: 实体 ID 重复定义被拦截
- **GIVEN** 同一内容包内出现两个相同的 `question_id` 或 `kp_id`
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码并报告重复 ID 冲突位置

### Requirement: 儿童安全零外链、路径安全与教学防剧透校验
校验工具 SHALL 对内容包内全部文本与资源路径执行儿童安全与教学法门禁检查：严禁出现外部 URL（`http://`、`https://`、`www.`），严禁资源路径包含 `..` 路径穿越，严禁任何题目 `hint_ladder` 的 Level 1 或 Level 2 将 `reveals_final_answer` 设为 `true` 或在 L1/L2 文本中直接给出标准答案选项编号/最终数值结论；同时对 1–2 年级题目缺少 `voice_script` 或过长题干给出明确告警或报错。

#### Scenario: 运行时内容包包含外部链接或路径穿越被阻断
- **GIVEN** 任意内容包 JSON 文件（包括题干、提示、`external_refs.note` 或资源路径）出现 `https://example.com` 或 `assets/../secret.webp`
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码并标记安全违规类别为 `CHILD_SAFETY_URL` 或 `PATH_TRAVERSAL`

#### Scenario: L1/L2 提示梯剧透答案被阻断
- **GIVEN** 某道题目的 `hint_ladder` 中 `level: 1` 或 `level: 2` 设置了 `reveals_final_answer: true`，或在提示文本中包含“答案是 B”/“正确答案是 12”等直接泄底句式
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码并报告对应 `question_id` 与提示级别

#### Scenario: 低年级低文字与语音引导边界检查
- **GIVEN** 一道 `grade <= 2` 的题目题干超过 40 汉字且未提供 `pinyin_text`
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器在报告 `warnings[]` 中提示低龄阅读门槛风险（不阻塞合法 Schema，便于教研优化）

### Requirement: 微课视频分镜时间轴与屏幕文字预算校验
校验工具 SHALL 对 `videos/*.json` 校验分镜场景时间轴的连续性（首场景 `start_sec === 0`，相邻场景 `prev.start_sec + prev.duration_sec === next.start_sec`，总时长等于 `target_duration_sec`），校验每屏 `on_screen_text` 字符数不超过 `style_guide.max_on_screen_chars_per_scene`，并校验 `pause_check` 场景关联的 `pause_question_id` 存在。

#### Scenario: 微课分镜时间轴断层或超字数被拦截
- **GIVEN** 某微课视频分镜中相邻场景存在时间间隙或某屏 `on_screen_text` 超过 `max_on_screen_chars_per_scene`
- **WHEN** 执行 `content-kit validate <pack-dir>`
- **THEN** 校验器返回非零退出码并精确报告出错的 `video_id` 与 `scene_id`
