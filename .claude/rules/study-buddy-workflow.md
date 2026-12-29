# Study Buddy — OpenSpec & Multi-Agent Workflow Rules

本仓库由多人及 **Claude Code、Antigravity、OpenAI Codex** 三端 Agent 共同开发，统一遵循 **OpenSpec 规格驱动工作流** 与共享 Harness 校验。

## 1. OpenSpec 单一工作流纪律

- **先规格、后代码**：所有新功能、工具链建设、架构调整与内容 Schema 升级必须先在 `openspec/changes/<change-name>/` 完成规划产物（`proposal.md`、`specs/`、`design.md`、`tasks.md`），经确认后再执行 `openspec-apply-change`。
- **规划边界不可越界**：执行 `openspec-propose` 或 `openspec-explore` 时禁止直接修改业务代码。
- **技术选型与架构决策内聚在 `design.md`**：凡涉及框架、本地存储、媒体方案、内容包格式升级等重要决定，直接在对应变更的 `design.md` 中写明选型理由、备选方案与风险缓解（全局性框架变动同步更新 `docs/ARCHITECTURE.md`），不额外维护独立 ADR 目录。
- **单一事实来源**：`openspec/specs/` 仅记录**已实现并验证**的系统行为；进行中的变更留在 `openspec/changes/`，已完成变更归档到 `openspec/changes/archive/` 作为决策与变更历史。

## 2. 里程碑粒度与交付标准

- 严格按 `docs/ROADMAP.md` 划分的里程碑（M0–M5）小步推进，每次 OpenSpec 变更聚焦单个可运行、可验收的切片。
- **禁止一次性倾倒巨大代码块**：单次变更保持模块边界清晰、diff 可审查。

## 3. 测试与验证强制门禁

- 核心领域逻辑（内容校验/打包、养成计算、任务触发、错题 SRS、副本结算、防沉迷计时、备份导出/导入）必须有单元测试，关键交互路径必须有组件/集成测试。
- **验证先于宣称完成**：每次代码、内容或 Harness 改动后，必须实际运行静态检查、自动化测试、内容包校验、`openspec validate --all` 或 `node scripts/harness/check-harness.mjs`；严禁在未运行验证或验证失败时宣称完成。

## 4. 多人 × 三端 Agent（Claude Code / Antigravity / Codex）协同规范

- 仅在 `.agents/rules/study-buddy-*.md`、`.agents/skills/study-buddy-*/` 与 `scripts/harness/hooks/` 修改规则、项目 Skills 与共享 Hook，改动后必须执行 `node scripts/harness/sync-harness.mjs && node scripts/harness/check-harness.mjs` 保证三端零漂移。
- 开始工作前先运行 `git status` 与 `openspec list`，确认没有进行中的冲突变更。
- 跨人/跨 Agent 交接必须把状态写入仓库（更新 `openspec/changes/<name>/tasks.md` 勾选状态、必要时同步 `docs/ARCHITECTURE.md` 或 `content-spec/`），不得依赖对话上下文隐式传递。
- 详细分工与接入步骤见 `docs/AGENT_COLLABORATION.md`。
