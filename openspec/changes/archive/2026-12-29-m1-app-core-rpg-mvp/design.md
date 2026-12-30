# Design

## Context

参见 [proposal.md](./proposal.md) 中的动机与范围。当前仓库已完成 M0（`tools/content-kit` 校验与 `.sbp` 打包工具链）与 M0.5（10 份 Draft 2020-12 JSON Schema 及黄金启航包 `content/packs/sh-2026-g1s1-starter/`，含全部 9 份 JSON），运行环境已预装 `Flutter 3.50.0`（`Dart 3.14.0`）与 `Node.js 22`。

通过直接审阅 `content/packs/sh-2026-g1s1-starter/` 的真实数据，设计必须满足两项关键约束：
1. 全部 9 份 JSON 的媒体引用目前均为 `status: "planned"`（尚未生成 WebP/MP3 二进制），因此 M1 引擎必须在完全离线且无外部网络图/音视频的前提下，通过矢量自绘与双轨 TTS 交付高完成度的绘本可玩体验，并在未来资源 `status: "ready"` 时零改动无缝切换。
2. 黄金样例中唯一的 `bridge_builder` 副本 `dng.g1s1.math.u01_forest_bridge` 真实引用了 3 道题目：`q.g1s1.math.u01_kp01_001`（`fill_blank_tiles`）、`q.g1s1.math.u01_kp02_001`（`single_choice_visual`）、`q.g1s1.math.u01_kp02_003`（`true_false_visual`），而 `q.g1s1.english.u01_kp01_001` 为 `audio_listen_pick`。为严格遵守“零篡改内容包、零硬编码题目”原则，M1 答题引擎除支持 `single_choice_visual`、`true_false_visual`、`audio_listen_pick` 外，一并实现轻量点选词块填空 `fill_blank_tiles` 渲染与判题。

## Goals / Non-Goals

**Goals:**
- 建立清晰克制的 4 层单体离线 Flutter 架构（`domain/` → `content_engine/` → `data/` → `features/`），领域层零 Flutter/IO 依赖、100% 可单测。
- 一次性落定面向 M1–M4 演进的 11 张 Drift SQLite 表（`schemaVersion = 1`），避免后续里程碑频繁破坏性重建库结构。
- 通过条件导入实现 Android/VM 使用真实 Drift SQLite、Web 预览使用零 WASM 轻量本地存储的双轨适配，共享 100% 领域与 UI 代码。
- 建立内容层（`content/`）与引擎层（`app/`）之间的确定性同步脚本与运行时零外链/反商业化安全防线。
- 交付温暖护眼绘本风视觉系统与矢量/Canvas 自绘插画组件，适配横屏 16:10 / 16:9 安卓平板与 Web 浏览器视觉验收。

**Non-Goals:**
- 不在 M1 实现 Web 端 `sqlite3.wasm` + Web Worker 存储栈（生产目标为安卓平板原生 SQLite，Web 仅作轻量视觉与交互验收）。
- 不引入后端服务、账号登录、云端同步、广告、内购、WebView 或联网 LLM。
- 不实现 M2 的其余 7 种题型/4 种轻游戏外壳/预习导学卡/3 级提示梯 UI/错题 SRS 调度、M3 的铁匠铺/商城/任务/护眼/家长门禁/备份 UI，以及 M4 的离线微课 MP4 与外部 `.sbp` 导入。

---

## 1. 目录架构与依赖边界（4 层单体模块化离线架构）

