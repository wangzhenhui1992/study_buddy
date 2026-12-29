# Study Buddy（学伴冒险）— Agent Project Guide

本文件是 **Claude Code**、**Antigravity**、**OpenAI Codex** 及其他 AI 编程助手多人协作开发本仓库的统一入口规范（`CLAUDE.md` 通过 `@AGENTS.md` 自动继承本文件）。开始任何任务前，请先阅读本文件与对应的规则/文档。

---

## 1. 项目定位

打造一款**孩子自己能玩、愿意每天打开、覆盖上海小学 1–5 年级（五·四学制，沪教版 2026 体系）**的本地离线游戏化学习 APP。
核心体验不是“题库套皮”，而是 **「角色养成 + 日常任务 + 副本挑战」** 驱动的长期自主学习系统，完整覆盖 **预习、课后巩固、作业辅导、错题复习、习惯养成、综合素养** 六大场景。

---

## 2. 不可违背的红线（Hard Constraints）

1. **儿童安全零妥协**：严禁账号/登录体系、严禁社交/聊天/公共排行榜、严禁广告、严禁内购/支付、严禁外跳网页链接或联网 WebView。
2. **本地优先与完全离线**：所有教材内容、题目、音视频与学习记录必须离线可用；进度持久化在本地数据库，支持家长导出/导入本地备份文件。
3. **安卓平板优先，儿童独立可用**：低文字门槛、大按钮（触控热区 >= 56dp）、语音/动画引导、正向激励；家长配置/报告/备份须通过家长门禁（Parent Gate）。
4. **内容与引擎严格分离**：所有课标、学习资料、题目、副本、视频分镜、养成目录均以声明式数据存放在 `content/`，遵守 `content-spec/schemas/*.schema.json`；**禁止在应用源码中硬编码题目或学科内容**。
5. **拒绝过度工程**：单体本地应用；严禁微服务、独立后端服务或复杂云架构。
6. **先定方案再写代码**：技术选型与重大架构决策必须先说明选型理由、备选方案与风险并经用户确认，再进入代码实现。
7. **小步里程碑 + 强制验证**：按里程碑推进，每个里程碑必须可运行、可验收；核心逻辑必须配关键测试，每次改动后运行验证并如实回报结果。

---

## 3. 强制开发流程（OpenSpec-First）

本项目所有功能开发均采用 **OpenSpec（`schema: spec-driven`）** 工作流，OpenSpec 与项目 Skills 同时支持三端（`.agents/skills/` 供 Antigravity 与 Codex，`.claude/skills/` 供 Claude Code）：

1. **需求探索（可选）**：复杂或不确定的功能先走 `openspec-explore`。
2. **提出变更（规划边界）**：使用 `openspec-propose` 在 `openspec/changes/<change-name>/` 生成 `proposal.md`、`specs/`、`design.md`、`tasks.md`。**规划阶段不写业务代码，等用户确认方案后再实施。**
3. **实施变更**：获得确认后使用 `openspec-apply-change` 按 `tasks.md` 逐步实现与测试。
4. **验证与归档**：运行全部静态检查、测试与内容校验后，使用 `openspec-archive-change` 将变更规格合并到 `openspec/specs/` 并归档。

