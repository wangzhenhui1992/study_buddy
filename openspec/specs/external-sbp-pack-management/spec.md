# external-sbp-pack-management Specification

## Purpose

定义 Study Buddy 离线外部内容包 `.sbp`（Study Buddy Pack）的纯 Dart 验真解包、双端原子安装/升级回滚/安全卸载，以及家长端 `/parent` 受门禁保护的「内容包管理」界面，确保与 `tools/content-kit` 100% 比特兼容且全程离线安全零损数据。

包清单以 `content-spec/schemas/pack-manifest.schema.json` 为准，其余实体沿用 `content-pack-runtime` 的十份 Schema 约束。

## Requirements

### Requirement: 与 content-kit 比特兼容的纯 Dart .sbp 验真解包器（SbpArchiveCodec）
纯 Dart 领域层 SHALL 复用 `archive` 与 `crypto` 实现 `SbpArchiveCodec`，100% 比特兼容 `tools/content-kit/src/packager.mjs` 产出的 `.sbp` 与 `sbp.checksums.json`（`sbp_version == "1.0"`）。解包前 MUST 校验防 Zip-Slip、解压大小上限、必填 `sbp.checksums.json`、逐文件 `sha256:<hex>` 完全一致（拒绝缺失与未登记多余文件）及 `pack_id`/`pack_version` 一致，并联动 `PackParser` 与 `PackSecurityGuard` 完成全 9 文件内容与安全核验。

#### Scenario: 成功验真并解包由 content-kit package 产出的标准 .sbp 归档
- **GIVEN** 一份严格符合 `tools/content-kit/src/packager.mjs` v1.0 规范打包的合法扩展内容包 `.sbp` 字节流
- **WHEN** 调用 `SbpArchiveCodec.decodeAndVerify(bytes)` 并传入 `PackParser` 校验
- **THEN** 所有文件的 `sha256:<hex>` 摘要核验通过、`pack_id` 与 `pack_version` 与 `pack.manifest.json` 完全一致，返回全部安全相对路径文件映射与强类型 `ParsedPackBundle`

#### Scenario: 拦截 Zip-Slip、单字节篡改、缺失文件与未登记多余文件
- **GIVEN** 分别构造 4 个恶意或损坏 `.sbp` 归档：含 `../escape.json` 条目、某 JSON 被篡改 1 字节、缺失清单中声明的 `videos/*.json`、夹带未在 `sbp.checksums.json` 登记的额外文件
- **WHEN** 依次调用 `SbpArchiveCodec.decodeAndVerify`
- **THEN** 全部 4 类归档均被立即拒绝并抛出带精确故障码与清晰中文说明的 `SbpPackException`，绝不写入本地磁盘

#### Scenario: 拦截含外链、L1/L2 剧透、铁匠铺失败率或非星尘货币的 .sbp
- **GIVEN** 分别构造通过 ZIP/SHA-256 校验但内容含 `https://` 外链、L1 `reveals_final_answer: true`、铁匠铺 `guaranteed_success: false` 或商城 `currency: "cny"` 的 `.sbp` 归档
- **WHEN** 执行外部包导入校验流程
- **THEN** `PackSecurityGuard` 在落盘安装前硬拦截并抛出明确中文安全拦截原因，不向内存索引或数据库注入任何违规数据

### Requirement: 双端 ExternalPackStore 原子安装、无损升级回滚与安全卸载
应用 SHALL 提供跨平台 `ExternalPackStore`：IO 端解压至 `<appDocDir>/installed_packs/<pack_id>/`，安装与升级使用临时目录 + `.rollback` 备份原子替换，异常 MUST 自动无损回滚；Web 端持久化于 `WebLocalGameStore` 外部包快照区。系统同步更新 `installed_packs`（`source: "external_sbp"`，Drift 维持 `schemaVersion = 2`），严禁覆盖或卸载 `builtin` 启航包，严禁卸载被其他已安装包依赖的包，卸载后 MUST 完整保留历史 `kp_mastery`、`dungeon_progress` 与 `mistake_records`。