```text
scripts/
└── sync-starter-pack.mjs               # 校验并同步 content/packs/sh-2026-g1s1-starter -> app/assets/packs/...

app/
├── pubspec.yaml                        # 最小化安全依赖清单（零网络/广告/内购/WebView包）
├── analysis_options.yaml               # 严格 flutter_lints 规则
├── android/                            # 横屏平板优先清单配置（android:screenOrientation="sensorLandscape"）
├── web/                                # Web 视觉验收入口（离线标题与暖米白启动背景）
├── assets/
│   └── packs/
│       └── sh-2026-g1s1-starter/       # 由 sync-starter-pack.mjs 镜像生成，禁止手工修改
├── lib/
│   ├── main.dart                       # 入口：初始化 StorageProviderScope、横屏偏好与 App
│   ├── app.dart                        # StudyBuddyApp：主题 + GoRouter + 音频生命周期
│   ├── app_router.dart                 # 路由表与启动重定向守卫
│   ├── domain/                         # 【第 1 层】纯 Dart 业务领域层（零 Flutter/Drift/dart:io）
│   │   ├── models/                     # 不可变领域实体（Profile, CompanionState, InventoryItem, Mastery, DungeonProgress...）
│   │   ├── pack_models/                # 强类型内容包只读模型（严格映射 10 份 JSON Schema）
│   │   ├── repositories/               # 5 个纯 Dart 持久化仓库抽象接口
│   │   ├── avatar/                     # AvatarGrowthCalculator（XP曲线、4阶段、亲密度进化）
│   │   ├── story/                      # StoryPlayerFsm（DAG 遍历、选项 bond_delta、终态奖励与绘本页）
│   │   └── dungeon/                    # PlaySessionFsm、QuestionEvaluator、DungeonUnlockEvaluator、CapabilityChecker
│   ├── content_engine/                 # 【第 2 层】声明式内容包加载、安全守卫与只读索引
│   │   ├── pack_asset_source.dart      # 抽象资产读取源（Flutter AssetBundle vs 测试内存/文件源）
│   │   ├── pack_security_guard.dart    # 运行时零外链、防路径穿越、铁匠铺100%成功与纯星尘守卫
│   │   ├── pack_parser.dart            # 全部 9 份 JSON 解析与跨文件引用装配
│   │   └── pack_repository.dart        # LoadedContentPack 内存只读索引与查询 API
│   ├── data/                           # 【第 3 层】本地持久化与离线语音适配
│   │   ├── db/
│   │   │   ├── app_database.dart       # Drift 11 张表定义（schemaVersion = 1）与 MigrationStrategy
│   │   │   ├── app_database.g.dart     # drift_dev 生成代码
│   │   │   └── drift_repositories.dart # 5 个仓库的 Drift SQLite 事务实现（Android + VM Tests）
│   │   ├── storage/
│   │   │   ├── game_storage_bundle.dart# 统一仓库聚合容器（含原子结算事务入口）
│   │   │   ├── storage_factory.dart    # 条件导出入口
│   │   │   ├── storage_factory_io.dart # Android / VM -> Drift SQLite 实现
│   │   │   └── storage_factory_web.dart# Web -> WebLocalGameStore（内存 + localStorage JSON 快照）
│   │   └── audio/
│   │       ├── audio_voice_service.dart# 双轨离线语音接口（本地资产优先 + TTS 降级）
│   │       └── audio_voice_impl.dart   # just_audio + flutter_tts 实现（异常全捕获防阻塞）
│   └── features/                       # 【第 4 层】儿童平板绘本风 UI 与状态绑定
│       ├── providers/                  # Riverpod 2.x Notifier/Provider 状态树
│       ├── shared/
│       │   ├── theme/                  # 绘本色彩板、圆角字体规范、>=56dp / >=72dp 按钮组件
│       │   └── art/                    # 自绘矢量/Canvas 插画（PackArtworkView、3伙伴×7表情、岛屿、木桥、树屋、绘本）
│       ├── onboarding/                 # 零账号角色创建页（昵称词块/自定义、形象、年级1–5、伙伴领养）
│       ├── story_theater/              # 分支剧情剧场（拼音、语音、表达式切换、2选1大按钮、绘本解锁卡片）
│       ├── island_map/                 # 橡果森林岛 2D 迷雾地图、顶部成长状态栏、M2 玩法预告弹层
│       ├── bridge_dungeon/             # 魔法修桥舞台、4 种 M1 题型交互卡、温和反馈与通关结算页
│       └── treehouse/                  # 秘密树屋初版（伙伴摸头互动 + 冒险故事绘本画廊）
└── test/
    ├── domain/                         # 纯 Dart 领域单测（成长曲线、StoryPlayerFsm、PlaySessionFsm、4题型判题）
    ├── content_engine/                 # 9 文件解析、索引查询、外链/路径穿越/反商业化安全拦截测试
    ├── data/                           # Drift schemaVersion=1 建表、迁移、事务原子性与回滚、WebStore 契约测试
    ├── security/                       # 静态守卫测试（扫描 pubspec.yaml 与 lib/ 零禁止包与零外链）
    └── features/                       # 角色创建、开场剧场、橡果岛地图、魔法修桥、结算与树屋 Widget 交互测试
```

