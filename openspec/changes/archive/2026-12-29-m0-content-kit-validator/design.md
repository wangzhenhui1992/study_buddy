# Design

## Context

详见 `proposal.md` 的 Why 与 `docs/ARCHITECTURE.md` 第 2 节已确认的技术选型。
Study Buddy 的全部学习内容（课标树、学习资料、11 种互动题型、副本、微课分镜与养成目录）以声明式 JSON + 本地资产存放在 `content/packs/<pack_id>/`，遵循 `content-spec/schemas/*.schema.json`（Draft 2020-12）。当前仓库已具备 Schema 与黄金样例包，但尚未落盘正式的跨平台 CLI 校验与 `.sbp` 打包工具。

本变更仅针对内容层与工具链（`tools/content-kit/`），不涉及 Flutter 移动端 `app/` 代码及本地 SQLite 业务表结构；但本变更定义的 `.sbp` 归档清单（`sbp.checksums.json`）将直接作为 M4 安卓平板导入器的稳定契约，并确保版本字段（`sbp_version: "1.0"`）支持未来平滑向后兼容升级。

## Goals / Non-Goals

**Goals:**
- 以最小依赖的 Node.js 22 ESM CLI（`tools/content-kit/`）实现 `validate`、`package`、`verify-sbp` 三个核心子命令。
- 严格复用仓库根目录的 `content-spec/schemas/*.schema.json` 作为唯一 Schema 事实源，避免在工具内部复制粘贴 Schema。
- 模块化拆分校验规则，确保每个规则可独立单测，错误输出精确到文件路径、JSON Pointer 与实体 ID。
- 生成防 Zip-Slip、带 SHA-256 摘要清单的确定性 `.sbp`（标准 ZIP）归档，为 M1 内置加载与 M4 外部离线导入建立统一包格式。

**Non-Goals:**
- 不提供 GUI/Web 界面、不联网拉取远端资源或上传内容包。
- 不做图片/音视频转码渲染（属于后续独立媒体生成脚本）。
- 不修改现有 `content-spec/schemas/*.schema.json` v1.0 契约，除非在校验实施中发现 Schema Bug（如遇 Bug 需明确记录）。

## Decisions

### Decision 1: 选型 `ajv` (`ajv/dist/2020`) 作为 Draft 2020-12 Schema 校验引擎
- **选择理由**：`ajv` 是 Node.js 生态最成熟的 JSON Schema Draft 2020-12 标准实现，原生支持 `common.schema.json#/$defs/...` 跨文件 `$ref` 解析与完整错误路径输出（`allErrors: true`）。
- **备选方案**：
  - Python `jsonschema`：已在临时验证中验证可行，但会迫使每位 Claude Code / Codex / Antigravity 协作者同时维护 Python venv + Node 环境，而本仓 Harness 与 OpenSpec 已统一基于 Node 22。
  - 手写 JS 校验逻辑：容易与 `content-spec/schemas/*.schema.json` 发生漂移，违背单一事实源原则。

### Decision 2: 轻量标准 ZIP 库（`fflate` 或纯 Node 结合轻量纯 JS ZIP 库）处理 `.sbp` 打包与解压
- **选择理由**：使用纯 JS、零原生 C++ 编译依赖的轻量 ZIP 库（推荐 `fflate`，单包极小、支持同步/异步压缩解压、无 `node-gyp` 跨平台编译坑，Linux/macOS/Windows 零失败）。
- **备选方案**：
  - 调用系统 `zip`/`unzip` CLI：在 Windows 或精简 Linux 容器中可能缺失，不可靠。
  - `archiver` + `adm-zip`：依赖树相对更重。
- **安全加固**：解压 `verify-sbp` 时显式校验每个 ZIP 条目名不含前导 `/`、驱动器前缀或 `..` 路径段，且规范化路径严格位于临时目录前缀之下（彻底防 Zip-Slip）。

### Decision 3: 模块分层（克制、清晰、易单测）
```text
tools/content-kit/
├── package.json                 # type: "module", scripts: { test: "node --test" }
├── bin/content-kit.mjs          # CLI 入口（参数解析、退出码、人类/JSON 输出）
├── src/
│   ├── schema-validator.mjs     # 加载 content-spec/schemas/*.schema.json 并校验文档
│   ├── ref-checker.mjs          # 实体索引构建、重复 ID 检测、跨文件引用闭环与题型答案一致性
│   ├── safety-pedagogy.mjs      # 零外链、防路径穿越、L1/L2 防剧透、低龄阅读告警、视频时间轴检查
│   ├── validate-pack.mjs        # 组合以上模块，返回统一 { valid, pack_id, stats, errors, warnings }
│   ├── packager.mjs             # 确定性 .sbp 打包（含 sbp.checksums.json）与 verify-sbp 离线验真
│   └── utils.mjs                # 路径安全检查、SHA-256 计算、JSON 读取辅助
└── test/
    ├── validate-pack.test.mjs   # 使用 Node 内置 node:test 覆盖正/负向与边界用例
    └── packager.test.mjs        # 覆盖打包、篡改拦截、Zip-Slip 拦截与临时目录清理
```
- 采用 Node 22 原生 `node:test` + `node:assert/strict`，**零额外测试框架依赖**，安装轻量、运行极快。

### Decision 4: `.sbp` 归档格式与向后兼容契约
- `.sbp` 为标准 ZIP 文件，根目录即内容包根（含 `pack.manifest.json`、`curriculum.json`、`materials/` 等）外加一个工具生成的 `sbp.checksums.json`：
  ```json
  {
    "sbp_version": "1.0",
    "pack_id": "sh-2026-g1s1-starter",
    "pack_version": "1.0.0",
    "generated_at": "2026-12-29T00:00:00.000Z",
    "files": {
      "curriculum.json": "sha256:...",
      "pack.manifest.json": "sha256:..."
    }
  }
  ```
- **向后兼容策略**：未来若升级为 `sbp_version: "2.0"`，校验与 Flutter 导入器均按 `sbp_version` 分支解析，保持对 `1.0` 包的只读兼容；内容层和引擎层严格通过 `pack.manifest.json` + `sbp.checksums.json` 交互，不耦合工具源码。

## Risks / Trade-offs

- **[Risk] 提示梯 L1/L2 防剧透启发式正则可能误报** → **Mitigation**: `reveals_final_answer: true` 作为硬错误阻断；文本级剧透检测采用高置信规则（如出现 `答案是` / `正确答案` / `选 [A-D]` 直接命中正确项）作为错误，其余疑似句式降级为 warning，并在测试中覆盖典型数学/语文/英语样例。
- **[Risk] 跨内容包依赖（`dependencies` 非空）时，单包校验会遇到引用基础包 `reward_id`/`kp_id` 的情况** → **Mitigation**: `validate` 支持可选 `--packs-root <dir>` 参数（默认推断为目标包的父目录 `content/packs/`）以加载 `dependencies` 声明的依赖包只读索引；未声明依赖则仍判定为悬空错误。
- **[Risk] `tools/content-kit/node_modules` 需离线可用** → **Mitigation**: 依赖仅 2 个纯 JS 包（`ajv`、`fflate`），锁定 `package-lock.json` 并纳入 `.gitignore` 忽略 `node_modules/`；后续可按需写入 `.agents/setup.sh`。
