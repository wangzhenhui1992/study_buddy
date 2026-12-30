# app-foundation-persistence Specification

## Purpose

定义 Study Buddy 安卓平板与 Web 双目标 Flutter 3.x 单体离线工程骨架、面向 M1–M4 的 11 张本地关系型持久化表与双端存储适配边界，以及角色等级、星尘与伙伴亲密度的不可变领域成长规则。

## Requirements

### Requirement: Flutter 双目标离线工程与儿童安全依赖边界
应用 SHALL 采用 Flutter 3.x（Riverpod 2.x + GoRouter + Drift SQLite）按 `domain/`、`content_engine/`、`data/`、`features/` 4 层单体结构构建，支持 `android`（横屏平板优先）与 `web` 预览构建。工程依赖与源码 MUST 零账号登录、零社交/广告/内购 SDK、零外部 URL 与联网 WebView，且核心功能在断网环境下完整运行。

#### Scenario: 安卓平板与 Web 预览离线构建通过
- **GIVEN** `app/` 工程已完成初始化并同步内置启航内容包
- **WHEN** 在本地运行 `flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `flutter build web`
- **THEN** 静态分析零错误零告警、全部测试通过，并成功产出可安装的安卓 Debug APK 与 Web 预览产物

#### Scenario: 工程依赖与源码儿童安全守卫检查
- **GIVEN** 自动化安全检查扫描 `app/pubspec.yaml` 与 `app/lib/` 全部源码
- **WHEN** 检测是否存在外部网络包、广告/支付/社交 SDK 或 `http://`/`https://`/`www.` 字符串
- **THEN** 检查结果返回零违规，确保应用无外链、无账号体系且无商业化代码

### Requirement: 面向 M1–M4 的 Drift SQLite 持久化与 Web 预览适配
本地数据层 SHALL 通过纯 Dart 仓库接口隔离存储实现：Android 与 VM 单测使用 Drift SQLite（`schemaVersion = 1`，定义 11 张表：`child_profiles`、`installed_packs`、`kp_mastery`、`dungeon_progress`、`companion_states`、`inventory_items`、`story_progress`、`session_logs`、`mistake_records`、`daily_quests`、`parent_settings`）并配迁移测试；Web 预览通过条件导入使用轻量本地存储适配，零 WASM 摩擦且共享 100% 领域与 UI。

#### Scenario: 副本结算在 Drift SQLite 事务中原子持久化并跨重启恢复
- **GIVEN** 本地已初始化 `schemaVersion = 1` 的 Drift SQLite 数据库并存在角色档案
- **WHEN** 一次副本通关事务同时写入角色 XP、星尘、副本星级、`kp_mastery`、`inventory_items`、`companion_states` 与 `session_logs`，随后关闭并重新打开数据库实例
- **THEN** 重启后读出的全部进度与写入前完全一致，且若事务中途抛出异常则自动回滚不留脏数据

#### Scenario: Web 预览轻量持久化适配器与 Android 共享同一领域契约
- **GIVEN** Web 预览构建启用 `WebLocalGameStore` 实现全部 5 个领域仓库接口
- **WHEN** 在 Web 环境完成角色创建、开场剧情与副本通关并重新载入状态快照
- **THEN** 角色档案、故事绘本页与副本星级状态完整保留，且无需加载 `sqlite3.wasm` 或特殊 HTTP 响应头

### Requirement: 不可变角色成长曲线与伙伴亲密度领域规则
纯 Dart 领域层 SHALL 实现不可变角色与伙伴成长引擎（对齐 `content-spec/schemas/gamification-catalog.schema.json`）：升级经验公式为 `xp_to_next(L) = 100 + (L - 1) * 40`，按 `growth_stages[]` 映射 4 个成长阶段；星尘与锻造材料余额永不为负；伙伴亲密度 `bond_points` 只增不减，并按 `evolution_stages[].min_bond_points` 判定进化阶段，严禁惩罚掉级。

#### Scenario: 角色获得经验后跨级升级并切换成长阶段
- **GIVEN** 一名 Lv.1（`xp = 80`）的「见习小芽」角色完成首通副本获得 `60 XP`
- **WHEN** 领域层 `AvatarGrowthCalculator` 执行不可变经验结算
- **THEN** 返回新状态对象升级为 Lv.2 且余 `40 XP`（原对象保持不变），累计达 Lv.6 时自动切换为「森林探索家」阶段

#### Scenario: 伙伴亲密度只增不减并正确映射 3 阶段进化阈值
- **GIVEN** 初始伙伴 `cmp.mili_fox` 当前 `bond_points = 90`（阶段 1）
- **WHEN** 剧情分支选项增加 `bond_delta = 15`（累计 `105`），或尝试传入负向增量
- **THEN** 正向增量使其自然达到阶段 2（「森林小侦探米粒」），而负向增量被钳位为 `0` 绝不扣分或降级
