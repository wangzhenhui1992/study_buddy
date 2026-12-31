# parent-gate-report-backup Spec Delta

## MODIFIED Requirements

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