> 常用检查命令：
> - `openspec list` — 查看进行中的变更
> - `openspec status --change "<name>"` — 查看单个变更进度
> - `openspec validate --all` — 校验全部规格与变更格式
> - `node scripts/harness/check-harness.mjs` — 校验三端（Claude Code / Antigravity / Codex）规则、Skills、Hooks 与 MCP 零漂移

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
│   └── changes/                     # 正在规划或实施的 OpenSpec 变更
├── .agents/                         # 唯一规则/Skill 源头 + Antigravity/Codex 原生目录
│   ├── hooks.json                   # Antigravity 生命周期 Hooks
│   ├── mcp_config.json              # Antigravity MCP 配置
│   ├── rules/study-buddy-*.md       # 项目级细粒度规则（源头，同步至 .claude/rules/）
│   └── skills/                      # OpenSpec + study-buddy-* 项目 Skills（源头）
├── .claude/                         # Claude Code 原生目录（settings.json Hooks + 同步后的 rules/skills）
├── .codex/                          # OpenAI Codex 原生目录（config.toml + hooks.json）
├── scripts/harness/                 # 跨三端共享 Hook 引擎 + sync-harness.mjs / check-harness.mjs
├── docs/
│   ├── ARCHITECTURE.md              # 总体框架、技术选型论证、领域模型与安全设计
│   ├── GAME_DESIGN_AND_PRODUCTION.md# AI游戏开发11模块裁剪版：核心循环、数值平衡、2D美术/动画/手感/音频/PCG/跑测
│   ├── ROADMAP.md                   # M0–M5 可运行里程碑规划与验收标准
│   └── AGENT_COLLABORATION.md       # 多人 × Claude Code / Antigravity / Codex 协同与 Harness 指南
├── content-spec/                    # 跨平台内容/题库/资料/视频生产标准（核心契约）
│   ├── README.md                    # 总览、目录规范、命名规范与质量门禁
│   ├── SHANGHAI_REFERENCE_SOURCES.md# 上海小学权威参考源（cn-math-taxonomy 沪教映射、CC BY-NC 4.0 合规与转化流）
│   ├── PEDAGOGY_AND_CURRICULUM.md   # 沪教版2026五四制课标映射、六大场景与教学法标准
│   ├── QUESTION_AND_GAMEPLAY_SPEC.md# 11种儿童互动题型、3级提示梯、错因诊断标准
│   ├── VIDEO_AND_AUDIO_SPEC.md      # 微课视频分镜脚本、TTS语音与离线封装标准
│   └── schemas/*.schema.json        # Draft 2020-12 JSON Schema 机器校验契约
└── content/
    └── packs/
        └── sh-2026-g1s1-starter/    # 沪教版2026一年级上册黄金样例内容包
```

---

## 5. 内容 / 题库 / 资料 / 视频生成速查（供三端内容生产）

当用户让你生成新年级/单元的**学习资料、题库、副本或微课视频分镜**时（可激活 `study-buddy-content-author` 与 `study-buddy-pack-qa` Skills）：

1. **先读标准与参考源**：阅读 `content-spec/README.md`、`content-spec/SHANGHAI_REFERENCE_SOURCES.md`（可参考开源知识图谱 `cn-math-taxonomy` 的沪教版五四制映射与先修链，严禁照抄原题、必须儿童游戏化重构）、各子规范及 `.agents/rules/study-buddy-content-authoring.md`。
2. **参考黄金样例**：以 `content/packs/sh-2026-g1s1-starter/` 为格式、语气与结构模板。
3. **严格对齐 Schema**：所有 JSON 必须通过 `content-spec/schemas/*.schema.json` 校验，且所有引用 ID（`kp_id`、`material_id`、`question_id`、`video_id`、`reward_id`）必须闭环存在。
4. **严守教学与安全底线**：
   - 所有素材路径必须为内容包内相对路径（`assets/...`），禁止出现 `http://` 或 `https://`。
   - 作业辅导与练习题的 3 级 `hint_ladder` 前两级严禁泄露答案。
   - 1–2 年级题干简洁、配拼音/语音朗读脚本（`voice_script`），避免成人化长段文字。

---

## 6. 多人 × 三端 Agent 协作约定

- 详细三端配置与交接流程见 [docs/AGENT_COLLABORATION.md](docs/AGENT_COLLABORATION.md)。
- 修改任意项目规则或自定义 Skill 请仅改 `.agents/` 源头，然后运行 `node scripts/harness/sync-harness.mjs && node scripts/harness/check-harness.mjs`。
- 任何 Agent 修改文件前先确认 `git status` 与 `openspec list`，避免多人/多端同时修改同一个 OpenSpec change 或同一批内容包文件。
- 不依赖聊天记忆传递决策：所有架构决定写入 `docs/adr/` 或 `docs/ARCHITECTURE.md`，所有行为约定写入 `openspec/`。
- 提交前必须执行对应校验并附上真实命令结果。