**分层硬约束**：
- `domain/` 严禁导入 `package:flutter/*`、`package:drift/*`、`dart:io` 或任何平台插件。
- `features/` 严禁直接实例化 SQLite 或读写 JSON 文件，必须通过 Riverpod Provider 注入 `PackRepository`、`GameStorageBundle` 与 `AudioVoiceService`。
- 源码禁止出现硬编码题目文本、答案、单元名称或写死 `dungeon_id` 的业务逻辑（仅 `kBuiltinStarterPackRoot = 'assets/packs/sh-2026-g1s1-starter'` 指向内置包根目录）。

---

## 2. 包依赖清单与安全白名单（`app/pubspec.yaml`）

| 类别 | 包名与版本范围 | 用途 |
|---|---|---|
| 运行时 | `flutter_riverpod: ^2.6.1` | 编译期类型安全状态管理与依赖注入 |
| 运行时 | `go_router: ^14.6.2` | 声明式路由、启动重定向与页面参数传递 |
| 运行时 | `drift: ^2.22.1` | SQLite 类型安全 ORM、事务与版本迁移 |
| 运行时 | `sqlite3_flutter_libs: ^0.5.28` | Android 原生 SQLite 动态库打包 |
| 运行时 | `path_provider: ^2.1.5`、`path: ^1.9.0` | 获取本地应用文档目录拼接数据库路径 |
| 运行时 | `just_audio: ^0.9.42` | 本地离线音频资产播放（主轨） |
| 运行时 | `flutter_tts: ^4.2.2` | 本地系统 TTS 离线兜底朗读（副轨） |
| 运行时 | `collection: ^1.19.0` | 纯 Dart 集合工具（`firstWhereOrNull` 等） |
| 开发/测试 | `flutter_lints: ^5.0.0` | Dart/Flutter 静态规范检查 |
| 开发/测试 | `drift_dev: ^2.22.1`、`build_runner: ^2.4.14` | Drift 表/DAO 代码生成 |
| 开发/测试 | `sqlite3: ^2.6.0` | VM 单测使用 `NativeDatabase.memory()` 零磁盘高速测试 |

**禁止依赖黑名单（自动化测试强制拦截）**：`http`、`dio`、`webview_flutter`、`url_launcher`、`firebase_*`、`google_mobile_ads`、`in_app_purchase`、`purchases_flutter`、`connectivity_plus`、`shared_preferences`（无需另引入，持久化统一由 Drift / WebStorage 承担）。

---

## 3. Drift SQLite 完整表结构（`schemaVersion = 1`，11 张表）

所有时间戳采用 Unix 毫秒整数（`epochMs`）以避免时区解析歧义；表结构严格区分「内容只读索引（内存）」与「用户成长状态（SQLite）」，并一次覆盖 M1–M4 核心字段。

