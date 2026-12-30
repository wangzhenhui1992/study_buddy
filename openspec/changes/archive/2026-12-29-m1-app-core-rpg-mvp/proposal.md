# Proposal

## Why

M0（`m0-content-kit-validator`）与 M0.5（`story-and-game-spec`）已完成 10 份 Draft 2020-12 内容契约、离线校验打包工具链及一年级黄金样例内容包 `sh-2026-g1s1-starter`，但仓库尚未建立可运行、可安装在安卓平板上实际游玩的 Flutter 客户端。为验证“内容与引擎完全分离、100% 离线儿童安全、以剧情与轻游戏驱动学习”的产品核心假设，我们需要在 **M1** 交付首个端到端可玩、可持久化的儿童学习 RPG 最小闭环（MVP）。

## What Changes

- **对应里程碑**：`M1`（可运行 Flutter 游戏 MVP：剧情 + 岛屿 + 副本 + 树屋，见 `docs/ROADMAP.md`）。
- **建立 Flutter 3.x 双目标工程骨架与持久化双轨适配（`app/`）**：
  - 初始化支持 `android,web` 目标平台的 Flutter 3.x（Riverpod 2.x + GoRouter + Drift SQLite）离线单体工程，采用 `domain/` → `content_engine/` → `data/` → `features/` 4 层模块化架构。
  - 定义面向 M1–M4 演进的完整 11 张 Drift SQLite 表结构（`schemaVersion = 1` 及迁移测试），Android 与 VM 单测直连 SQLite；Web 预览构建通过条件导入使用轻量内存/WebStorage 适配器实现零 WASM 摩擦视觉验收，两者共用 100% Domain 与 UI。
- **建立声明式内容包同步与运行时加载引擎**：
  - 新增确定性内容包同步脚本 `scripts/sync-starter-pack.mjs`，先执行 `content-kit validate` 再同步 `content/packs/sh-2026-g1s1-starter/` 至 `app/assets/packs/sh-2026-g1s1-starter/`，支持 `--check` 零漂移校验。
  - 实现 `PackRepository`，运行时完整解析全部 9 份 JSON（manifest、curriculum、materials、questions、dungeons、videos、gamification、stories、shop_forge），构建内存只读索引并施加运行时零外链（`http://`/`https://`/`www.`）与防路径穿越（`..`）安全防线，应用源码零硬编码学科与剧情内容。
- **实现纯 Dart 核心领域层与状态机（零 Flutter/IO 依赖）**：
  - 角色成长与养成规则：XP 升级曲线 `xp_to_next(L) = 100 + (L - 1) * 40`、4 成长阶段映射、星尘与锻造材料累计、伙伴亲密度只增不减与 3 阶段进化阈值判定。
  - 分支剧情状态机 `StoryPlayerFsm`：离线 DAG 节点遍历、选项 `bond_delta` 累加、终态 `is_ending` 奖励汇总与 `storybook_page` 解锁。
  - 副本答题与结算引擎 `PlaySessionFsm`：支持 M1 互动题型判题（`single_choice_visual`、`true_false_visual`、`audio_listen_pick`，并兼容黄金样例包魔法修桥副本首题 `q.g1s1.math.u01_kp01_001` 所使用的点选词块填空 `fill_blank_tiles`，确保不篡改样例包即可完整打通 3 块彩虹木板）、1–3 星评定、首通/重玩 XP、星尘、亲密度、材料掉落计算及 `kp_mastery` 更新。
- **交付儿童平板优先绘本风格可玩 UI（横屏 16:10/16:9 优先）**：
  - 温暖护眼绘本风视觉系统（`#FFF9EE` 奶油底色、大触控热区 >= 56dp、答题卡 >= 72dp、间距 >= 12dp、防连点 300ms 防抖）及自绘矢量/Canvas 插画组件（宠物多情绪立绘、橡果森林岛地图、魔法木桥舞台、秘密树屋场景），无外部网络图亦可呈现精致童趣体验。
  - 首次启动零账号角色创建（预设昵称词块 + 自定义输入、形象选择、年级 1–5、领养米粒/墨墨/泡泡）。
  - 60 秒开场分支互动剧情剧场（驱动 `sty.g1s1.acorn_opening`，含伙伴表情、1–2 年级拼音、语音朗读按钮、2 选 1 分支与绘本页收集）。
  - 橡果森林岛屿迷雾地图（由 `stories.islands` 与 `dungeons[].map_node` 驱动，支持节点解锁评估、通关后迷雾消散与点击进入副本；M2 专属玩法节点展示温和语音预告而不崩溃）。
  - 首个轻游戏外壳副本「魔法修桥 (`bridge_builder`)」（触发 `before_story_id` 战前剧情 → 答对铺设发光彩虹木板并触发伙伴跳跃过河动画 → 答错温和鼓励与 `error_diagnosis` 反馈 → 双轨离线语音朗读）及通关结算页（星级弹出、经验升级条、星尘与锻造材料掉落、支持触发 `victory_story_id` 胜利剧情），杀进程重启后全部进度保留。
  - 秘密树屋初版（点击伙伴触发 `pet_interactions.pet_tap` 弹跳动画与语音回应，翻看与重听已收集的故事书绘本页）。

### Scope 边界

