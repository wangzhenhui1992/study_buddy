# 多人 × 三端 Agent（Claude Code / Antigravity / Codex）协同开发指南

本仓库面向多人协作，**原生、零漂移地同时支持 Claude Code、Antigravity 与 OpenAI Codex**，全部基于同一套 OpenSpec 工作流与共享 Harness 引擎。

---

## 1. 三端 Harness 统一架构（单一事实来源）

为防止三端规则、Skills 和 Hooks 各自漂移，仓库坚持 **「`.agents/` + `AGENTS.md` + `scripts/harness/` 为唯一源头，自动同步并机器校验」**：

| 层级 | 唯一事实来源（仅改这里） | Antigravity | Claude Code | OpenAI Codex |
|---|---|---|---|---|
| **顶层入口** | `AGENTS.md` | 自动加载 `AGENTS.md` | `CLAUDE.md`（`@AGENTS.md` 自动引入） | 自动加载 `AGENTS.md` |
| **项目 Rules** | `.agents/rules/study-buddy-*.md` | 原生加载 `.agents/rules/` | `.claude/rules/study-buddy-*.md`（同步拷贝） | `AGENTS.md` 索引 + `SessionStart` 注入 |
| **OpenSpec Skills** | `openspec init --scope project --tools antigravity,claude,codex` | `.agents/skills/openspec*` | `.claude/skills/openspec*` | `.agents/skills/openspec*`（原生发现） |
| **自定义项目 Skills** | `.agents/skills/study-buddy-*/` | `.agents/skills/study-buddy-*/` | `.claude/skills/study-buddy-*/`（同步拷贝） | `.agents/skills/study-buddy-*/`（原生发现） |
| **生命周期 Hooks** | `scripts/harness/hooks/*.mjs`（零依赖 Node 22） | `.agents/hooks.json`<br>+ `.agents/plugins/rtk/hooks.json` | `.claude/settings.json` | `.codex/hooks.json` |
| **MCP Servers** | 共享声明（`context-mode` 等） | `.agents/mcp_config.json` | `.mcp.json` | `.codex/config.toml` |
| **个人本地覆盖（不入库）** | — | `~/.gemini/config/` | `.claude/settings.local.json`<br>`CLAUDE.local.md` | `.codex/local.toml` |

> **为什么不用软链同步 `.claude/rules/` 与 `.claude/skills/study-buddy-*`？**
> 多人协作可能混用 Windows / macOS / Linux；Git 软链在 Windows 默认配置下常退化为纯文本文件，导致 Claude Code 规则失效。采用 `node scripts/harness/sync-harness.mjs` 同步 + `node scripts/harness/check-harness.mjs` 校验，三操作系统零坑。

---

## 2. 团队成员首次上手步骤（按工具）

克隆仓库后，所有协作者均可执行一次环境校验：

```bash
node scripts/harness/check-harness.mjs
openspec list
```

- **使用 Antigravity**：云端 VM 由 `.agents/environment.json` 自动运行 `.agents/setup.sh`；本地使用自动加载 `AGENTS.md`、`.agents/rules/`、`.agents/skills/`、`.agents/hooks.json` 与 `.agents/mcp_config.json`。
- **使用 Claude Code**：在仓库根目录打开后信任工作区即可自动激活 `CLAUDE.md`、`.claude/rules/`、`.claude/skills/`、`.claude/settings.json`（Hooks + `.env` 读保护）与 `.mcp.json`。如本地未装 `rtk`，Hook 会自动无痛跳过，不阻塞任何命令。
- **使用 OpenAI Codex**：打开仓库并信任项目后，运行 `/hooks`（或在 Codex Desktop 的 `Settings > Hooks`）审阅并信任 `.codex/hooks.json` 即可激活三端一致的儿童安全/防破坏护栏与 `.codex/config.toml` MCP 配置。

> **修改规则 / Skill / Hook 后的必做动作**：
> 1. 仅编辑 `.agents/rules/study-buddy-*.md`、`.agents/skills/study-buddy-*/` 或 `scripts/harness/hooks/*.mjs`。
> 2. 运行 `node scripts/harness/sync-harness.mjs` 同步到 `.claude/`。
> 3. 运行 `node scripts/harness/check-harness.mjs` 确认三端零漂移且全部 Hook 自测通过后再提交。

---

## 3. 内置共享 Hooks 护栏清单

三端全部接入同一套 `scripts/harness/hooks/`：

1. **`SessionStart`（`session-context.mjs`）**：会话启动与上下文压缩后自动注入活跃 OpenSpec 变更列表与核心安全红线。
2. **`PreToolUse`（`guard-pre-tool.mjs`）**：
   - 拦截往 `content/packs/**/*.json` 写入任何外部 URL（`http://`/`https://`/`www.`）或 `assets/.../..` 路径穿越；
   - 拦截 `questions/*.json` 中 Level 1 / Level 2 提示设置 `reveals_final_answer: true`；
   - 拦截写入 `.env` 或疑似真实密钥 Token；
   - 拦截多人协作高危命令（`rm -rf /`、`rm -rf .git`、`git push --force`、`git reset --hard`）。
