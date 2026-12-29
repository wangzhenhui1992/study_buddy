# Proposal

## Why

Study Buddy（学伴冒险）坚持内容与引擎严格分离，且后续将由多人通过 Claude Code、Antigravity 与 Codex 并行生产沪教版 2026（小学 1–5 年级）学习资料、互动题库、副本与微课视频分镜。在编写 Flutter 移动端应用代码之前，我们需要先落地里程碑 **M0** 的官方内容校验与离线打包工具链 `tools/content-kit/`，让任何人在任意仅装有 Node.js 22 的环境中都能一键完成内容包的机器验收与 `.sbp` 离线打包，彻底堵住外链、错误引用、畸形题型或 L1/L2 提示剧透流入内容库的风险。

## What Changes

- **对应里程碑**：`M0`（见 `docs/ROADMAP.md` 与 `docs/ARCHITECTURE.md` 已确认技术选型）。
- **新增 `tools/content-kit/`（Node.js 22 CLI）**：
  - 提供 `validate <pack-dir>` 命令：执行 Draft 2020-12 JSON Schema 校验（引用 `content-spec/schemas/*.schema.json`）、清单文件存在性检查、跨文件 ID 引用闭环检查、11 种互动题型答案一致性检查、儿童安全零外链/防路径穿越扫描、3 级提示梯 L1/L2 防剧透规则检查、微课视频时间轴连续性与屏幕字数检查，支持人类可读与 `--json` 机器可读输出。
  - 提供 `package <pack-dir> --out <file.sbp>` 命令：在强制先通过 `validate` 的前提下，生成带文件清单与 SHA-256 校验和的确定性 `.sbp`（标准 ZIP）离线内容包。
  - 提供 `verify-sbp <file.sbp>` 命令：离线校验 `.sbp` 归档完整性、SHA-256 摘要与内置内容包合法性（为后续 M4 安卓平板导入提供一致契约）。
- **新增自动化测试套件**：覆盖黄金样例包 `content/packs/sh-2026-g1s1-starter/` 全量通过，以及缺字段、悬空 `kp_id`/`question_id`/`reward_id`、外链注入、路径穿越、L1/L2 提示剧透、损坏 `.sbp` 摘要等负向对抗测试。
- **更新 `study-buddy-pack-qa` Skill 与文档引用**：将手写临时校验步骤切换为正式 `content-kit validate` 命令，并同步三端 Harness。

### Scope 边界

- **In Scope**：
  - `tools/content-kit/` CLI、核心校验/打包模块与自动化单测/集成测试。
  - 对 `content/packs/sh-2026-g1s1-starter/` 执行端到端校验与 `.sbp` 打包验真。
  - 更新 `study-buddy-pack-qa` Skill 中的校验命令指引。
- **Out of Scope**：
  - 不初始化 Flutter `app/` 工程代码（属于 M1）。
  - 不批量生产新年级/新学科题库内容或渲染 MP4/音频资产（属于后续内容生产与 M4/M5）。
  - 不引入联网校验、云端上传、账号体系或任何后端服务。

### 儿童安全与离线可用性检查

- 工具 100% 本地离线运行，校验与打包过程零网络请求、零外链依赖。
- 机械拦截内容包中的 `http://`、`https://`、`www.`、广告/付费敏感词与 `assets/.../..` 路径穿越。
- 机械拦截作业/练习题前两级提示（L1/L2）设置 `reveals_final_answer: true` 或直接泄露答案选项/数值的明显剧透模式。

### 可运行验收标准

1. `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 返回退出码 `0`，输出通过摘要（含单元、知识点、资料、试题、副本、微课、奖励统计）。
2. `node tools/content-kit/bin/content-kit.mjs package content/packs/sh-2026-g1s1-starter --out /tmp/sh-2026-g1s1-starter.sbp` 生成有效 `.sbp` 文件，且 `verify-sbp /tmp/sh-2026-g1s1-starter.sbp` 返回退出码 `0`。
3. 在 `tools/content-kit/` 下运行 `npm test` 全部单元测试与负向对抗测试绿灯通过。
4. `node scripts/harness/check-harness.mjs` 与 `openspec validate --all` 全部通过。

## Capabilities

### New Capabilities
- `content-pack-validation`: 离线内容包的 Schema、跨文件引用闭环、题型答案结构、儿童安全零外链、提示梯防剧透与微课分镜时间轴校验能力。
- `content-pack-packaging`: 将通过校验的内容包打包为带 SHA-256 完整性清单的离线 `.sbp` 归档并进行离线验真的能力。

### Modified Capabilities
<!-- 无已存在的主 specs 需要变更 -->

## Impact

- 新增目录：`tools/content-kit/`（`package.json`、`bin/content-kit.mjs`、`src/`、`test/`）。
- 依赖变更：`tools/content-kit/package.json` 引入最小化依赖（`ajv` Draft 2020-12 与轻量 ZIP 打包/解包库或内置标准库实现，保持零重型框架）。
- 关联契约：严格消费 `content-spec/schemas/*.schema.json`（不破坏既有 Schema v1.0）。
- 关联 Skill：更新 `.agents/skills/study-buddy-pack-qa/SKILL.md` 并通过 `scripts/harness/sync-harness.mjs` 同步至 `.claude/skills/`。
