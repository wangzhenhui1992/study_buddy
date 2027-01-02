# Tasks

## 1. 复现与语音制作

- [x] 1.1 复核 1.3.0 发布包、朗读路径和无系统 TTS 的 Android 环境。运行 `flutter test --no-pub test/data/offline_tts_driver_test.dart test/data/audio_voice_service_test.dart test/features/cross_grade_pinyin_widget_test.dart`，记录旧行为与实机待核对项。
- [x] 1.2 提取六个包和常用界面朗读稿，处理运算、数字、中英混读和拼音。用 `python3 -B -m unittest discover -s scripts/voice` 检查代表句、空稿、归一化和数量。
- [x] 1.3 建立本地语音制作、压缩与索引工具，标明工具来源和许可。用小样验证可解码、响度与文本对应，开始制作全量离线录音。

## 2. 播放服务

- [x] 2.1 按需读取内置语音，验证来源优先级、缺项、异常、过期和本地播放。运行 `flutter test --no-pub test/data` 中的音频测试。
- [x] 2.2 改进系统离线语音候选处理、播放取消和错误区分。运行 `flutter test --no-pub test/data/offline_tts_driver_test.dart test/data/audio_voice_service_test.dart`，确认不调用网络音色、不串音。
- [x] 2.3 区分手动点读和自动播报，处理离页与后台停止、保留手动点读的非阻塞提示。用 Widget 测试覆盖自动关闭、重复操作、失败及重新点读。

## 3. 家长试听与资源验收

- [x] 3.1 在家长配置中心增加中英文试听和本地排查指引。用 Widget 测试覆盖门禁、切换、退出、失败以及短屏布局。
- [x] 3.2 打包全部随版语音并逐条核验，检查覆盖、索引、可解码性、响度和典型语句。运行 `node scripts/build-grade-packs.mjs --check`、`node scripts/sync-starter-pack.mjs --check` 和内容工具 `npm test`，确认 Schema、原课包与资产未变。

## 4. 回归与交付

- [x] 4.1 更新版本、安装说明、架构与验收记录，执行 `flutter analyze --no-pub`、完整 `flutter test --no-pub`（含旧包、微课与领域测试）。
- [x] 4.2 构建 Android、Web，复核版本、应用 ID、签名、权限和资源。用无系统引擎的断网 Android 升级测试和浏览器复测检查点读、试听、重播、退出、失败回退及进度保留。
- [x] 4.3 记录实测证据，运行 `node scripts/harness/check-harness.mjs` 和 `openspec validate --all --strict`，复核改动及下载清单。

## Workflow follow-up

- 合并规格并归档变更，复验后提交并推送至原仓库。
- 保留 1.3.0，发布同签名的 1.3.1 家庭预发布版，核对公开下载与校验值。
