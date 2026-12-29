# content-pack-packaging Specification

## Purpose

为 Study Buddy 提供离线内容包 `.sbp`（Study Buddy Pack）的确定性打包与离线完整性验真能力，使主 APK 与各年级音视频/题库扩展包能够彻底解耦并安全地在安卓平板本地导入。

## Requirements

### Requirement: 校验前置的确定性 `.sbp` 离线打包
打包工具 SHALL 在执行 `content-kit package <pack-dir> --out <output.sbp>` 前强制运行全量 `content-pack-validation` 校验；仅当校验完全通过时，才将内容包内所有受声明的 JSON 与 `assets/` 文件打包为标准 ZIP 归档（扩展名 `.sbp`），并在归档内写入标准化的 `sbp.checksums.json`（记录归档格式版本 `sbp_version: "1.0"`、`pack_id`、`version` 与每个包内相对路径的 `sha256` 摘要，按路径字典序排列）。

#### Scenario: 合法内容包成功打成 `.sbp` 离线包
- **GIVEN** `content/packs/sh-2026-g1s1-starter/` 已通过全部校验
- **WHEN** 执行 `content-kit package content/packs/sh-2026-g1s1-starter --out /tmp/starter.sbp`
- **THEN** 工具返回退出码 `0` 并在目标路径生成 `.sbp` ZIP 文件
- **AND** 归档内包含 `pack.manifest.json`、全部内容文件及按字典序记录每个文件 `sha256` 的 `sbp.checksums.json`

#### Scenario: 未通过校验的内容包禁止打包
- **GIVEN** 内容包存在 Schema 错误、悬空引用或外链违规
- **WHEN** 执行 `content-kit package <bad-pack-dir> --out /tmp/bad.sbp`
- **THEN** 工具返回非零退出码并输出校验错误列表
- **AND** 不得在目标路径留下半成品 `.sbp` 文件

#### Scenario: 归档路径安全隔离
- **GIVEN** 内容包目录内存在符号链接或隐藏系统垃圾文件（如 `.DS_Store`）
- **WHEN** 执行 `content-kit package <pack-dir> --out <output.sbp>`
- **THEN** 打包器拒绝逃逸包根目录的符号链接并自动忽略 `.DS_Store` 等无关系统文件，确保归档内所有条目均为包内安全相对路径

### Requirement: `.sbp` 离线完整性与内容验真
验真工具 SHALL 提供 `content-kit verify-sbp <file.sbp>` 命令，在完全离线条件下解压到受控临时目录（执行完毕自动清理），逐项核验 ZIP 条目防 Zip-Slip 路径穿越、`sbp.checksums.json` 中每个文件的 SHA-256 摘要完全一致、不存在未登记篡改文件，并对解压后的内容包执行全量 `content-pack-validation` 校验。

#### Scenario: 完整未篡改的 `.sbp` 通过验真
- **GIVEN** `/tmp/starter.sbp` 由 `content-kit package` 正常生成
- **WHEN** 执行 `content-kit verify-sbp /tmp/starter.sbp`
- **THEN** 工具返回退出码 `0` 并输出 `pack_id`、`version`、文件数与校验通过摘要
- **AND** 临时解压目录在退出前被完全清理

#### Scenario: 字节被篡改或缺失校验清单的 `.sbp` 被拒绝
- **GIVEN** `.sbp` 归档内某个 JSON 文件被修改了 1 个字节（与 `sbp.checksums.json` 不匹配）或缺少 `sbp.checksums.json`
- **WHEN** 执行 `content-kit verify-sbp <tampered.sbp>`
- **THEN** 工具返回非零退出码并明确指出 SHA-256 校验失败的文件路径或缺失清单
