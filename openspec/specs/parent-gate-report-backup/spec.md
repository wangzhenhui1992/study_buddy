# parent-gate-report-backup Specification

## Purpose

定义家长门禁（Parent Gate）、家长配置中心（`/parent`）、纯离线可视化学情报告，以及 `.sbk` 标准 ZIP + SHA-256 本地备份导出与 6 步防 Zip-Slip 原子恢复回滚系统，确保家长安全管理学习节奏且多年成长记录离线永不丢失。

## Requirements

### Requirement: 家长门禁（Parent Gate：角落 2 秒长按 + 哈希 PIN / 乘除算式）
应用 SHALL 在岛屿主界面角落提供低调家长入口，MUST 长按满 2 秒（带进度环反馈）方可唤起家长门禁弹窗，防止低龄儿童误触进入。门禁支持两种纯离线验证：已设 4 位 PIN 时使用加盐 SHA-256（`sha256$<salt>$<digest>`）常量时间比对（严禁明文存储）；未设 PIN 或家长选择「忘记 PIN」时自动生成随机两位数乘除法算式（如 `14 × 7 = ?` 或 `96 ÷ 8 = ?`）校验通过后放行。

#### Scenario: 未设 PIN 时长按 2 秒唤起随机两位数乘除法门禁并拦截错答
- **GIVEN** `parent_settings.pin_hash == null`，用户位于橡果森林岛主地图
- **WHEN** 单击角落家长图标（不足 2 秒）无跳转；按住满 2 秒弹出算式验证（如 `14 × 7 = ?`），先输入错误值 `90` 再输入正确值 `98`
- **THEN** 短按不触发弹窗；错答时提示重试不放行并刷新算式；答对后成功进入 `/parent` 家长中心

#### Scenario: 设置 4 位 PIN 以加盐 SHA-256 持久化并支持忘 PIN 算式兜底
- **GIVEN** 家长在配置中心将 4 位 PIN 设为 `2580`
- **WHEN** 检查本地 `parent_settings.pin_hash` 存储值，并在门禁中输入 `2580`、错码 `1111` 以及点击「忘记 PIN」
- **THEN** 数据库仅存 `sha256$<salt>$<hex>` 绝不含明文 `2580`；`1111` 被拦截、`2580` 通过；点「忘记 PIN」可经算式验证重设 PIN 避免离线永久锁死

### Requirement: 家长学习范围、节奏与音频配置中心（/parent）
通过家长门禁进入 `/parent` 后，家长 SHALL 可在 4 大标签页（配置中心 / 学情报告 / 离线备份 / 内容包管理，全部按钮热区 >= `56dp` 且横屏零溢出）中离线管理：年级（1–5）与学期（`s1`/`s2`）、启用学科（至少 1 门）、每日时长上限（15–90 分钟）、护眼间隔（10–40 分钟）、每日任务数（3–5 项）、BGM/SFX/自动朗读开关、4 位 PIN 及外部 `.sbp` 内容包。退出 `/parent` 立即注销门禁令牌。

#### Scenario: 家长修改时长上限、护眼间隔、静音开关与每日任务数即时生效
- **GIVEN** 家长已通过门禁进入 `/parent` 配置标签页
- **WHEN** 将每日上限调为 `30` 分钟、护眼间隔调为 `15` 分钟、每日任务数调为 `4`、关闭 BGM 并保存，随后重启应用
- **THEN** `AudioDuckingController` 立即静音 BGM，`PacingController` 采用新阈值，重启后所有配置与修改值 100% 一致

#### Scenario: 家长在 4 标签页间流畅切换配置、报告、备份与内容包管理且横屏零溢出
- **GIVEN** 家长已通过门禁进入 `1024×600` 与 `1280×800` 横屏平板下的 `/parent` 中心
- **WHEN** 依次切换「配置中心」「学情报告」「离线备份」「内容包管理」4 个标签页并点击退出返回冒险
- **THEN** 全部 4 个标签页热区 >= `56dp`、无渲染溢出，退出后直接访问 `/parent` 被门禁守卫安全重定向回 `/island`

### Requirement: 纯离线本地可视化学情报告（LearningReportAggregator）
纯 Dart 领域层 SHALL 实现 `LearningReportAggregator` 并在 `/parent` 报告页纯本地离线渲染：按学科聚合 `kp_mastery` 热力进度条、错题总览与高频错因 Top 3、近 7 天每日学习时长与平均正确率图表（含 `video_lesson` 微课会话时长）及连续打卡统计。当外部 `.sbp` 包被卸载后，对已卸载包遗留的历史 `kp_mastery` 记录 MUST 优雅降级展示安全标识而不崩溃。