| # | 表名 | 主键 | 核心列定义（对齐真实 JSON 字段） | 启用里程碑 |
|---|---|---|---|---|
| 1 | `child_profiles` | `id` (TEXT) | `nickname`, `avatar_id`, `grade` (1–5), `semester` (`s1`/`s2`), `level` (default 1), `xp` (default 0), `stardust` (default 0), `active_companion_id`, `onboarding_completed` (BOOL), `created_at`, `updated_at`（**严禁账号/邮箱/手机号列**） | M1 |
| 2 | `installed_packs` | `pack_id` (TEXT) | `version`, `edition_year`, `source` (`builtin`/`external_sbp`), `checksum`, `installed_at` | M1（内置）/ M4（外部） |
| 3 | `kp_mastery` | `(profile_id, kp_id)` | `mastery_score` (REAL 0–100), `attempts` (INT), `correct_count` (INT), `last_practiced_at` | M1 |
| 4 | `dungeon_progress` | `(profile_id, dungeon_id)` | `best_stars` (INT 0–3), `clear_count` (INT), `unlocked` (BOOL), `last_cleared_at` | M1 |
| 5 | `companion_states` | `(profile_id, companion_id)` | `bond_points` (INT >= 0), `evolution_stage` (INT 1–3), `equipped_pet_gear_id` (NULLABLE), `unlocked_at`, `updated_at` | M1（亲密度）/ M3（喂食进化装备） |
| 6 | `inventory_items` | `(profile_id, reward_id)` | `category` (`outfit`/`pet_snack`/`room_decor`/`badge`/`title`/`skill`/`equipment`/`craft_material`), `quantity` (INT >= 0), `upgrade_level` (INT 1–5), `equipped_slot` (NULLABLE：`head`/`cloak`/`weapon_tool`/`backpack`/`pet_gear`/`wall_lantern`等), `unlocked_at`, `updated_at` | M1（掉落入库）/ M3（锻造穿戴树屋） |
| 7 | `story_progress` | `(profile_id, story_id)` | `storybook_page_id` (NULLABLE), `completed` (BOOL), `last_choice_ids_json` (TEXT JSON array), `completed_at` | M1 |
| 8 | `session_logs` | `id` (AUTO INT) | `profile_id`, `dungeon_id`, `scenario_type`, `subject`, `duration_sec`, `correct_count`, `total_count`, `correct_rate`, `hints_used`, `stars_earned`, `xp_earned`, `stardust_earned`, `created_at` | M1（写入）/ M3（报告护眼） |
| 9 | `mistake_records` | `id` (AUTO INT) | `profile_id`, `question_id`, `kp_id`, `wrong_answer_json`, `error_tags_json`, `srs_stage` (INT 0–5), `next_review_at`, `resolved_at` (NULLABLE), `created_at` | M1 预建（可写入初错）/ M2 SRS 调度 |
| 10 | `daily_quests` | `id` (TEXT) | `profile_id`, `date_key` (`YYYY-MM-DD`), `template_id`, `cadence` (`daily`/`weekly`), `target_count`, `progress_count`, `claimed` (BOOL), `updated_at` | M3 预建 |
| 11 | `parent_settings` | `profile_id` (TEXT) | `pin_hash` (NULLABLE), `enabled_grades_json`, `enabled_subjects_json`, `daily_limit_minutes` (default 40), `eye_rest_interval_minutes` (default 20), `daily_quest_target` (default 3), `bgm_enabled` (BOOL), `sfx_enabled` (BOOL), `voice_auto_play` (BOOL), `updated_at` | M1（默认音频配置）/ M3（家长门禁） |

### 数据库迁移与 `.sbk` 备份向后兼容策略
- **版本迁移**：`AppDatabase.schemaVersion` 自 `1` 起步，每次结构演进递增版本号并在 `MigrationStrategy.onUpgrade` 编写幂等升级步骤；所有表在 M1 即建立完备索引与约束，避免 M2/M3 早期破坏性变更。M1 配有自动化测试验证 `schemaVersion == 1` 全 11 表创建成功、唯一/主键约束生效及事务回滚一致性。
- **备份兼容性（面向 M3 `.sbk`）**：Android 端数据库固定落盘于 `<appDocDir>/study_buddy.sqlite` 单文件，采用 WAL 模式在导出前执行 `VACUUM INTO` 即可生成一致性快照；备份清单将携带 `db_schema_version` 与 SHA-256，确保 M1 创建的用户存档可无缝升级至 M2–M4。

