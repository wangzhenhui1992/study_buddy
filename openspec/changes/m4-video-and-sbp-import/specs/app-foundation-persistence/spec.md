# app-foundation-persistence Spec Delta

## MODIFIED Requirements

### Requirement: Flutter 双目标离线工程与儿童安全依赖边界
应用 SHALL 采用 Flutter 3.x（Riverpod 2.x + GoRouter + Drift SQLite）按 4 层单体结构构建，支持 `android` 与 `web` 构建。离线依赖白名单允许 `archive`、`crypto` 与官方 `video_player`（仅允许本地 `.file`/`.asset` 离线播放，静态安全守卫 MUST 禁止 `VideoPlayerController.network`/`networkUrl`）。源码与依赖 MUST 保持零账号/社交/广告/内购 SDK、零外链，且 Android 合并清单零 `INTERNET`/`RECORD_AUDIO`/`ACCESS_NETWORK_STATE`。

#### Scenario: 安卓平板与 Web 预览离线构建通过
- **GIVEN** `app/` 工程在受审离线白名单中引入 `archive`、`crypto` 与官方 `video_player` 并保持 `AndroidManifest.xml` 剥离 `ACCESS_NETWORK_STATE`
- **WHEN** 在本地运行 `flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `flutter build web`，并核验 APK 合并清单权限
- **THEN** 静态分析零错误零告警、全部测试通过，并成功产出可安装的安卓 Debug APK 与 Web 预览产物，且 Android 合并清单零 `INTERNET`、零 `RECORD_AUDIO`、零 `ACCESS_NETWORK_STATE`

#### Scenario: 工程依赖与源码儿童安全守卫检查
- **GIVEN** 自动化安全检查扫描 `app/pubspec.yaml`、`app/lib/` 与 `AndroidManifest.xml`
- **WHEN** 校验依赖白名单（含 `archive`/`crypto`/`video_player`）、外链字面量、`VideoPlayerController.network`/`networkUrl` 禁用、`domain/` 纯 Dart 隔离与权限声明
- **THEN** 检查结果返回零违规，确认零网络/广告/支付/社交 SDK、零联网视频 API、零外链且零活跃网络权限

### Requirement: 面向 M1–M4 的 Drift SQLite 持久化与 Web 预览适配
本地数据层 SHALL 保持 Drift SQLite `schemaVersion = 2`（复用既有 `installed_packs` 表存储内置与外部 `.sbp` 记录，不无谓升级破表）并补充 `ProfileRepository.deleteInstalledPack(packId)`；`WebLocalGameStore` 同步持久化外部 `.sbp` 快照区并兼容 v1/v2 快照。`GameSessionController.build()` MUST 优先通过 `activeStorageBundleProvider` 复用 `reopenedStorageBundleProvider` 防止 `.sbk` 恢复后误读旧库句柄；双轨事务继续保障无 `id` 晋级错题原地更新不重置。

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

#### Scenario: .sbk 恢复重开数据库后 GameSessionController 重建绝不回退旧库句柄
- **GIVEN** IO 端完成 `.sbk` 原子恢复并已将新开的 SQLite 实例发布至 `reopenedStorageBundleProvider`
- **WHEN** 触发 `GameSessionController` 重建（如 `ref.invalidate(gameSessionControllerProvider)`）
- **THEN** `build()` 经 `activeStorageBundleProvider` 优先复用新的 reopened 存储句柄而非已关闭的旧 `storageBundleProvider` 实例，读取到的角色与已安装包状态 100% 为最新恢复数据

#### Scenario: 外部 .sbp 包安装记录在 Drift schemaVersion=2 与 Web 双轨持久化及删除一致
- **GIVEN** Drift SQLite（`schemaVersion = 2`）与 `WebLocalGameStore` 运行共享存储契约测试
- **WHEN** 写入一条 `source == "external_sbp"` 的 `InstalledPackRecord`，关闭并重新加载，随后调用 `deleteInstalledPack` 删除该记录
- **THEN** 重启后记录完整保留且 `schemaVersion` 保持 `2`，执行 `deleteInstalledPack` 后仅删除该包行而不影响 `builtin` 包或任何学习进度表

#### Scenario: Drift SQLite 多实例单元测试关闭冗余警告日志噪声
- **GIVEN** `app/test/data/drift_database_test.dart` 在同进程内执行多组独立数据库与 v1→v2 迁移验证
- **WHEN** 运行 `flutter test test/data/drift_database_test.dart`
- **THEN** 全部测试通过且通过在测试生命周期临时配置 `driftRuntimeOptions.dontWarnAboutMultipleDatabases` 消除无关多库警告输出