#### Scenario: 学情报告离线精准聚合多学科掌握度、高频错因 Top 3 与近 7 天柱状图
- **GIVEN** 本地存在 5 条跨天 `session_logs`（含 `consolidation`/`preview`/`video_lesson`）、3 条不同学科 `kp_mastery` 记录、4 条含不同 `error_tags` 的错题记录及连续打卡记录
- **WHEN** 家长在断网状态下打开 `/parent` 学情报告标签页
- **THEN** 报告精准呈现各学科掌握度热力条、按频次排序的高频错因 Top 3 与近 7 天时长/正确率可视化图表（计入微课观看时长），全程零网络请求

#### Scenario: 外部内容包卸载后学情报告安全兼容历史掌握度记录不崩溃
- **GIVEN** 本地 `kp_mastery` 含有一条属于已卸载外部包知识点 `sh54.g2.s1.math.u01.kp01` 的历史记录，而当前合并内容包中已无该知识点元数据
- **WHEN** `LearningReportAggregator.aggregate` 运行并渲染 `/parent` 学情报告页
- **THEN** 聚合器与界面不抛出空指针或异常，完整保留并正常展示现有已加载学科报告与历史学习时长统计

### Requirement: .sbk 离线备份导出与 6 步防 Zip-Slip 原子恢复回滚
应用 SHALL 使用纯 Dart `archive` 与 `crypto` 实现 `.sbk`（标准 ZIP）离线备份与恢复服务，并提供可注入字节/临时路径的服务接口：导出生成含 `backup_manifest.json`（含 `backup_schema_version`、`db_schema_version`、`storage_format`、`app_version`、`profile_summary`、`files_sha256`）与一致性快照（Android/VM 使用 SQLite `VACUUM INTO`，Web 使用规范 JSON 快照）的 `.sbk`；恢复严格执行防 Zip-Slip → 校验清单与 SHA-256 → 校验版本兼容 → 临时验可读 → 当前库落回滚点原子替换 → 失败无损回滚。

#### Scenario: 导出 .sbk 后清空本地库再恢复实现全量数据 100% 还原
- **GIVEN** 角色已完成剧情、副本、铁匠铺锻造、商城购入、任务签到与家长配置并写入本地数据库
- **WHEN** 家长导出 `.sbk` 备份文件，随后重置/清空本地数据库并导入该 `.sbk` 执行恢复
- **THEN** 全部 14 张表数据（档案、宠物进化、5 槽位装备、星尘、错题 SRS、任务、打卡休息卡、周限购与家长配置）与导出前 100% 一致

#### Scenario: 损坏 SHA-256、Zip-Slip 路径穿越或未来版本 .sbk 恢复失败时原数据零损坏
- **GIVEN** 当前本地数据库存有正常角色进度（Lv.3、星尘 180），分别尝试导入含 `../evil.sqlite` 路径穿越的 ZIP、篡改 1 字节的 `.sbk` 与 `db_schema_version = 99` 的不兼容 `.sbk`
- **WHEN** 执行 `.sbk` 恢复流程（以及模拟替换阶段抛出 IO 异常）
- **THEN** 所有非法包均被精准拦截并返回清晰中文错误说明；替换阶段异常自动从临时回滚点还原，当前数据库 Lv.3 与星尘 180 零损坏零丢失

### Requirement: 家长可在本机试听朗读

家长通过门禁后 SHALL 能在配置中心单独试听中文和英语，查看实际播放途径或失败后的本地检查建议。试听不修改设置、课程或学习记录。

#### Scenario: 无系统音色时试听

- **GIVEN** 家长已通过验证，设备断网且没有系统语音服务
- **WHEN** 依次点击中文及英语试听，等待播放完成
- **THEN** 两段试听均按儿童点读使用的通道播放，界面说明声音来源以及如何检查媒体音量和输出设备，不凭播放器完成事件断言用户听到了声音

#### Scenario: 切换或退出

- **GIVEN** 家长正在试听
- **WHEN** 快速切换到另一语种、退出配置中心或重启应用
- **THEN** 仅显示当前试听的结果，离开时停止，重启不自动恢复试听。未通过门禁的儿童无法打开配置页