#### Scenario: 原子安装、同包升级与异常无损回滚保护旧版本
- **GIVEN** 已在本地成功安装外部内容包 `sh-2026-g2s1-ext` `v1.0.0`
- **WHEN** 先模拟升级至 `v1.1.0` 时在替换阶段抛出 IO 异常，再正常执行升级至 `v1.1.0`
- **THEN** 异常时自动从 `.rollback` 恢复 `v1.0.0` 文件与数据库记录零损坏；正常升级后 `installed_packs` 更新为 `v1.1.0` 且重启后仍加载新版内容

#### Scenario: 禁止覆盖或卸载 builtin 启航包且拦截被依赖包卸载
- **GIVEN** 内置启航包 `sh-2026-g1s1-starter` 已注册，且已安装依赖启航包的扩展包 `ext-a` 及依赖 `ext-a` 的扩展包 `ext-b`
- **WHEN** 依次尝试卸载 `sh-2026-g1s1-starter`、尝试导入同 ID 覆盖启航包、以及在 `ext-b` 未卸载前卸载 `ext-a`
- **THEN** 全部 3 项危险操作均被拦截并返回清晰中文提示，不改动任何已安装目录或数据库行

#### Scenario: 卸载外部内容包后干净移除内容且历史学习进度零丢失
- **GIVEN** 孩子已游玩外部包 `sh-2026-g2s1-ext` 中的新副本与新微课，产生了对应的 `kp_mastery`、`dungeon_progress`、`session_logs` 与角色 XP/星尘
- **WHEN** 家长在卸载二次确认后移除 `sh-2026-g2s1-ext`
- **THEN** 外部包本地目录与 `installed_packs` 对应行被干净清理，合并运行时索引不再包含该包副本与微课，但所有历史 `kp_mastery`、`dungeon_progress`、`mistake_records` 与角色 XP/星尘 100% 完整保留

### Requirement: 家长端受门禁保护的「内容包管理」标签页与即时刷新
应用 SHALL 在受 Parent Gate 保护的 `/parent` 家长中心新增第 4 标签页「内容包管理」（全部按钮热区 >= `56dp`）：展示全部已安装包（内置启航包标记「系统内置 · 不可卸载」，外部包展示版本号、覆盖年级/学科与卸载二次确认），支持扫描本地目录 `.sbp` 列表与按路径/字节导入 `.sbp` 并展示校验回执或安全拦截原因；导入、升级或卸载成功后 MUST 立即重载多包 `LoadedContentPack` 与 `AppGameState`。

#### Scenario: 家长离线导入外部 .sbp 扩展包后儿童端立即可见并游玩且冷重启保留
- **GIVEN** 家长通过 2 秒长按与 Parent Gate 进入 `/parent` 切换至「内容包管理」标签页，本地目录存在一份符合 `packager.mjs` 规范的外部 `.sbp` 扩展包（含新单元、新副本与含 `pause_check` 的新微课）
- **WHEN** 家长在断网状态下选择或输入该 `.sbp` 路径执行导入，随后退出家长中心返回儿童端，游玩新微课与新副本，再模拟冷重启应用
- **THEN** 导入页展示校验通过摘要并立即新增该外部包条目；返回儿童端无需重启即可见新岛屿/新副本/新微课并完整游玩；冷重启后外部包与全部游玩进度仍完整保留

#### Scenario: 家长导入被篡改 .sbp 时页面清晰展示中文拦截提示且不破坏现有内容
- **GIVEN** 家长在「内容包管理」页尝试导入一份被篡改 1 字节或含外链的非法 `.sbp`
- **WHEN** 点击「验证并导入」
- **THEN** 页面在错误横幅清晰展示中文安全拦截原因（如 SHA-256 校验失败或检测到禁止外部链接），既有内置与外部内容包及儿童进度毫发无损
