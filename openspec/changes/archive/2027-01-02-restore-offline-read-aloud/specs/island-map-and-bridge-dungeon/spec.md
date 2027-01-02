# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
