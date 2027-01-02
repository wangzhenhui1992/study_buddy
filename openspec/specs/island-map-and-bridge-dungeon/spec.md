# island-map-and-bridge-dungeon Specification

## Purpose

定义《星光群岛》橡果森林岛 2D 绘本迷雾地图、纯 Dart 副本答题与结算引擎 `PlaySessionFsm`、首个轻游戏外壳「魔法修桥 (`bridge_builder`)」舞台交互与双轨离线语音播报，构成完整可玩学习闭环。

## Requirements

### Requirement: 数据驱动的橡果森林岛 2D 绘本迷雾地图
冒险主界面 SHALL 从内容包读取 `stories.islands` 与 `dungeons[].map_node` 渲染全部可玩地图节点，在顶部 HUD 与探索坞中提供 >= `56dp` 快捷入口直达秘密树屋（`/treehouse`）、铁匠铺（`/forge`）、星光商城（`/shop`）、任务板（`/quests`，带可领奖角标）及预习/实验室/错题/素养 4 场景，并在角落提供需长按 2 秒触发的家长门禁图标，确保横屏平板零溢出。

#### Scenario: 岛屿地图按内容包坐标渲染全部节点并动态评估解锁规则
- **GIVEN** 角色已进入橡果森林岛（`isl.g1.acorn_forest`）且尚未通关任何副本
- **WHEN** 地图页面渲染 `g1s1-starter-dungeons.json` 中全部 4 个 `map_node` 与底部儿童探索坞
- **THEN** 「森林数字桥」「错题迷雾山谷」「绿色家园分类大冒险」均显示为开放可玩节点，需前置 1 星的「顽皮松果大王」显示为锁定迷雾节点，无硬编码坐标且全部节点与探索坞按钮热区均 >= `56dp`

#### Scenario: 点击暂未开放的 M2 游戏外壳节点展示友好语音预告
- **GIVEN** 测试夹具或未来扩展包中存在声明未注册 `game_mode.kind` 或未支持题型的节点（沿用能力降级预告契约，而启航包全部 4 个节点均已开放可玩）
- **WHEN** 儿童在地图上点击该未注册扩展节点
- **THEN** `DungeonCapabilityChecker` 优雅弹出伙伴温和预告卡片（带语音朗读与「去森林数字桥」等推荐可玩引导按钮），绝不崩溃或白屏

#### Scenario: 通过主岛底部探索坞一键进入预习、作业辅导、错题清雾站与素养探索
- **GIVEN** 角色位于橡果森林岛主地图且本地存在 1 道未解决错题
- **WHEN** 儿童依次查看并点击底部探索坞中的「预习侦察」「学伴实验室」「错题清雾站」「素养探索」大按钮
- **THEN** 错题清雾站按钮展示待清雾角标，全部 4 个入口均准确跳转至对应离线场景页面且横屏布局零溢出

#### Scenario: 主岛顶部 HUD 接入铁匠铺、星光商城、任务板与长按 2 秒家长入口且零溢出
- **GIVEN** 角色位于 `1024×600` 或 `1280×800` 横屏平板下的橡果森林岛主地图，且存在 1 项已完成可领取的每日任务
- **WHEN** 渲染主岛界面并依次点击「秘密树屋」「铁匠铺」「星光商城」「任务板」及测试角落家长入口短按与 2 秒长按
- **THEN** 全部按钮热区 >= `56dp` 且布局零溢出，任务板显示可领奖角标并准确跳转各离线页面，角落家长入口仅在长按满 2 秒时唤起家长门禁

### Requirement: 副本答题与结算领域引擎（PlaySessionFsm）
纯 Dart 领域层 SHALL 扩展 `PlaySessionFsm` 与 `MistakeDungeonAssembler`（对齐 `question-item.schema.json`、`dungeon.schema.json` 与 `gamification-catalog.schema.json`）：支持全 11 题型与 SRS 结算，接入 `EquipmentBonusCalculator` 生效增益（`free_l1_hint`、`stardust_bonus`、`mistake_xp_boost`、`companion_bond_boost`、`combo_sparkle_visual`），并在 `buildAllSubjectStationDungeon` 去除启航包专属默认 ID 硬编码。

#### Scenario: 首通森林数字桥 3 题全对结算 3 星、掉落与掌握度
- **GIVEN** 角色零装备首次进入 `dng.g1s1.math.u01_forest_bridge`（依次含 `fill_blank_tiles`、`single_choice_visual`、`true_false_visual` 3 题）
- **WHEN** 依次提交正确答案 `["T4"]`、`"B"`、`"F"` 完成结算
- **THEN** 引擎评定 3 星，发放 `first_clear_xp = 60`、`stardust = 20`、固定与满星掉落、区间的 `rew.mat.acorn_wood`/`rew.mat.star_ore` 材料，并将关联 2 个 `kp_id` 掌握度正向提升