---

## 4. 核心技术决策（选型理由、备选方案与权衡）

### 决策 1：Android/VM 使用 Drift SQLite，Web 预览使用条件导入轻量存储
- **决定**：在 `domain/repositories/` 定义 5 个纯 Dart 仓库接口及统一的 `GameStorageBundle`（含 `runSettlementTransaction` 原子方法）。`storage_factory.dart` 通过 `if (dart.library.js_interop)` 条件导出：Android 与 VM 单测加载 `DriftGameStorageBundle`（真 SQLite）；Web 预览加载 `WebLocalGameStore`（内存状态 + `window.localStorage` JSON 快照，命名空间 `study_buddy_preview_v1`）。
- **理由**：生产设备是离线安卓平板，必须使用单文件原生 SQLite；而 Web 构建用于研发与视觉快速验收，避开 `sqlite3.wasm` + `drift_worker.js` + `Cross-Origin-Opener-Policy` HTTP 头配置，实现 `flutter build web` 零摩擦运行，且 100% 复用 `domain/`、`content_engine/` 与 `features/`。
- **备选方案**：在 Web 端集成 `drift/wasm.dart` + `sqlite3.wasm` → 需托管额外二进制资产与服务器响应头，增加构建脆弱性且对安卓平板核心产品无收益，故不采用。

### 决策 2：内容包资产确定性同步脚本（`scripts/sync-starter-pack.mjs`）
- **决定**：保留 `content/packs/sh-2026-g1s1-starter/` 为唯一事实源；新增零外部依赖 Node 22 脚本 `scripts/sync-starter-pack.mjs`，执行前先调用 `tools/content-kit` 校验源包，再清空并确定性镜像到 `app/assets/packs/sh-2026-g1s1-starter/`；提供 `--check` 参数用于校验逐文件 SHA-256 零漂移。
- **理由**：Flutter `pubspec.yaml` 打包资产不支持越出工程根目录的 `../content/...` 路径，软链接在 Windows/CI/Android 打包中易失效；确定性镜像 + `--check` 门禁既符合 Flutter 规范又杜绝两份副本漂移。
- **备选方案**：将 `content/` 移入 `app/assets/` → 会破坏 M0 已建立的多端独立内容生产结构（Codex 可脱离 Flutter 独立生产与校验 `content/`），故拒绝。

### 决策 3：M1 题型范围包含 `fill_blank_tiles` + 数据驱动能力检测
- **决定**：`QuestionEvaluator` 与答题 UI 在 M1 实现 4 种题型：`single_choice_visual`、`true_false_visual`、`audio_listen_pick` 以及点选词块填空 `fill_blank_tiles`（展示 `template_text` 与 `tile_bank` 卡片点击填入）。对地图上任意副本，引擎通过纯数据检查 `DungeonCapabilityChecker.checkSupport(dungeon, questions)` 动态判断是否支持当前版本游玩；对需 M2 外壳或题型的节点弹出伙伴友好语音预告。
- **理由**：黄金样例 `dng.g1s1.math.u01_forest_bridge` 真实配置了 `fill_blank_tiles`（`q.g1s1.math.u01_kp01_001`）、`single_choice_visual`、`true_false_visual` 三题。支持 `fill_blank_tiles` 可在不修改任何样例 JSON 的前提下完整跑通 3 块彩虹木板；`audio_listen_pick`（`q.g1s1.english.u01_kp01_001`）则同步在引擎与组件层完整实现并通过单测与 Widget 测试验证。
- **备选方案**：临时修改 `g1s1-starter-dungeons.json` 替换掉 `fill_blank_tiles` → 违背“引擎对齐权威内容契约”原则，故拒绝。

