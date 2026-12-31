# interactive-question-engine Specification

## Purpose

定义 Study Buddy 全 11 种声明式儿童互动题型的纯 Dart 判题规则、错因匹配及平板优先交互渲染器，确保所有符合 `content-spec/schemas/question-item.schema.json` 的学科与综合素养题目均可零硬编码、100% 离线流畅运行。

## Requirements

### Requirement: 全 11 种互动题型纯 Dart 确定性判题与错因诊断
纯 Dart 领域层 `QuestionEvaluator` SHALL 完整支持 `content-spec/schemas/question-item.schema.json` 定义的全部 11 种 `gameplay_type` 判题（含多选无序集合比对、连线/分类键值映射比对、排序/填空/分步有序数组比对、热点集合比对及离线跟读自评确认），并按 `error_diagnosis` 匹配温和鼓励反馈与 `error_tag`。

#### Scenario: 多选、连线、分类与排序题型确定性判题
- **GIVEN** 引擎分别加载 `multi_choice_visual`、`matching_pairs`（`q.g1s1.chinese.u01_kp01_001`）、`sorting_buckets`（`q.g1s1.literacy.u01_kp01_001`）与 `ordering_sequence` 题目
- **WHEN** 依次提交合法正确答案（含乱序多选数组）与典型错误答案
- **THEN** 多选忽略选项顺序判定正确，连线与分类逐项比对键值映射，排序严格核验顺序，答错时准确命中对应 `error_diagnosis` 温和反馈与 `error_tag`

#### Scenario: 分步引导、看图点选热点与离线跟读题型判题
- **GIVEN** 引擎分别加载 `step_by_step_guided`（`q.g1s1.math.u01_kp02_002`）、`spot_and_tap` 与 `speak_repeat`（`q.g1s1.english.u01_kp01_002`）题目
- **WHEN** 分步题提交步骤选项数组、热点题提交点中 `hotspot_id` 集合、跟读题提交自评完成信号
- **THEN** 3 种题型均确定性返回 `AnswerEvaluation` 与温和语音反馈，且零外部网络调用

### Requirement: 连线配对、双模式分类桶与排序接龙儿童交互面板
策略分发面板 `QuestionInteractionPanel` SHALL 为 `matching_pairs` 提供彩色弧线点选连线与撤销交互，为 `sorting_buckets` 提供「点选分配 + 拖拽磁吸」双模式照顾低龄儿童，为 `ordering_sequence` 提供点选排次与移位调整，且全部交互卡片高度 MUST >= `72dp`、间距 >= `12dp`。

#### Scenario: 语文象形字连线配对支持弧线连接与点击撤销
- **GIVEN** 答题舞台渲染 `q.g1s1.chinese.u01_kp01_001`（日/月/水/火 4 组配对）
- **WHEN** 儿童先点左侧 `L1` 再点右侧 `R1` 完成首组连线，点击已连线卡片撤销后重新配齐 4 对并点击确认提交
- **THEN** 界面绘制柔和彩色连接弧线，支持随时撤销重连，4 对配齐提交后判题通过并播放庆祝反馈

#### Scenario: 上海垃圾分类桶支持点选分配与拖拽双模式
- **GIVEN** 答题舞台渲染 `q.g1s1.literacy.u01_kp01_001`（棕色湿垃圾桶与蓝色可回收物桶）
- **WHEN** 儿童采用点选物品再点目标桶（或拖拽至带磁吸热区的目标桶）将 4 件物品全部分类并提交
- **THEN** 物品清晰归入对应分类桶并支持点击撤回，全部投对后触发正确反馈，横屏视口零溢出

#### Scenario: 排序接龙按点选顺序拼接并支持重排调整
- **GIVEN** 答题舞台渲染含 4 个 `sequence_items` 的 `ordering_sequence` 题目
- **WHEN** 儿童依次点选卡片排入序号槽，点击某槽位撤回后重新按正确顺序排齐并提交
- **THEN** 序号徽章直观标明当前位置，提交后按精确顺序完成判题

### Requirement: 多选确认、分步引导解构、看图点选热点与响应式防溢出布局
`QuestionInteractionPanel` SHALL 渲染 `multi_choice_visual`（多选勾选后统一确认）、`step_by_step_guided`（按 `steps[]` 逐步答对推进，单步误选展示该步 `step_hint` 且不重置前序步骤）与 `spot_and_tap`（基于 `x_pct`/`y_pct`/`radius_pct` 在绘本画布判定热点）；多选项与 5+ 词块面板 MUST 采用响应式 `Wrap`/分栏布局防溢出。

#### Scenario: 分步引导应用题逐步推进并在单步答错时展示温和步内提示
- **GIVEN** 答题舞台加载 `q.g1s1.math.u01_kp02_002`（小鸭加法两步分步引导题）
- **WHEN** 第 1 步先误选 `MINUS` 再改选 `PLUS`，随后第 2 步选择 `N8`
- **THEN** 第 1 步误选时弹出该步 `step_hint` 温和指引并记录错因，答对后锁定第 1 步并展开第 2 步，两步全对即判题通过

#### Scenario: 多选确认、看图点选热点与 6 词块面板在 1024x600 平板下零溢出
- **GIVEN** 在 `1024×600` 横屏平板视口分别渲染 5 选项 `multi_choice_visual`、含 3 个 `hotspots` 的 `spot_and_tap` 及 6 词块 `fill_blank_tiles`
- **WHEN** 儿童分别完成多选确认、点击目标热点坐标或点选词块提交
- **THEN** 页面零 `RenderFlex` 溢出，所有主按钮热区 >= `56dp`，热点按百分比半径准确高亮并完成判题

### Requirement: 100% 离线开口跟读舞台（speak_repeat）
渲染 `speak_repeat` 题型时，界面 SHALL 严格离线运行（严禁调用云端语音识别或在线评测 API）：先提供慢速示范语音播报 `target_utterance`，再提供 >= `72dp` 大麦克风模仿跟读按钮与温和声波节奏动画，播完后展示「再听示范」与「我读好啦」自评确认按钮，鼓励低龄儿童自信开口。

#### Scenario: 一年级英语跟读题完全离线完成示范听读与开口打卡
- **GIVEN** 设备处于完全离线状态，舞台加载 `q.g1s1.english.u01_kp01_002`（`target_utterance: "Hello! I am Mimi."`）
- **WHEN** 儿童先点击示范小喇叭听读，再点击大麦克风模仿跟读观看柔和声波动画，随后点击「我读好啦」完成打卡
- **THEN** 题目判定完成并播报鼓励语音，全程零网络权限请求与第三方语音 API 依赖

### Requirement: 平板长题可发现剩余操作

系统 SHALL 在横屏等可用高度有限且题目还有隐藏操作时提供明确的滚动引导，无需联网、键盘快捷键或语音。

#### Scenario: 在短屏完成长题

- **GIVEN** 平板可用区域为 1024×528，长题末尾选项或确认控件尚未显示
- **WHEN** 孩子点按滚动引导并作答
- **THEN** 可看到余下操作并完成提交，滚动不改变已有选择或泄露答案
- **AND** 重启后再次进入长题仍按当前布局判断，短题、到底或答对反馈阶段不留多余指引，答错可重试时按剩余内容决定是否提示
