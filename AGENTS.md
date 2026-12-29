# Study Buddy（学伴冒险）— Agent Project Guide

本文件是 **Claude Code**、**Antigravity**、**OpenAI Codex** 及其他 AI 编程助手多人协作开发本仓库的统一入口规范（`CLAUDE.md` 通过 `@AGENTS.md` 自动继承本文件）。开始任何任务前，请先阅读本文件与对应的规则/文档。

---

## 1. 项目定位

打造一款**孩子自己能玩、愿意每天打开、覆盖上海小学 1–5 年级（五·四学制，沪教版 2026 体系）**的本地离线游戏化学习 APP。
核心体验不是“题库套皮”，而是 **「角色养成 + 日常任务 + 副本挑战」** 驱动的长期自主学习系统，完整覆盖 **预习、课后巩固、作业辅导、错题复习、习惯养成、综合素养** 六大场景。

---

## 2. 开发方式：全面采用 OpenSpec（Spec-Driven Development）

本项目**所有功能开发、工具链建设、架构调整与数据结构升级统一走 OpenSpec 单一工作流**（`schema: spec-driven`），不再另设独立的 ADR 流程或繁琐的阶段编号体系。

### 2.1 OpenSpec 三大目录职责

- `openspec/specs/`：**已实现并验收**的系统行为规格（唯一事实来源）。
- `openspec/changes/<change-name>/`：进行中的单个变更，包含 4 类标准产物：
  - `proposal.md` — 为什么做、做什么、范围边界（In/Out of Scope）与可运行验收标准
  - `specs/<capability>/spec.md` — 可测试的需求与 Given/When/Then 场景
  - `design.md` — 技术方案、架构决策（**选型理由、备选方案、风险缓解直接写在这里**，全局性基线同步维护在 `docs/ARCHITECTURE.md`）
  - `tasks.md` — 小步可验证的任务清单与逐项验证命令
- `openspec/changes/archive/`：已完成变更的归档目录，天然保存历史技术决策与设计脉络。

### 2.2 标准执行流（严禁跳过规划直接大段写业务代码）

1. **探索澄清（复杂/不确定需求可选）**：`openspec-explore`
2. **提出变更（规划边界）**：`openspec-propose` — 在 `openspec/changes/<name>/` 生成完整 4 件套。**规划阶段只产出规格与设计，不写业务代码，等待用户/团队审阅确认。**
3. **小步实施与测试**：`openspec-apply-change` — 严格按 `tasks.md` 逐步实现、写关键测试、每次改动后运行真实校验并勾选完成项。
4. **验证与归档**：`openspec-archive-change` — 全部测试与校验通过后，将增量规格合入 `openspec/specs/` 并归档该变更。

### 2.3 三端触发方式与常用检查命令

- **Claude Code / Antigravity**：`/openspec-explore`、`/openspec-propose`、`/openspec-apply-change`、`/openspec-update-change`、`/openspec-archive-change`
- **OpenAI Codex**：`$openspec-explore`、`$openspec-propose`、`$openspec-apply-change`、`$openspec-update-change`、`$openspec-archive-change`
- **常用 CLI 校验命令**：
  - `openspec list` — 查看当前进行中的变更
  - `openspec list --specs` — 查看已落地的全部主规格
  - `openspec status --change "<name>"` — 查看单个变更进度
  - `openspec validate --all` — 校验全部规格与变更格式
  - `node scripts/harness/check-harness.mjs` — 校验三端（Claude Code / Antigravity / Codex）规则、Skills、Hooks 与 MCP 零漂移

---

## 3. 不可违背的红线（Hard Constraints）

1. **儿童安全零妥协**：严禁账号/登录体系、严禁社交/聊天/公共排行榜、严禁广告、严禁内购/支付、严禁外跳网页链接或联网 WebView。
2. **本地优先与完全离线**：所有教材内容、题目、音视频与学习记录必须离线可用；进度持久化在本地数据库，支持家长导出/导入本地备份文件。
3. **安卓平板优先，儿童独立可用**：低文字门槛、大按钮（触控热区 >= 56dp）、语音/动画引导、正向激励；家长配置/报告/备份须通过家长门禁（Parent Gate）。
4. **内容与引擎严格分离**：所有课标、学习资料、题目、副本、视频分镜、养成目录均以声明式数据存放在 `content/`，遵守 `content-spec/schemas/*.schema.json`；**禁止在应用源码中硬编码题目或学科内容**。
5. **拒绝过度工程**：单体本地应用；严禁微服务、独立后端服务或复杂云架构。
6. **先定方案再写代码**：技术选型与重大架构决策必须先在 OpenSpec `design.md` 中说明选型理由、备选方案与风险并经确认，再进入 `apply` 实现。
7. **小步里程碑 + 强制验证**：每个 OpenSpec 变更必须可运行、可验收；核心逻辑必须配关键测试，每次改动后运行验证并如实回报结果。

---

## 4. 仓库结构地图

