# offline-video-lesson-player Specification

## Purpose

定义 Study Buddy 离线微课视频双模式播放引擎（对齐 `content-spec/schemas/video-lesson.schema.json` 与 `content-spec/VIDEO_AND_AUDIO_SPEC.md`），涵盖本地 MP4 与同步 WebVTT 字幕播放、分镜绘本与语音自动降级、中段暂停互动小问无缝衔接、大按钮平板播控及完结结算与护眼联动。

## ADDED Requirements

### Requirement: 微课双模式离线播放引擎与自动分镜降级
微课播放引擎 SHALL 对齐 `content-spec/schemas/video-lesson.schema.json`，隐藏 `production_status == "draft_script"` 草稿。当 `production_status` 为 `rendered`/`verified` 且本地 MP4 存在时，经可测试抽象 `VideoPlaybackDriver`（仅本地文件/资产）播放并叠加 `.vtt` 或分镜字幕；若为 `storyboard_ready`/`assets_generated`、缺 MP4 或解码异常且 `fallback_slideshow_ready == true`，MUST 无缝降级至分镜图文 + `AudioVoiceService.speak(narration)` 朗读模式。

#### Scenario: 启航包分镜就绪微课自动以有声绘本分镜模式离线播放
- **GIVEN** 启航包微课 `vid.g1s1.math.u01_add10_story` 的 `production_status == "storyboard_ready"` 且 `fallback_slideshow_ready == true`，本地无 MP4 文件
- **WHEN** 儿童进入 `/video/vid.g1s1.math.u01_add10_story` 并依次浏览 `sc01`、`sc02` 与 `sc04`
- **THEN** 播放器自动启用分镜绘本降级模式，展示 `PackArtworkView` 绘本画面、`on_screen_text`、1–2 年级默认拼音及分段进度条，并调用 `AudioVoiceService.speak(scene.narration)` 离线朗读且触发 BGM 闪避

#### Scenario: 离线 MP4 就绪时经 VideoPlaybackDriver 播放并同步渲染 WebVTT 字幕
- **GIVEN** 某已安装微课的 `production_status == "verified"` 且对应本地 MP4 与 `.vtt` 字幕文件均存在，测试注入受控 `VideoPlaybackDriver`
- **WHEN** 儿童打开该微课并将播放进度推进至 `12` 秒与 `30` 秒
- **THEN** 引擎仅使用本地文件/资产源初始化 `VideoPlaybackDriver`（零网络请求），画面上方/底部同步渲染对应时间窗的大字字幕与当前分镜段高亮，支持播放/暂停/重播

#### Scenario: 原生视频解码初始化失败时平滑降级为分镜模式绝不白屏崩溃
- **GIVEN** 某 `verified` 微课本地 MP4 存在且 `fallback_slideshow_ready == true`，但运行环境模拟 `VideoPlaybackDriver.initialize` 抛出解码异常
- **WHEN** 儿童打开该微课播放页
- **THEN** 引擎捕获异常并自动切换至分镜绘本 + 语音降级模式，正常展示全部 `scenes[]` 与旁白朗读，绝不展示报错崩溃页

#### Scenario: draft_script 草稿微课不对儿童展示
- **GIVEN** 内容包中同时包含一条 `production_status == "draft_script"` 与一条 `production_status == "storyboard_ready"` 微课
- **WHEN** 儿童打开微课剧场 `/videos`
- **THEN** 列表仅展示可播放微课，草稿微课被自动过滤隐藏

### Requirement: 中段暂停互动小问（pause_check）与 3 级提示无缝衔接
`VideoLessonSessionFsm` SHALL 追踪微课各分镜与已完成互动集合；无论处于离线 MP4 模式或分镜降级模式，当播至 `beat_type == "pause_check"` 且配置 `pause_question_id` 的分镜时 MUST 自动暂停，嵌入式复用 `QuestionInteractionPanel`（全 11 题型）与 `HintLadderPanel`（3 级不剧透提示 + 温和错因反馈）。答对庆祝后自动恢复继续播放且不再重复卡住同一互动点。

#### Scenario: 播至 sc03 暂停小问时答错获温和提示、答对后无缝续播至口诀收尾
- **GIVEN** 儿童正在观看 `vid.g1s1.math.u01_add10_story`（`sc03` 为 `pause_check`，关联 `q.g1s1.math.u01_kp02_001`）
- **WHEN** 播至 `sc03` 自动暂停弹出互动小问，儿童先点击 L1 启发提示并提交错误答案，再提交正确答案 `"B"`
- **THEN** 错答时展示伙伴温和鼓励与 `error_diagnosis.kid_feedback`（不强制踢出，且将错题记入待入库集合），答对后播放庆祝动效并自动恢复进入 `sc04` 口诀收尾镜

#### Scenario: 离线 MP4 模式下越过 pause_check 时间点自动暂停并在答对后恢复视频
- **GIVEN** 测试驱动 `VideoPlaybackDriver` 播放含 `pause_check`（`start_sec = 20`）的 `verified` 微课
- **WHEN** 播放位置推进至 `20` 秒，儿童在弹出层答对关联题目
- **THEN** 引擎在 `20` 秒立即调用 `driver.pause()` 并展示互动题面板；答对确认后标记该 `scene_id` 已完成并调用 `driver.play()` 继续播放，拖动回看或前进不再死循环锁死

### Requirement: 微课剧场儿童入口、平板大按钮播控与完结结算守卫
应用 SHALL 提供儿童微课列表页 `/videos` 与播放舞台 `/video/:videoId`，并在预习侦察页（`/preview`）及主岛探索坞提供便捷入口，所有按钮热区 MUST >= `56dp` 且在 `1024×600` 与 `1280×800` 横屏零溢出。进入 `/video/:videoId` MUST 调用 `PacingNotifier.setInActivePlaySession(true/false)` 接入护眼与每日上限体面收尾；完结后单事务原子发放轻量探索 XP/星尘、记录 `session_logs`（`scenario_type: "video_lesson"`）并推进 `preview` 任务与当日签到。

#### Scenario: 从预习侦察或主岛进入微课剧场看完结算并跨重启保留记录
- **GIVEN** 角色位于 `1024×600` 横屏平板的主岛或 `/preview` 预习侦察页
- **WHEN** 点击「微课剧场」入口打开 `vid.g1s1.math.u01_add10_story`，使用大按钮播控完成全部 4 镜（含 `sc03` 互动小问）并领取完结奖励，随后重启应用
- **THEN** 全程无布局溢出，完结事务原子增加角色 XP/星尘、写入 `session_logs`（`scenario_type == "video_lesson"`）、更新关联 `kp_mastery` 并触发当日签到与 `preview` 日/周任务推进，重启后全部记录一致

#### Scenario: 微课播放期间触达每日时长上限允许体面看完当前微课
- **GIVEN** 角色正在 `/video/vid.g1s1.math.u01_add10_story` 观看微课（`isInActivePlaySession == true`）
- **WHEN** 播放期间今日累计学习时长达到家长设定的每日上限
- **THEN** 系统不粗暴中断微课播放，允许孩子体面看完本节微课并领取完结奖励，离开播放页后平滑进入「今日冒险圆满结束」画面