### 决策 4：手写 Riverpod 2.x Provider（仅 Drift 使用 `build_runner`）
- **决定**：状态管理直接使用 `flutter_riverpod` 的 `Provider` / `NotifierProvider` / `AsyncNotifierProvider`，不引入 `riverpod_generator`；仅 `drift_dev` 使用 `build_runner` 生成 `app_database.g.dart`。
- **理由**：减少代码生成复杂度、缩短构建时间并避免 Flutter 3.50 / Dart 3.14 环境下多套 analyzer 插件版本冲突，保持单体架构克制。
- **备选方案**：引入 `freezed` + `json_serializable` + `riverpod_generator` 全家桶 → 对 M1 的 10 余个不可变模型属于过度工程，手写 `const` 不可变类 + `copyWith` + `fromJson` 更透明易调试。

### 决策 5：温暖绘本风 `CustomPainter` 矢量插画库 + `PackArtworkView` 渐进升级
- **决定**：所有视觉资源通过统一组件 `PackArtworkView(mediaRef, fallbackKey)` 渲染：当 `mediaRef.status == 'ready'` 且本地资产存在时直接渲染 `Image.asset`；当 `status == 'planned'` 时无缝渲染自绘温暖绘本风 `CustomPainter` 矢量组件（覆盖米粒/墨墨/泡泡 3 只伙伴 × 7 种表情、橡果森林岛地图、溪流魔法木桥、秘密树屋与绘本页插画）。
- **理由**：M1 在零外网图片、零大型美术二进制前提下仍呈现精致儿童绘本氛围，同时 M4/M5 补齐 WebP 美术资产后零代码改动自动切换。
- **备选方案**：使用粗糙文字占位框或联网拉取图片 → 前者严重削弱儿童可玩性与视觉验收质量，后者直接违反离线与零外链红线。

### 决策 6：双轨离线语音服务（`just_audio` + `flutter_tts` + 安全静默降级）
- **决定**：定义 `AudioVoiceService` 抽象接口（`speak(VoiceScript)`、`stop()`）。运行时先检查 `voiceScript.audioStatus == 'ready'` 且 `audioPath` 存在，满足则走 `just_audio` 播放离线资产；否则调用 `flutter_tts` 按 `locale`（`zh-CN`/`en-US`/`zh-en`）与 `speed`（`slow` 约 `0.42`、`normal` 约 `0.50`）离线朗读；若宿主设备缺少语音引擎或在 Widget 测试环境中，安全捕获异常并保持台词高亮，永不阻塞儿童交互。
- **理由**：解决国产安卓平板 TTS 音色参差与测试环境无原生插件通道的问题，同时为 M2 音频闪避（Audio Ducking）预留清晰接口。

---

## 5. 核心领域公式与路由状态流

### 5.1 领域数值基线（对齐 `docs/GAME_DESIGN_AND_PRODUCTION.md`）
- **升级曲线**：`xpToNextLevel(level) = 100 + (level - 1) * 40`；支持一次发放多级连升并按 `growth_stages[]`（`min_level..max_level`）映射当前称号阶段。
- **星级评定**：按单关首次作答命中率（或答对数/总题数，M1 中首次作答即命中计入首答正确率，且允许答错重答完成铺桥以保障 1 星完成不挫败）对照副本 `star_rules`（`one_star_min_accuracy` / `two_star_min_accuracy` / `three_star_min_accuracy`），完成全部题目保底至少 `1` 星。
- **XP 与掉落**：首通（`clear_count == 0`）发放 `first_clear_xp`，重玩发放 `repeat_clear_xp`；发放 `stardust`、`guaranteed_drops`、达 3 星额外发放 `three_star_bonus_drops`；`material_drops` 使用可注入确定性随机源在 `[min_qty, max_qty]` 区间生成数量（若当前活跃伙伴具备 `material_drop_boost` 技能则首种材料额外 `+1`）；单次通关另增加伙伴亲密度 `+10`。
- **掌握度更新（`kp_mastery`）**：初始 `0`，范围钳位 `[0, 100]`。单题首答正确 `+15 * mastery_weight`，首答错误后重答修正 `+6 * mastery_weight`（温和体现“纠错也有收获”），纯错误 `-8`（最低不低于 0）。
- **亲密度与进化**：`bond_points = current + max(0, delta)`，遍历伙伴 `evolution_stages[]` 取满足 `bond_points >= min_bond_points` 的最高阶段（1–3）。