- **In Scope**：
  - `app/` Flutter 3.x 安卓平板/Web 双目标骨架、11 张 Drift 表结构（`schemaVersion = 1`）与 Web 预览轻量持久化适配器。
  - `scripts/sync-starter-pack.mjs` 与 `PackRepository` 全 9 份 JSON 解析及运行时安全防线。
  - 纯 Dart 领域引擎（角色成长、伙伴亲密度、`StoryPlayerFsm`、`PlaySessionFsm` 与 4 种 M1 题型判题、结算与 `kp_mastery` 更新）。
  - 绘本风视觉系统、矢量/Canvas 插画组件、双轨离线语音服务（`just_audio` + `flutter_tts` 降级）及 6 大页面流（角色创建 → 开场剧场 → 橡果森林岛地图 → 魔法修桥副本与结算 → 秘密树屋初版）。
  - 全套单元测试、Drift 迁移测试、Widget 交互测试、Android Debug APK 构建与 Web 预览构建验收。
- **Out of Scope（留给后续里程碑）**：
  - 其余 7 种互动题型（`multi_choice_visual`、`matching_pairs`、`sorting_buckets`、`ordering_sequence`、`speak_repeat`、`step_by_step_guided`、`spot_and_tap`）、其余 4 种轻游戏外壳（`magic_kitchen`、`bubble_sorting`、`boss_beam_battle`、`treasure_hunt`）、预习导学卡、作业 3 级提示梯 UI、错题 SRS 调度与错题迷雾副本 → **M2**。
  - 完整铁匠铺锻造/升星/合成、星光商城星尘购买与轮换池、5 槽位装备穿戴、日/周任务与温和打卡、20 分钟护眼休息与每日时长上限、家长门禁完整配置/学情报告与 `.sbk` 备份恢复 → **M3**。
  - 离线微课 MP4/分镜播放器与外部 `.sbp` 内容包平板导入管理 → **M4**。

### 儿童安全与离线可用性检查

- **零账号与零隐私收集**：本地角色档案仅含儿童自选昵称、形象、年级与伙伴，无登录/注册/手机号/设备指纹，无任何云端同步或埋点 SDK。
- **零社交、零广告、零内购**：不引入社交聊天、排行榜、广告位、支付或随机盲盒；`pubspec.yaml` 严禁引入网络请求、WebView、广告或付费 SDK。
- **100% 本地离线与零外链**：全部内容包 JSON 随 APK 离线打包并由 `PackRepository` 在运行时再次拦截任何 `http://`/`https://`/`www.` 文本或 `..` 路径；飞行模式下全链路可玩。
- **儿童正向交互与护眼规范**：无负面红叉或严厉惩罚，答错仅触发柔和摇晃与伙伴鼓励；主按钮 >= 56dp、答题卡 >= 72dp、低饱和暖米白护眼底色。

### 可运行验收标准

1. `node scripts/sync-starter-pack.mjs --check` 与 `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter` 退出码均为 `0`。
2. `cd app && flutter analyze` 0 error / 0 warning，且静态安全检查确认 `app/lib/` 与 `app/pubspec.yaml` 零外链与零禁止依赖。
3. `cd app && flutter test` 全部通过（涵盖核心领域单测、Drift `schemaVersion = 1` 与事务持久化测试、`PackRepository` 9 文件解析与安全拦截测试、核心页面 Widget 交互测试）。
4. `cd app && flutter build apk --debug` 成功产出可安装的安卓平板 Debug APK；`cd app && flutter build web --no-tree-shake-icons`（或标准 `flutter build web`）成功产出 Web 视觉验收构建。
5. 端到端离线游玩闭环可复现：首次启动创建角色领养米粒 → 60 秒开场分支剧场并收藏第 1 页绘本 → 进入橡果森林岛地图点击「森林数字桥」 → 观看战前剧情并通关 3 题铺桥（含答错温和鼓励与语音按钮）→ 结算获得星级、XP、星尘与锻造材料，地图迷雾消散并解锁后继节点状态 → 进入树屋摸头互动并查看已收藏绘本页 → 杀进程重启后进度完整保留。

## Capabilities

### New Capabilities
- `app-foundation-persistence`: Flutter 3.x 安卓平板/Web 双目标离线单体工程骨架、11 张面向 M1–M4 的 Drift SQLite 表与版本迁移基础设施、Web 预览轻量存储适配，以及角色成长曲线与伙伴亲密度领域规则。
- `content-pack-runtime`: 声明式内容包确定性同步机制与运行时 `PackRepository`，解析全部 9 份内容包 JSON、构建只读跨文件索引并执行运行时儿童安全零外链/防路径穿越防线。
- `child-onboarding-story-theater`: 零账号儿童角色创建、纯 Dart 分支对话状态机 `StoryPlayerFsm`、60 秒开场绘本剧情剧场（拼音、语音与分支选择），以及秘密树屋初版伙伴摸头互动与绘本页收藏阅览。
- `island-map-and-bridge-dungeon`: 《星光群岛》橡果森林岛 2D 绘本迷雾地图、副本答题与结算引擎 `PlaySessionFsm`（含 4 种 M1 题型与 `kp_mastery`/掉落结算）、魔法修桥轻游戏外壳舞台及双轨离线语音播报。

### Modified Capabilities
<!-- 本次 M1 为应用端全新能力落地，不修改既有 M0/M0.5 的内容包标准与工具链行为规格。 -->

## Impact

- 新增脚本：`scripts/sync-starter-pack.mjs`（内容包同步与漂移检查）。
- 新增 Flutter 工程目录：`app/`（`pubspec.yaml`、`analysis_options.yaml`、`android/`、`web/`、`assets/packs/sh-2026-g1s1-starter/`、`lib/domain/`、`lib/content_engine/`、`lib/data/`、`lib/features/`、`test/`）。
- 只读消费既有契约与内容包：`content-spec/schemas/*.schema.json`、`content/packs/sh-2026-g1s1-starter/`、`tools/content-kit/`（不改动其源码与样例 JSON）。
- 归档本变更完成后将同步更新 `docs/ROADMAP.md` 中 M1 里程碑状态。