#### Scenario: 重玩已通关副本发放递减经验并保留最高星级
- **GIVEN** 角色已以 3 星通关过 `dng.g1s1.math.u01_forest_bridge`
- **WHEN** 再次游玩该副本并以 2 星成绩结算
- **THEN** 引擎发放 `repeat_clear_xp = 25`（而非首通 60 XP），同时 `dungeon_progress.best_stars` 保持最高记录 3 星且 `clear_count` 加 1

#### Scenario: 英语听音选图题型判题与错因反馈匹配
- **GIVEN** 引擎加载 `q.g1s1.english.u01_kp01_001`（`audio_listen_pick`）
- **WHEN** 提交错误选项 `"B"` 后再提交正确选项 `"A"`
- **THEN** 首次提交命中 `error_diagnosis` 中 `trigger_value == "B"` 的温和鼓励反馈，再次提交 `"A"` 判定正确并推进流程

#### Scenario: 错题副本首答清雾显著提升掌握度并输出 SRS 晋级变更
- **GIVEN** 角色进入 `dng.g1s1.math.u01_mistake_mist` 复习 2 道到期错题并均首答正确
- **WHEN** `PlaySessionFsm` 执行结算计算
- **THEN** 结算结果包含对应 `mistakeSrsUpdates` 晋级记录，且关联 `kp_mastery` 获得高于普通重试的显著正向掌握度增幅

#### Scenario: 穿戴装备与伙伴增益真实影响副本星尘、错题经验与免费提示系数
- **GIVEN** 角色穿戴 `stardust_bonus: 0.1`、`mistake_xp_boost: 0.15` 与 `free_l1_hint: 1` 装备进入副本或错题迷雾副本
- **WHEN** 使用首次 L1 提示并全对通关完成 `PlaySessionFsm.calculateSettlement`
- **THEN** 星尘按 `+10%` 结算、错题副本经验按 `+15%` 结算、首次 L1 提示不扣满星且掌握度保留系数为 `1.0`，同时自动推进关联日/周任务与当日签到

#### Scenario: 全学科错题清雾站构造器无启航包专属硬编码 ID
- **GIVEN** 调用 `MistakeDungeonAssembler.buildAllSubjectStationDungeon` 且传入自定义内容包的动态 `kpIds`、`guaranteedDrops` 与 `materialDrops`（或空列表）
- **WHEN** 检查生成的动态副本对象
- **THEN** 副本不硬编码 `sh54.g1.s1.math.u01.kp01`、`rew.pet_snack.honey_pinecone` 或 `rew.mat.star_ore`，完全由调用方从当前 `LoadedContentPack` 动态注入

### Requirement: 魔法修桥轻游戏外壳舞台与温和儿童交互
进入 `bridge_builder` 副本时 SHALL 先检查并播放 `story_triggers.before_story_id` 战前剧情（如 `sty.g1s1.forest_bridge_pre`），随后进入自绘溪流木桥舞台。每答对 1 题铺设发光彩虹木板并触发伙伴跳跃过河动画；答错时严禁刺耳惩罚或红叉羞辱，仅轻晃选项并展示 `error_diagnosis.kid_feedback` 温和鼓励且允许重答。答题卡高度 MUST >= `72dp`、间距 >= `12dp` 并带 `300ms` 防连点保护。

#### Scenario: 魔法修桥全流程答对铺设 3 块彩虹木板并通关
- **GIVEN** 儿童在橡果森林岛点击「森林数字桥」节点
- **WHEN** 完成战前剧情 `sty.g1s1.forest_bridge_pre` 后，依次答对 3 道题（含数字词块填空、单选与判断）
- **THEN** 每答对 1 题对应木板发光落位且伙伴向前跳跃一格，3 块木板全部铺齐后进入通关结算页

#### Scenario: 答错题目时给予伙伴温和鼓励且不阻塞继续闯关
- **GIVEN** 儿童在魔法修桥第 2 题误选错误答案 `"A"`
- **WHEN** 引擎判定该次作答未命中标准答案
- **THEN** 选项卡轻微摇晃并弹出伙伴温和鼓励气泡（读取 `error_diagnosis` 的 `kid_feedback`），儿童可重新选择正确答案继续铺设木板

