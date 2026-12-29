# Study Buddy（学伴冒险）— Claude Code Entry

@AGENTS.md

---

## Claude Code 专属 Harness 说明

- **项目规则**：`.claude/rules/study-buddy-*.md` 由唯一事实源 `.agents/rules/study-buddy-*.md` 自动同步生成，请勿直接编辑 `.claude/rules/` 下的副本；修改规范请编辑 `.agents/rules/study-buddy-*.md` 后运行 `node scripts/harness/sync-harness.mjs`。
- **OpenSpec 与项目 Skills**：位于 `.claude/skills/`（包含 `openspec-*` 及 `study-buddy-content-author`、`study-buddy-pack-qa`）。
- **团队共享 Hooks**：位于 `.claude/settings.json`（调用跨三端共享引擎 `scripts/harness/hooks/*.mjs --harness claude`），强制拦截内容包外链、L1/L2 提示剧透、密钥泄露与高危破坏性 Git 命令；个人本地偏好请放 `.claude/settings.local.json`（已 gitignore）。
- **MCP 配置**：位于根目录 `.mcp.json`（与 `.agents/mcp_config.json`、`.codex/config.toml` 保持对齐）。
- **多人协作防漂移校验**：修改任意规则、Skill 或 Hook 配置后，请运行：
  ```bash
  node scripts/harness/check-harness.mjs
  ```
