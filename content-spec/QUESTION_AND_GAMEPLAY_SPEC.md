# 互动题库、3 级提示梯与错因诊断标准

本规范与 `schemas/question-item.schema.json`、`schemas/dungeon.schema.json` 一一对应。核心目标：**让孩子像玩益智小游戏一样完成真学习，而不是对着冷冰冰的 A/B/C/D 试卷刷题。**

---

## 1. 11 种标准互动玩法模板（`gameplay_type`）

引擎按 `gameplay_type` 渲染交互舞台。作者（Codex/Antigravity）必须按下列契约填写 `interaction` 与 `answer.value`：

| `gameplay_type` | 中文玩法 | 适用学科与场景 | `interaction` 必填字段 | `answer.value` 格式 |
|---|---|---|---|---|
| `single_choice_visual` | 图文大按钮单选 | 全学科基础识别、概念理解 | `options` (2–4 项，带图或大字) | 字符串：正确 `option.id`（如 `"B"`） |
| `multi_choice_visual` | 图文多选 | 3–5 年级分类归纳、多条件判断 | `options` (3–6 项) | 字符串数组：正确 `option.id` 列表（如 `["A","C"]`） |
| `true_false_visual` | 是非判断小闯关 | 预习小测、安全常识、易混概念辨析 | `options`（固定 `T`/`F` 两项） | 字符串：`"T"` 或 `"F"` |
| `matching_pairs` | 连线配对 | 语文（字-图/词-拼音）、英语（词-图）、数学（算式-得数） | `pairs` (2–6 对 `left_id`/`right_id`) | 对象映射：`{"L1":"R1","L2":"R2"}` |
| `sorting_buckets` | 分类投篮/分拣 | 垃圾分类、声母/韵母、单数/双数、词性分类 | `buckets` (2–4 篮) + `bucket_items` | 对象映射：`{"item_id":"bucket_id"}` |
| `ordering_sequence` | 排序拼接 | 造句排词、数序排列、故事发生顺序、解题步骤 | `sequence_items` (2–8 项) | 字符串数组：正确顺序的 `item_id` 列表 |
| `fill_blank_tiles` | 点选词块/数字块填空 | 免打字口算填空、古诗/成语填空、英语短句补全 | `template_text`（用 `___` 标空）+ `tile_bank` | 字符串数组：按空顺序填入的 `option.id` |
| `audio_listen_pick` | 听音选图/选词 | 英语听说、语文拼音声调辨析（必配 `prompt.listen_audio`） | `options` (2–4 项) | 字符串：正确 `option.id` |
| `speak_repeat` | 语音跟读打卡 | 英语单词句型跟读、古诗/儿歌朗读（支持录音自评） | `target_utterance` (`VoiceScript`) | 字符串：目标跟读文本（供展示与核对） |
| `step_by_step_guided` | 分步引导闯关 | **作业辅导核心模板**、数学应用题、阅读推理 | `steps` (2–5 步，每步含选项与提示) | 字符串数组：每步正确 `option.id` |
| `spot_and_tap` | 图文找茬/点数指认 | 1–2 年级数数、几何图形识别、安全隐患排查 | `hotspots` (坐标百分比 `x_pct`/`y_pct`) | 字符串数组：需点中的 `hotspot_id` 列表 |

---

## 2. 难度分级标准（`difficulty`: 1–5）

- **1（轻松起步）**：单一步骤、直接辨认或配对，用于预习与低年级信心建立。
- **2（课内基础）**：课本例题同等难度，覆盖核心概念直接应用。
- **3（熟练巩固）**：包含轻微情境变化或 1 个常见易错干扰项。
- **4（思维进阶）**：需要 2 步以上推理或跨知识点联系（如应用题、综合素养分析）。
- **5（Boss / 挑战拓展）**：单元综合压轴或高阶迁移，适合单元 Boss 战或学有余力挑战。

---

## 3. 3 级渐进提示梯规范（`hint_ladder` — 核心教学红线）

作业辅导与所有练习题都必须通过引导帮助孩子自己想出来，**绝对不能一键弹出答案**。

| 级别 | `kind` | `reveals_final_answer` | 编写标准 | 正面示例（题目：7 + 5 = ?） | 反面禁止示例 |
|---|---|---|---|---|---|
| **Level 1** | `direction` | 必须 `false` | 帮孩子抓住关键信息或选一个好方法 | “我们先看看 7 离 10 还差几，用凑十法会特别快哦！” | ~~“把 5 拆成 3 和 2，答案是 12。”~~ |
| **Level 2** | `method` | 必须 `false` | 拆解核心方法或给出关键中间桥梁，**仍留最后一步给孩子** | “7 加上 3 正好凑成 10！那 5 分出 3 给 7 以后，自己还剩下几呢？” | ~~“10 加 2 等于 12，选 B。”~~ |
| **Level 3** | `worked_step` | 可 `false` 或 `true`（优先 `false`） | 展示到最后一步前的完整算式/示范，让孩子做最后拍板 | “太棒了！现在已经变成 10 + 2 了，快点选出 10 加上 2 的结果吧！” | ~~“正确答案是 B，快点它吧。”~~ |

> **游戏体验约定**：在副本星级规则中，`hint_l1_penalty` 强制为 `false`——使用 L1 启发提示不扣满星，鼓励孩子主动思考而不是胡乱蒙题。

---

## 4. 错因标签规范（`error_diagnosis`）

每个 `error_tag` 采用 `snake_case` 小写英文，便于本地学情报告做“高频薄弱点”聚合。推荐基础词表（可按学科补充）：

- **数学**：`counting_off_by_one`（点数多1/少1）、`make_ten_split_error`（凑十拆分错误）、`carry_forgot`（忘记进位）、`borrow_forgot`（忘记退位）、`operation_sign_misread`（加减乘除看错符号）、`unit_confusion`（单位换算混淆）、`word_problem_relation_error`（应用题数量关系理解反了）
- **语文**：`pinyin_tone_confusion`（声调混淆）、`initial_final_confusion`（声母/韵母混淆）、`similar_char_confusion`（形近字混淆）、`homophone_confusion`（同音字混淆）、`stroke_order_error`（笔顺错误）、`sentence_order_error`（语序不通）
- **英语**：`sound_meaning_mismatch`（音义未对应）、`similar_word_confusion`（形近/音近词混淆）、`plural_singular_error`（单复数遗漏）、`pronoun_confusion`（人称代词混淆）
- **综合素养**：`safety_rule_gap`（安全常识盲区）、`cause_effect_reversal`（因果颠倒）、`category_boundary_error`（分类标准混淆）、`pattern_step_missed`（找规律漏看步长）

每条 `kid_feedback` 必须满足 **“肯定努力 + 温和指出哪里偏差 + 一句话小锦囊”**，严禁批评和否定性语言。

---

## 5. 副本设计规范（`dungeon.schema.json`）

- **关卡长度**：低年级单次副本 **3–6 题（约 4–8 分钟）**，中高年级 **5–8 题（约 6–12 分钟）**，确保碎片时间可完整通关。
- **错题副本模板（`mistake_dungeon_template`）**：`challenge_source.mode` 设为 `dynamic_mistakes`，引擎在运行时从 SQLite `mistake_records` 自动抽取到期错题生成迷雾关卡，无需硬编码 `question_ids`。
- **奖励克制与收集感**：掉落物（`guaranteed_drops` / `three_star_bonus_drops`）必须引用 `gamification-catalog` 中已定义的 `RewardId`，聚焦徽章、伙伴零食、装扮、小屋装饰与学习技能。
