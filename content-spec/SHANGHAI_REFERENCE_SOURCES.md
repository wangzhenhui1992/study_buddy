# 上海小学教研与知识图谱权威参考源（Shanghai Reference Sources）

本文件记录 Study Buddy 内容生产（供 Codex、Antigravity 与人工教研）可引用的权威上海小学教育参考数据源、覆盖范围、许可边界以及将其转化为儿童游戏化内容包的标准流水线。

---

## 1. 核心开源知识图谱：`cn-math-taxonomy`

- **仓库地址**：https://github.com/xiaoyang111222/cn-math-taxonomy
- **开源协议**：**CC BY-NC 4.0**
  - **合规边界**：个人学习、家庭自用、教学与非商业研究可免费使用，**必须保留署名**；严禁未经授权用于任何商业收费 App/课程。Study Buddy 坚持零内购、零广告、纯家庭个人自用，完全契合其非商业使用边界；若未来转向任何商业发行，必须先取得原作者商业授权或替换为独立自研数据。
  - **儿童安全边界**：外部 GitHub 链接**仅允许写在开发/教研文档中**，严禁写入 `content/packs/` 运行时 JSON（运行时仅记录纯标识 `external_refs: [{ "source": "cn-math-taxonomy", "ref_id": "cnm_p010" }]`）。

### 1.1 数据规模与对 Study Buddy 的可用模块

核对基线为肖杨维护的 [64a1614](https://github.com/xiaoyang111222/cn-math-taxonomy/tree/64a16147a8e5def12e77d294da428a672781e772)。`topics.json` 实有 4,447 个知识点，`dependencies.json` 有 7,117 条先修边，分别包含 `hard` 和 `soft`。实际计数取自固定版本的数据文件。[目录核验与范围](../docs/TEXTBOOK_ALIGNMENT.md)按分册列出可追溯条目。

| 学伴学科 | 上游学段范围 | 用于上海小学五四学制的证据 |
| --- | --- | --- |
| 数学 `math` | 小学 1–6 年级 304 点、497 条直接先修边 | `data/mappings/hujiao-math.json` 195 项。上游注明七册新版目录 55 个单元，其中有落点的 44 个单元共 171 项。三下、四下、五下暂按二期课改旧版，共 8 个单元 24 项，保留过渡标记。 |
| 英语 `english` | 小学 3–6 年级 287 点、389 条直接先修边 | `data/mappings/hujiao-english.json` 46 项。三上 21 项、四上 25 项，只作主题对照。上游提及五上目录但没有该册可核查的知识点映射。其他册不能从人教版推定沪教单元。 |
| 语文 `chinese` | 小学 1–6 年级 494 点、656 条直接先修边 | 一至五年级 407 点，分布于 80 个统编通用单元。可以按同册代表性能力编写原创练习。 |
| 综合素养 `literacy` | 一至五年级科学 206 点，道德与法治 138 点 | 分别按 28 个教科版科学单元和 39 个统编道德与法治单元作主题参考。其他跨科内容没有同册证据时按原创拓展处理。 |

两份沪教表均为草案。知识点编号与教材单元分开计数。旧版 `hujiao_math.example.json` 为占位样例，禁止作为来源。若学科有沪教映射，优先使用映射中的学期和单元。通用 `topics` 的年级、学期和章节可与上海目录不同。

### 1.2 沪教版五·四学制一年级上册数学官方新版单元参考（摘自 `hujiao-math.json`）

| 单元序号与官方单元名 | 对应 `cn-math-taxonomy` 知识点 ID 样例 |
|---|---|
| `1 我是小学生` | `cnm_p022`（找一找、分一分） |
| `2 认识图形` | `cnm_p014`, `cnm_p254`, `cnm_p023`, `cnm_p024` |
| `3 10 以内的数` | `cnm_p001`（1–5 认识）, `cnm_p002`（5 以内比大小）, `cnm_p003`（几和第几）, `cnm_p004`（5 以内分与合）, `cnm_p005`（0 的认识）, `cnm_p008`（6–10 认识）, `cnm_p009`（10 以内比较） |
| `4 10 以内数的加减法` | `cnm_p006`（5 以内加法）, `cnm_p007`（5 以内减法）, `cnm_p010`（10 以内加法）, `cnm_p011`（10 以内减法）, `cnm_p012`（连加连减）, `cnm_p013`（加减混合）, `cnm_p253`（用加减法解决问题） |
| `5 20 以内的数` | `cnm_p016`, `cnm_p017`, `cnm_p292` |
| `6 20 以内数的加减法（一）` | `cnm_p018`–`cnm_p021`, `cnm_p251`, `cnm_p252`, `cnm_p290` |

---

## 2. Codex / Antigravity 接入 `cn-math-taxonomy` 的标准工作流

该仓库内置零依赖 Node.js MCP Server（`mcp/`），支持 `search_topics`、`get_topic`、`get_questions` 三个只读查询工具；也可通过只读拉取 `data/` JSON 查阅。

### 强制原则：「参考骨架 + 游戏化重构」，严禁生搬硬套

Agent 在基于 `cn-math-taxonomy` 生成 Study Buddy 内容包时，必须执行以下 5 步转化，**禁止把外部诊断题库原文直接照抄为儿童题目**：

1. **查映射定单元**：先读 `data/mappings/hujiao-math.json` / `hujiao-english.json`，确认目标年级、学期与官方新版单元名；若条目含 `provisional` 或标记 `draft`，在 `pack.manifest.json` 的 `edition_note` 中如实注明待纸质教材复核。
2. **迁图谱留溯源**：将目标知识点映射为 Study Buddy 规范 `kp_id`，保留 `prerequisites`（硬先修）与 `soft_prerequisites`（软先修），并在 `external_refs` 写入 `{"source": "cn-math-taxonomy", "ref_id": "<topic_id>"}` 实现双向可追溯。
3. **游戏化改写**：把偏文本/考试风的诊断题改写为符合 `QUESTION_AND_GAMEPLAY_SPEC.md` 的 11 种儿童互动玩法（连线、分类投篮、点选词块、分步引导、听音选图等），控制低年级字数，配齐 `pinyin_text` 与 `voice_script`。
4. **补齐教学灵魂**：逐题编写**3 级不剧透提示梯（`hint_ladder`）**、针对具体干扰项的温暖**错因诊断（`error_diagnosis`）**、以及预习导学卡（`materials/`）和微课分镜（`videos/`）。
5. **独立验算与复核**：`cn-math-taxonomy` 仓库作者明确提示“先修关系与部分册次目录仍需一线审核、英语等部分题目未经盲解复核”。因此 Codex / Antigravity 生成后必须独立验算每道算式、核对拼音/英语语法，并跑通全套 JSON Schema 与引用完整性校验。

---

## 3. 其他上海本地官方核对参考渠道（仅限教研核对阶段）

- **国家中小学智慧教育平台**：核对最新审定的五·四学制教材封面与单元目录。
- **上海智慧教育平台 / 上海教育出版社官方书目**：核对沪教版小学数学、英语及配套音频/练习册的学期编排。
- **上海市义务教育课程实施方案与生活常识标准**：用于综合素养主题（如上海生活垃圾四分类规范、城市交通安全、本土历史地理与节气文化）。
