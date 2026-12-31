# 学伴冒险验收记录

## M4 微课与内容包

在 Flutter 3.50.0、Dart 3.14、JDK 21 环境执行。记录对应交接后补齐的 M4 代码。M5 的分级课程与最终打包单独复验。

| 环节 | 经过验证的结果 |
| --- | --- |
| 启航包与内容工具 | `node tools/content-kit/bin/content-kit.mjs validate content/packs/sh-2026-g1s1-starter`、`node scripts/sync-starter-pack.mjs --check` 通过。9 个文件逐字节相同。 `npm --prefix tools/content-kit test` 通过 46 项。 |
| Flutter | 在 `app/` 内运行 `flutter analyze --no-pub` 无问题，`flutter test --no-pub --reporter expanded --concurrency=3` 通过 339 项。 |
| 跨工具链 | `app/test/features/m4_e2e_video_and_sbp_import_test.dart` 由 Node 生成带新岛的包，测试篡改拦截、家长导入、切岛、微课答错与提示、过关、关闭重开数据库及卸载。逐项对比经验、掌握度、通关、错题和日志。 |
| 构建 | `flutter build apk --debug --no-pub`、`flutter build web --no-pub` 成功。合并清单无联网、读取网络状态或录音权限。标准 JavaScript Web 构建运行通过，`flutter_tts` 的可选 WebAssembly 预检仍提示 JS 互操作兼容性问题。 |
| 规范 | `node scripts/harness/check-harness.mjs` 三端通过。归档前 `openspec validate --all` 18/18 通过，包含 M5 规划。 |
| 浏览器 | Chromium 156，1024×600 与 1280×800。通过 13 个截图检查点。只允许本机同源静态资源，拦截记录、HTTP 错误和页面异常均为空。 |
| Android | Android 10、API 29、1024×600 横屏软件模拟器，飞行模式关闭 Wi-Fi 和移动数据。安装、中文首屏、建档、进入开场剧场及调试版覆盖安装通过。软件模拟器的启动耗时不作为平板性能数据。 |

### 复现真实浏览器路径

需要 Node 22 以上、已安装的 content-kit 依赖、Python Playwright 和本机 Chromium。先在 `app/` 构建 Web，再从仓库根目录运行下列命令。

```sh
python3 scripts/qa/web_offline_smoke.py
```

脚本将静态服务限制在回环地址，用临时浏览器档案和 Node 生成的灯塔湾测试包操作 UI。新建档案，走完开场，长按家长门禁并解答动态算式，取消一次文件选择后导包，换岛，答错暂停题并查看提示，改答完成。在大屏刷新确认 20 经验、10 星尘与一条错题仍在。二次确认卸载后验证地图和历史。输出在 `app/build/qa-web/`，包含各步截图和 `results.json`。浏览器刷新与独立数据库冷重启分别验证。

本轮曾发现备用音效触发 404、Web 的卸载按钮缺字、小屏可用高度缩减时昵称换行挤占年级控件。已改用资源索引、继承本地字体并调整昵称热区，加入回归测试。未测试第三方云存储、实体平板或儿童现场操作。