3. **`PostToolUse`（`post-content-edit.mjs`）**：修改 `content/packs/**/*.json` 后毫秒级自动校验 JSON 语法与零外链。
4. **Token 压缩加速（`rtk-graceful.mjs`）**：装有 `rtk` 时自动调用 `rtk hook <harness>`，未安装时静默放行。

---

## 4. 推荐多人与多 Agent 分工（交叉复核避免盲区）

| 工作流 | 主力推荐 | 交叉审查 / 验证 |
|---|---|---|
| **OpenSpec 需求规划与架构设计** | 任意协作者（先 `openspec-propose`） | 团队评审确认后再 `openspec-apply-change` |
| **Flutter 平板端与核心引擎开发** | Antigravity / Claude Code / 配好 Flutter 的 Codex | 另一位协作者或不同模型执行 Code Review 与补边界单测 |
| **内容工具链 (`tools/content-kit/`)** | 任意三端（纯 Node.js 22） | 互跑单测与畸形内容包对抗测试 |
| **批量资料 / 题库 / 副本 / 视频分镜生产** | **三端可按不同 `pack_id` 并行生产**（激活 `study-buddy-content-author` Skill） | 另一端激活 `study-buddy-pack-qa` Skill 做交叉事实核验与防剧透抽检 |
| **多媒体资产生成（配音 / 插画 / 微课渲染）** | Antigravity 或本地生成脚本 | 核验分辨率、`-16 LUFS` 响度、时长与体积上限 |

---

## 5. 多人并发防冲突与交接协议

1. **一分支一 Change**：每个 OpenSpec 变更对应独立 Git 分支（如 `feat/m0-content-kit`、`content/sh-2026-g2s1-math`），禁止多人同时改写同一个 `openspec/changes/<name>/`。
2. **内容包目录隔离**：不同年级/学科按独立 `content/packs/<pack_id>/` 目录并行产出，互不冲突。
3. **交接落盘不靠口头**：
   - 更新 `openspec/changes/<name>/tasks.md` 完成状态；
   - 架构与技术决策写入对应 OpenSpec 变更的 `design.md`（全局框架变动同步更新 `docs/ARCHITECTURE.md`）；
   - PR/提交说明附上真实跑通的验证命令（含 `node scripts/harness/check-harness.mjs`、`openspec validate --all` 与对应测试结果）。

---

## 6. 给 Claude Code / Antigravity / Codex 下达内容生产任务的参考指令

### 模板 A：生成一个新单元的完整学习资料 + 题库 + 副本
> 请使用 `study-buddy-content-author` Skill，先参考 `content-spec/SHANGHAI_REFERENCE_SOURCES.md` 与 `cn-math-taxonomy` 的沪教版映射（`data/mappings/hujiao-*.json`）核对单元知识点与先修关系（保留 `external_refs` 溯源 ID，严禁照抄原题、必须儿童游戏化改写），并以黄金样例 `content/packs/sh-2026-g1s1-starter/` 为模板，在 `content/packs/sh-2026-g2s1-math-u1/` 生成【沪教版 2026 五四制 · 二年级上册 · 数学第一单元】内容包，包含：
> 1. `pack.manifest.json` 与 `curriculum.json`（覆盖本单元 3–5 个核心知识点）
> 2. 每个知识点 1 张预习导学卡（`materials/`）
> 3. 每个知识点 6 道互动题（覆盖预习/巩固/作业辅导/易错巩固，使用至少 4 种儿童互动题型，带 3 级不剧透提示梯、错因标签与语音朗读脚本）
> 4. 1 个主线副本 + 1 个单元 Boss 挑战（`dungeons/`）
> 完成后必须使用 `study-buddy-pack-qa` Skill 跑通全部 JSON Schema 校验、跨文件引用校验、安全无外链扫描以及逐题答案验算。

### 模板 B：生成一节微课视频的脚本与分镜
> 请严格按照 `content-spec/VIDEO_AND_AUDIO_SPEC.md` 与 `content-spec/schemas/video-lesson.schema.json`，参考 `content/packs/sh-2026-g1s1-starter/videos/g1s1-math-u1-add10-video.json`，为知识点 `sh54.g2.s1.math.u1.kp01` 生成一节 90–120 秒的微课分镜 JSON（状态 `storyboard_ready`），包含 4 拍结构、每屏 <= 15 字字幕、完整温和口播稿、视觉画面提示词及 1 道中段暂停互动小问，并通过 Schema 校验。
