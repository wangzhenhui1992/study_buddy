# child-onboarding-story-theater Specification

## Purpose

定义零账号儿童首次启动角色创建、纯 Dart 离线分支剧情状态机 `StoryPlayerFsm`、60 秒开场互动绘本剧场，以及秘密树屋初版的伙伴摸头互动与故事绘本页收集体验，让上海小学低年级儿童独立可玩且有温暖陪伴感。

## Requirements

### Requirement: 零账号儿童首次启动角色创建
应用首次启动检测到本地无角色档案时，SHALL 自动路由至零账号角色创建页（严禁手机号、邮箱、密码或登录按钮），支持儿童通过预设趣味昵称词块或自定义输入起名、挑选角色形象、选择上海小学 1–5 年级，并从内容包 `starter_available: true` 列表领养初始伙伴（米粒/墨墨/泡泡）。确认后落库 `child_profiles` 与 `companion_states`，全部交互按钮热区 MUST >= `56dp`。

#### Scenario: 首次启动选择预设昵称词块与小狐狸米粒并完成创建
- **GIVEN** 本地数据库为空，内置启航内容包已加载
- **WHEN** 儿童点选预设昵称词块（如「星光小果」）、选择一年级、领养 `cmp.mili_fox` 并点击「开启冒险」按钮
- **THEN** 本地持久化新角色（Lv.1、`xp = 0`、`stardust = 0`、`grade = 1`）与初始伙伴记录，并自动进入开场 60 秒剧情剧场

#### Scenario: 已存在角色档案重启应用后直接跳过创建页
- **GIVEN** 本地已保存完成首次创建与开场剧情的角色档案
- **WHEN** 杀进程并重新启动应用
- **THEN** 应用直接路由至橡果森林岛主地图，保留原有昵称、等级、星尘与伙伴状态

### Requirement: 离线分支对话状态机（StoryPlayerFsm）
纯 Dart 领域层 SHALL 实现声明式分支对话状态机 `StoryPlayerFsm`（对齐 `content-spec/schemas/story-chapter.schema.json`），支持从 `entry_node_id` 起步、线性 `next_node_id` 推进、`choices[]` 分支跳转与 `bond_delta` 累计、访问保护防死循环，以及抵达 `is_ending: true` 终态时汇总节点 `reward_ids`、总亲密度增量与可选 `storybook_page` 解锁结果。

#### Scenario: 分支选择产生差异化剧情节点与亲密度增量
- **GIVEN** `StoryPlayerFsm` 加载 `sty.g1s1.acorn_opening` 并推进至含 2 选 1 选项的 `open_02` 节点
- **WHEN** 分支 A 选择 `ch_wave`（`bond_delta = 10`），分支 B 选择 `ch_pat`（`bond_delta = 15`）并均推进至 `open_04` 终态
- **THEN** 两条路径分别经过 `open_03a` 与 `open_03b` 后安全收敛至 `is_ending: true`，累计亲密度分别为 `10` 与 `15`，并均产出奖励 `rew.pet_snack.honey_pinecone` 与绘本页 `pg.g1s1.acorn_arrival`

#### Scenario: 非法悬空跳转或环路节点触发安全异常
- **GIVEN** 单元测试构造一个 `next_node_id` 不存在或形成节点环路的异常剧情对象
- **WHEN** `StoryPlayerFsm` 尝试推进该节点
- **THEN** 状态机立即抛出 `StoryGraphException`，绝不陷入死循环或静默卡死

### Requirement: 60 秒开场绘本剧场与低龄拼音语音引导
剧情剧场页面 SHALL 采用低饱和暖米白绘本风格与自绘伙伴多情绪矢量立绘（支持 7 种 `CompanionExpression`），在角色 `grade <= 2` 时默认展示台词的 `pinyin_text` 拼音辅助，提供 >= `56dp` 语音重播按钮播报 `voice_script`，并以 >= `72dp` 大卡片按钮呈现 2 选 1 分支选项。开场剧场完成后 SHALL 原子保存 `story_progress`、奖励物品、伙伴亲密度并自动进入橡果森林岛地图。

#### Scenario: 一年级角色在开场剧场查看拼音并点击大按钮完成分支互动
- **GIVEN** 一年级角色刚完成创建进入 `sty.g1s1.acorn_opening` 剧场
- **WHEN** 界面展示当前台词，儿童点击语音朗读按钮并依次完成继续与 2 选 1 大按钮分支直至终态
- **THEN** 1–2 年级模式下屏幕清晰显示 `pinyin_text`，伙伴立绘随 `expression` 切换表情，完成后收藏 `pg.g1s1.acorn_arrival` 绘本页并进入橡果森林岛地图

### Requirement: 秘密树屋初版伙伴摸头互动与绘本页收集
应用 SHALL 提供秘密树屋页面，渲染自绘温暖树屋场景与当前伙伴立绘。点击伙伴区域（热区 >= `72dp`）时触发弹跳开心动效，并播报 `content-spec/schemas/gamification-catalog.schema.json` 中 `pet_interactions.pet_tap` 语音与对话气泡；页面同时展示从 `story_progress` 读取的已收藏 `storybook_page` 绘本画廊，支持离线翻看与重听朗读。

#### Scenario: 在树屋点击伙伴获得正向动效与语音回应
- **GIVEN** 角色当前活跃伙伴为 `cmp.mili_fox` 并已进入秘密树屋
- **WHEN** 儿童点击树屋中的小狐狸米粒立绘
- **THEN** 米粒播放弹跳与星星粒子动效，弹出 `pet_interactions.pet_tap.text` 对话气泡并触发对应语音朗读

#### Scenario: 树屋绘本画廊离线展示并重听已收集故事书页
- **GIVEN** 角色已完成开场剧情并解锁 `pg.g1s1.acorn_arrival`，随后重启应用进入秘密树屋
- **WHEN** 儿童打开「冒险故事绘本」面板并点击第 1 页的朗读按钮
- **THEN** 面板准确显示第 1 页标题、温暖插画与 `summary_text`，点击朗读可离线播报 `storybook_page.voice_script`