### 5.2 GoRouter 导航与启动状态流

```mermaid
flowchart LR
    Boot["/boot 加载内容包与本地存档"] --> CheckProfile{"存在 child_profiles?"}
    CheckProfile -- 否 --> Onboarding["/onboarding 零账号角色创建"]
    Onboarding --> StoryOpen["/story/sty.g1s1.acorn_opening 60秒开场剧场"]
    CheckProfile -- 是 --> CheckIntro{"onboarding_completed?"}
    CheckIntro -- 否 --> StoryOpen
    CheckIntro -- 是 --> Island["/island 橡果森林岛 2D 迷雾地图"]
    StoryOpen --> Island
    Island -- "点击树屋入口" --> Treehouse["/treehouse 秘密树屋 + 绘本画廊"]
    Treehouse --> Island
    Island -- "点击可玩副本" --> PreCheck{"有未看/需播 before_story_id?"}
    PreCheck -- 是 --> PreStory["/story/:beforeStoryId 战前剧情"]
    PreStory --> Bridge["/dungeon/:dungeonId 魔法修桥舞台"]
    PreCheck -- 否 --> Bridge
    Bridge --> Result["结算层 (星级/XP/星尘/材料)"]
    Result -- "若有 victory_story_id" --> VicStory["/story/:victoryStoryId 胜利剧情"]
    VicStory --> Island
    Result -- "无胜利剧情" --> Island
```

---

## 6. 风险与缓解措施

| 风险 | 影响 | 缓解措施 |
|---|---|---|
| **Web 与 Android 存储双轨行为漂移** | Web 验收通过但 Android SQLite 事务存在差异 | 两者严格实现同一组 5 个仓库接口，并编写共享的仓库契约测试套同时跑通 `DriftGameStorageBundle`（VM 内存 SQLite）与 `WebLocalGameStore`。 |
| **平板分辨率差异导致横屏 UI 溢出** | 小尺寸平板（如 1024×600dp）或竖屏回退出现 RenderFlex overflow | 核心舞台全部使用 `LayoutBuilder` + 响应式分栏/比例缩放，并在 Widget 测试中专门用 `1024×600` 与 `1280×800` 双尺寸验收零溢出。 |
| **安卓平板缺失中文/英文离线 TTS 或测试无平台通道** | 点击朗读卡死或抛出 `MissingPluginException` | `AudioVoiceService` 所有底层插件调用加 `try/catch` 降级保护，Widget 测试注入可控 `FakeAudioVoiceService` 断言朗读触发，UI 始终同步显示台词与拼音。 |
| **Drift 生成代码与表定义不同步** | 编译报错或迁移测试失败 | 在任务流中明确执行 `dart run build_runner build --delete-conflicting-outputs` 并配套 `flutter analyze` 与 Drift 建表/事务单测门禁。 |
| **内容包更新后忘记重新同步 `app/assets/`** | App 运行旧内容包引发验收错位 | 新增 `node scripts/sync-starter-pack.mjs --check` 校验命令作为交付前必跑门禁。 |

---

## 7. 演进与回滚说明

- 本设计为 M1 首次建立 `app/` 工程与 `schemaVersion = 1` 基线，不修改 `content/`、`content-spec/` 或 `tools/content-kit/` 既有产物，回滚成本极低。
- 面向 M2–M4 的扩展点均已在 M1 预留就位：11 张 SQLite 表已一次性建好、`QuestionEvaluator` 与题型渲染器按 `gameplay_type` 策略分发、`DungeonStageView` 按 `game_mode.kind` 策略分发、`PackArtworkView` 与 `AudioVoiceService` 原生支持从 `planned` 平滑过渡到 `ready` 本地媒体资产。