```text
study_buddy/
├── AGENTS.md                        # 本文件：Claude Code / Antigravity / Codex 统一入口规范
├── CLAUDE.md                        # Claude Code 入口（@AGENTS.md 继承）
├── .mcp.json                        # Claude Code 项目级 MCP 配置
├── openspec/
│   ├── config.yaml                  # OpenSpec 全局约束、产物规则与执行指引
│   ├── specs/                       # 已实现并归档的系统行为规格（唯一事实来源）
│   └── changes/                     # 正在规划/实施的变更（archive/ 保存历史决策与设计）
├── .agents/                         # 唯一规则/Skill 源头 + Antigravity/Codex 原生目录
│   ├── hooks.json                   # Antigravity 生命周期 Hooks
│   ├── mcp_config.json              # Antigravity MCP 配置
│   ├── rules/study-buddy-*.md       # 项目级细粒度规则（源头，同步至 .claude/rules/）
│   └── skills/                      # OpenSpec + study-buddy-* 项目 Skills（源头）
├── .claude/                         # Claude Code 原生目录（settings.json Hooks + 同步后的 rules/skills）
├── .codex/                          # OpenAI Codex 原生目录（config.toml + hooks.json）
├── scripts/harness/                 # 跨三端共享 Hook 引擎 + sync-harness.mjs / check-harness.mjs
├── docs/
│   ├── ARCHITECTURE.md              # 总体框架、已确认技术选型、领域模型与安全设计
│   ├── GAME_DESIGN_AND_PRODUCTION.md# AI游戏开发11模块裁剪版：核心循环、数值平衡、2D美术/动画/手感/音频/PCG/跑测
│   ├── ROADMAP.md                   # M0–M5 可运行里程碑与 OpenSpec 推进清单
│   └── AGENT_COLLABORATION.md       # 多人 × Claude Code / Antigravity / Codex 协同与 Harness 指南
├── content-spec/                    # 跨平台内容/题库/资料/视频生产标准（核心契约）
│   ├── README.md                    # 总览、目录规范、命名规范与质量门禁
│   ├── SHANGHAI_REFERENCE_SOURCES.md# 上海小学权威参考源（cn-math-taxonomy 沪教映射、CC BY-NC 4.0 合规与转化流）
│   ├── PEDAGOGY_AND_CURRICULUM.md   # 沪教版2026五四制课标映射、六大场景与教学法标准
│   ├── QUESTION_AND_GAMEPLAY_SPEC.md# 11种儿童互动题型、3级提示梯、错因诊断标准
│   ├── STORY_AND_GAME_MODE_SPEC.md  # 《星光群岛》5岛世界观、分支对话剧场、5大轻游戏外壳与互动树屋标准
│   ├── RPG_PETS_FORGE_SHOP_SPEC.md  # 3阶段进化宠物、5大装备槽位、100%成功铁匠铺与纯星尘星光商城标准
│   ├── VIDEO_AND_AUDIO_SPEC.md      # 微课视频分镜脚本、TTS语音与离线封装标准
│   └── schemas/*.schema.json        # 10份 Draft 2020-12 JSON Schema 机器校验契约
└── content/
    └── packs/
        └── sh-2026-g1s1-starter/    # 沪教版2026一年级上册黄金样例内容包（含剧情、铁匠铺与商城）
```

---

## 5. 内容 / 题库 / 资料 / 剧情 / RPG 生成速查（供三端内容生产）

当用户让你生成新年级/单元的**学习资料、题库、副本、剧情剧场、装备/铁匠铺/商城或微课视频分镜**时（可激活 `study-buddy-content-author` 与 `study-buddy-pack-qa` Skills）：

1. **先读标准与参考源**：阅读 `content-spec/README.md`、`content-spec/SHANGHAI_REFERENCE_SOURCES.md`（可参考开源知识图谱 `cn-math-taxonomy` 的沪教版五四制映射与先修链，严禁照抄原题、必须儿童游戏化重构）、`content-spec/STORY_AND_GAME_MODE_SPEC.md`、`content-spec/RPG_PETS_FORGE_SHOP_SPEC.md`、各子规范及 `.agents/rules/study-buddy-content-authoring.md`。
2. **参考黄金样例**：以 `content/packs/sh-2026-g1s1-starter/` 为格式、语气与结构模板。
3. **严格对齐 Schema**：所有 JSON 必须通过 `content-spec/schemas/*.schema.json`（全部 10 份 Schema）及 `node tools/content-kit/bin/content-kit.mjs validate` 校验，所有引用 ID（`kp_id`、`material_id`、`question_id`、`video_id`、`reward_id`、`island_id`、`story_id`、`recipe_id`、`shop_item_id`）必须闭环存在。
4. **严守教学与安全底线**：
   - 所有素材路径必须为内容包内相对路径（`assets/...`），禁止出现 `http://`、`https://` 或 `www.`。
   - 作业辅导与练习题的 3 级 `hint_ladder` 前两级严禁泄露答案。
   - 剧情分支必须构成有向无环图（无死循环）且每条分支可达 `is_ending: true`；铁匠铺强制 `guaranteed_success: true`；星光商城强制纯星尘明码标价（零真钱、零盲盒、零广告解锁）。
   - 1–2 年级题干与剧情台词简洁、配拼音/慢速语音朗读脚本（`voice_script`），避免成人化长段文字。

---

## 6. 多人 × 三端 Agent 协作约定

- 详细三端配置与交接流程见 [docs/AGENT_COLLABORATION.md](docs/AGENT_COLLABORATION.md)。
- 修改任意项目规则或自定义 Skill 请仅改 `.agents/` 源头，然后运行 `node scripts/harness/sync-harness.mjs && node scripts/harness/check-harness.mjs`。
- 任何 Agent 修改文件前先确认 `git status` 与 `openspec list`，避免多人/多端同时修改同一个 OpenSpec change 或同一批内容包文件。
- 不依赖聊天记忆传递决策：所有功能规格、架构方案与任务状态统一沉淀在 `openspec/` 与 `docs/ARCHITECTURE.md`。
- 提交前必须执行对应校验并附上真实命令结果。
