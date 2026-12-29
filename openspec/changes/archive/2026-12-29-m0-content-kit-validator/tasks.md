# Tasks

## 1. 模块脚手架与依赖准备

- [x] 1.1 在 `tools/content-kit/` 创建 `package.json`（ESM，声明 `ajv` 与 `fflate` 最小依赖及 `node --test` 脚本）并安装锁定 `package-lock.json`；验证：`cd tools/content-kit && npm ls --depth=0` 返回退出码 `0`。
- [x] 1.2 实现 `tools/content-kit/src/utils.mjs`（安全路径归一化、防路径穿越判断、UTF-8 JSON 读取与 SHA-256 计算）并配套单测 `tools/content-kit/test/utils.test.mjs`；验证：`node --test tools/content-kit/test/utils.test.mjs` 全部通过。

## 2. Draft 2020-12 Schema 与跨文件引用校验引擎

- [x] 2.1 实现 `tools/content-kit/src/schema-validator.mjs`，直接加载仓库 `content-spec/schemas/*.schema.json`（单一事实源，零拷贝）并编译 Draft 2020-12 校验器，配套单测验证 8 份 Schema 语法与黄金样例包 7 个 JSON 全量通过、缺字段/错枚举报错；验证：`node --test tools/content-kit/test/schema-validator.test.mjs` 全部通过。
- [x] 2.2 实现 `tools/content-kit/src/ref-checker.mjs`，完成全包实体索引构建、重复 ID 检测、跨文件引用闭环（支持 `--packs-root` 加载 `dependencies` 声明依赖包只读索引）与 11 种互动题型 `answer.value` 一致性校验，配套单测覆盖悬空 `kp_id`/`question_id`/`reward_id`、重复 ID 与答案错配拦截；验证：`node --test tools/content-kit/test/ref-checker.test.mjs` 全部通过。

## 3. 儿童安全、教学防剧透与微课分镜校验

- [x] 3.1 实现 `tools/content-kit/src/safety-pedagogy.mjs`，覆盖零外部 URL（`http://`/`https://`/`www.`）、防 `assets/.../..` 路径穿越、L1/L2 提示梯 `reveals_final_answer` 与泄底句式拦截、1–2 年级低文字/拼音告警以及微课分镜时间轴连续性与屏幕字数上限校验，并配套正/负向对抗单测；验证：`node --test tools/content-kit/test/safety-pedagogy.test.mjs` 全部通过。
- [x] 3.2 实现聚合入口 `tools/content-kit/src/validate-pack.mjs`，输出统一结构 `{ valid, pack_id, stats, errors, warnings }` 并编写端到端校验测试 `tools/content-kit/test/validate-pack.test.mjs`（含 `content/packs/sh-2026-g1s1-starter` 全量绿灯与构造畸形临时包失败用例）；验证：`node --test tools/content-kit/test/validate-pack.test.mjs` 全部通过。

## 4. `.sbp` 确定性离线打包与验真

- [x] 4.1 实现 `tools/content-kit/src/packager.mjs` 的 `packagePack`（强制前置全量校验、忽略 `.DS_Store`、拒绝逃逸符号链接、生成按路径字典序的 `sbp.checksums.json` 并输出标准 ZIP `.sbp`，失败不残留半成品）与 `verifySbp`（防 Zip-Slip、核验全部文件 SHA-256、临时目录受控清理、执行解压后全量内容校验）；验证：配套 `tools/content-kit/test/packager.test.mjs` 覆盖正常打包验真、篡改 1 字节拦截、缺失清单拦截、Zip-Slip 拦截与临时目录清理且全部通过。

## 5. CLI 入口、Skill 与文档同步

- [x] 5.1 实现 `tools/content-kit/bin/content-kit.mjs`（支持 `validate <pack-dir> [--json] [--packs-root <dir>]`、`package <pack-dir> --out <file.sbp>`、`verify-sbp <file.sbp> [--json]` 与规范帮助/退出码）并编写 CLI 进程级集成测试 `tools/content-kit/test/cli.test.mjs`；验证：`node --test tools/content-kit/test/cli.test.mjs` 全部通过。
- [x] 5.2 更新 `.agents/skills/study-buddy-pack-qa/SKILL.md` 与 `content-spec/README.md` 中的正式校验/打包命令，并执行 `node scripts/harness/sync-harness.mjs` 同步至 `.claude/skills/`；验证：`node scripts/harness/check-harness.mjs` 零漂移通过。

## 6. M0 里程碑端到端集成验收

- [x] 6.1 在 `tools/content-kit/` 运行全套测试 `npm test`，并实测以下三条里程碑验收命令：
  1. `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter`（返回 `0`）
  2. `node tools/content-kit/bin/content-kit.mjs package content/packs/sh-2026-g1s1-starter --out /tmp/sh-2026-g1s1-starter.sbp`（返回 `0`）
  3. `node tools/content-kit/bin/content-kit.mjs verify-sbp /tmp/sh-2026-g1s1-starter.sbp`（返回 `0`，随后清理 `/tmp/sh-2026-g1s1-starter.sbp`）
- [x] 6.2 运行 `openspec validate --all` 与 `node scripts/harness/check-harness.mjs`，确认全部规格、测试与三端 Harness 均绿灯通过。
