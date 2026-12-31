# app-foundation-persistence Delta Specification

## MODIFIED Requirements

### Requirement: Flutter 双目标离线工程与儿童安全依赖边界
应用 SHALL 采用 Flutter 3.x（Riverpod 2.x + GoRouter + Drift SQLite）按 `domain/`、`content_engine/`、`data/`、`features/` 4 层单体结构构建，支持 `android`（横屏平板优先）与 `web` 预览构建。运行时依赖白名单允许纯 Dart 离线包 `archive` 与 `crypto`（用于 `.sbk`/`.sbp` 校验与加盐 PIN 哈希），源码与依赖 MUST 保持零账号/社交/广告/内购 SDK、零外链与零联网 WebView。

#### Scenario: 安卓平板与 Web 预览离线构建通过
- **GIVEN** `app/` 工程已引入纯 Dart 离线依赖 `archive` 与 `crypto` 并同步内置启航内容包
- **WHEN** 在本地运行 `flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `flutter build web`
- **THEN** 静态分析零错误零告警、全部测试通过，并成功产出可安装的安卓 Debug APK 与 Web 预览产物

#### Scenario: 工程依赖与源码儿童安全守卫检查
- **GIVEN** 自动化安全检查扫描 `app/pubspec.yaml`、`app/lib/` 与 `AndroidManifest.xml`
- **WHEN** 校验依赖白名单（含 `archive`/`crypto`）、外链字面量、`domain/` 纯 Dart 隔离与权限声明
- **THEN** 检查结果返回零违规，确认零网络/广告/支付/社交 SDK、零外链且零活跃网络权限

### Requirement: 面向 M1–M4 的 Drift SQLite 持久化与 Web 预览适配
本地数据层 SHALL 通过纯 Dart 仓库接口隔离存储实现：Android 与 VM 使用 Drift SQLite 升级至 `schemaVersion = 2`（在原 11 表基础上幂等新增 `streak_states`、`shop_weekly_purchases`、`daily_pacing_states` 共 14 张表）并配 v1→v2 迁移测试；Web 预览通过 `WebLocalGameStore` 双轨同步并兼容 v1 快照。双轨事务处理 `mistakeUpdates` 时，无 `id` 但已晋级或已解决记录 MUST 原地更新而非重置为阶段 0。

#### Scenario: 副本结算在 Drift SQLite 事务中原子持久化并跨重启恢复
- **GIVEN** 本地已初始化 `schemaVersion = 2` 的 Drift SQLite 数据库并存在角色档案
- **WHEN** 一次副本通关事务同时写入角色 XP、星尘、副本星级、`kp_mastery`、`inventory_items`、`companion_states` 与 `session_logs`，随后关闭并重新打开数据库实例
- **THEN** 重启后读出的全部进度与写入前完全一致，且若事务中途抛出异常则自动回滚不留脏数据

#### Scenario: Web 预览轻量持久化适配器与 Android 共享同一领域契约
- **GIVEN** Web 预览构建启用 `WebLocalGameStore` 加载既有 v1 快照或执行 v2 全部领域仓库写入
- **WHEN** 在 Web 环境完成角色创建、开场剧情、副本通关、养成经济与任务打卡并重新载入状态快照
- **THEN** 全部 14 类状态完整保留，v1 旧快照自动兼容且无需加载 `sqlite3.wasm` 或特殊 HTTP 响应头

#### Scenario: Drift SQLite 从 schemaVersion 1 幂等升级至 2 且零丢失历史数据
- **GIVEN** 磁盘上已存在由 `schemaVersion = 1` 创建并存有角色、错题与背包数据的 SQLite 数据库文件
- **WHEN** 以 `schemaVersion = 2` 的 `AppDatabase` 打开该数据库触发 `onUpgrade(from: 1, to: 2)`
- **THEN** 新增 `streak_states`、`shop_weekly_purchases`、`daily_pacing_states` 3 张表（共 14 表），原有 11 表数据 100% 完整无损

#### Scenario: 经济事务与无 id 晋级错题记录在 Drift 与 Web 双轨中原子提交与防御
- **GIVEN** Drift SQLite 与 `WebLocalGameStore` 均运行共享存储契约测试
- **WHEN** 执行铁匠铺锻造、星光商城购入、任务领奖或传入无 `id` 的晋级 `MistakeRecord` 更新，并分别验证正常提交与中途抛错回滚
- **THEN** 正常提交后两端数据一致且无 `id` 晋级记录原地保留新阶段不回退至 0；中途抛错时全部表原子回滚不留脏数据