### Requirement: 通关结算页、胜利剧情衔接与双轨离线语音
副本完成 SHALL 在单次本地事务中原子落库角色升级、星尘、掉落、亲密度、副本进度、`kp_mastery`、错题 SRS 变更与 `session_logs`；建档、剧情与副本结算异步提交 MUST 以 `try/catch/finally` 防止异常卡死；语音服务支持本地音频优先、TTS 降级、Audio Ducking 与 SFX 钩子；`AndroidManifest.xml` MUST 用 `tools:node="remove"` 剥离传递依赖 `ACCESS_NETWORK_STATE`。

#### Scenario: 结算页落库后重启应用全部进度完整保留
- **GIVEN** 儿童在副本或错题清雾结算页领取星级、XP、星尘、锻造材料与错题 SRS 进展后返回地图
- **WHEN** 杀进程并重新启动应用
- **THEN** 角色等级/经验、星尘、背包材料、副本迷雾解锁状态及 `mistake_records` 的 `srs_stage` 与 `next_review_at` 与重启前完全一致

#### Scenario: 配置了胜利剧情的副本在结算后顺利触发胜利剧场
- **GIVEN** 任意通关副本配置了有效的 `story_triggers.victory_story_id`（如 `sty.g1s1.pinecone_boss_victory`）
- **WHEN** 儿童在结算页点击观看胜利故事按钮
- **THEN** 应用自动衔接进入对应胜利分支剧情剧场并在完成后收藏其故事绘本页（如 `pg.g1s1.pinecone_king_friends`）

#### Scenario: 离线音频缺失时语音服务自动降级不中断交互
- **GIVEN** 当前台词或 `audio_listen_pick` 题目的 `audio_status` 为 `"tts_only"` 或 `"planned"`，课程和应用都没有该台词的可用录音
- **WHEN** 页面自动朗读或儿童点击小喇叭按钮
- **THEN** `AudioVoiceService` 触发 BGM 闪避至 `0.25` 并尝试经过验证的已安装本地音色（缺失引擎时保留题目和交互），结束后在 `finally` 中恢复 BGM 原音量，原已关闭时保持静音

#### Scenario: 异步持久化抛出异常时界面温和提示且提交按钮自动恢复可点
- **GIVEN** 自动化测试注入存储写入失败异常，模拟建档、剧情完成、预习结算或副本结算保存出错
- **WHEN** 儿童点击提交按钮触发异步持久化
- **THEN** 加载态在 `finally` 块安全复位并显示温和重试提示，提交按钮绝不永久灰置卡死

#### Scenario: AndroidManifest 剥离传递依赖网络状态权限且保持零网络权限
- **GIVEN** 静态安全守卫测试扫描 `app/android/app/src/main/AndroidManifest.xml`
- **WHEN** 核验权限声明与合并约束
- **THEN** 主清单不含 `android.permission.INTERNET`，且 `android.permission.ACCESS_NETWORK_STATE` 明确带有 `tools:node="remove"` 属性

### Requirement: 内置点读独立于系统语音服务

应用 SHALL 优先使用课程就绪录音，随后使用应用内与请求文本及语种匹配的本地录音，再尝试可验证的离线语音。内置资源覆盖原启航包和随版五个分册的朗读稿，保留现有 `content-spec/schemas/common.schema.json`、`question-item.schema.json`、`learning-material.schema.json`、`story-chapter.schema.json`、`video-lesson.schema.json`、`gamification-catalog.schema.json` 与 `dungeon.schema.json` 的数据约定。

#### Scenario: 断网且没有语音引擎时手动朗读

- **GIVEN** 设备没有系统语音服务，已安装随版课程且关闭自动朗读
- **WHEN** 孩子在故事、预习、题干、提示、听力、跟读或分镜点击朗读
- **THEN** 播放当前文字对应的本地语音，保留原文、拼音和作答。数学运算符有读法，英语示范能听到对应的英语

#### Scenario: 保留旧档覆盖升级

- **GIVEN** 旧应用已安装本次随附的三年级分册
- **WHEN** 覆盖安装新应用，断网冷启动后打开同一题并点读
- **THEN** 不需要重装分册、清除数据或下载语音，不改变进度及设置

#### Scenario: 替换、停止和失败

- **GIVEN** 朗读正在加载、播放或等待系统语音回应
- **WHEN** 再次点读、离开页面、应用进入后台或播放超时
- **THEN** 旧句不会在下一句或新页面恢复，不误报中断为错误，结束后音乐按偏好恢复。无法播放的有效请求给出非阻塞提示，保留当前交互且不显示技术日志

#### Scenario: 兼容外部课件

- **GIVEN** 外部课程内容与内置文字不同，设备只提供网络或尚未安装的音色
- **WHEN** 孩子请求朗读
- **THEN** 已就绪的本地录音优先。找不到录音时不发送文本、不误播同编号旧录音、不请求系统下载，仍可使用图文
