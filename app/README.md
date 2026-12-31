# 学伴冒险客户端

本地横屏 Flutter 应用，支持 Android 和 Web。家庭内部安装、分册目录、样片、外部备份和升级方法见[家庭指南](../docs/RELEASE.md)。当前两种 APK 使用相同调试证书，仅限内部验收。

## 开发与复验

使用 Flutter 3.50.0、Dart 3.14、JDK 21 和 Android SDK 36。在仓库根目录安装 Node 24 和 `tools/content-kit` 锁定的依赖。日常开发保留 `pubspec.lock`、Drift 生成文件、原启航资源和已验真的五个年级包。

```sh
npm ci --prefix tools/content-kit
node scripts/sync-starter-pack.mjs --check
node --test --test-isolation=none scripts/curriculum/*.test.mjs
node scripts/build-grade-packs.mjs --check
cd app
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded --concurrency=3
flutter build apk --debug --no-pub
flutter build apk --release --no-pub
flutter build web --no-pub
cd ..
python3 -B scripts/qa/check_release.py
```

测试需要本机回环通信，并在原生测试中链接 SQLite。Web 构建的字体和 CanvasKit 随应用分发。用本机静态服务启动 `build/web/`。浏览器进度绑定访问来源，请固定主机名与端口。

- [架构与数据边界](../docs/ARCHITECTURE.md)
- [按单元找课与教材适用范围](../docs/TEXTBOOK_ALIGNMENT.md)
- [内容和编译方法](../content/extensions/README.md)
- [自动化和设备验收记录](../docs/QA.md)
- [离线签名和交付流程](../docs/RELEASE.md)

## 验证旧版课程升级

常规测试使用随应用发布的年级包。在仓库根目录导出 1.1.0 的五份旧包可额外复测升级、错题与重启。保留旧版 Web 静态目录时也可在同一回环地址复测实际浏览器中的版本切换。

```sh
previous="$(mktemp -d)"
git archive a3b71fe app/assets/grade_library | tar -x -C "$previous"
(cd app && flutter test --no-pub \
  --dart-define=STUDY_BUDDY_PREVIOUS_LIBRARY="$previous/app/assets/grade_library" \
  test/data/grade_library_end_to_end_test.dart)
python3 -B scripts/qa/web_chapter_upgrade.py --previous /path/to/1.1.0/web
```

Web 流程需先构建当前版本，在本机具备 Python Playwright 和 Chromium。升级脚本在隔离的浏览器档案内新建练习进度，不需要家庭备份。

## 验证三年级选课

在仓库根目录运行以下命令，覆盖三年级开场、家长验证、主动体验一年级、装入本年级课程、完成微课、重启和卸载复装。最后一条命令使用保留的 1.2.0 Web 构建，在同一来源验证已有档案升级。

```sh
python3 -B scripts/qa/web_grade_routing.py --width 1024
python3 -B scripts/qa/web_grade_routing.py --width 1280
python3 -B scripts/qa/web_grade_routing.py --previous /path/to/1.2.0/web --out app/build/qa-grade-upgrade
```

还可用选装样课检查剧场的首屏与答题操作。设 `sample` 为轻量版 `.sbp` 的绝对路径，在仓库根目录执行下列命令即可同时检查旧包升级。

```sh
(cd app && flutter test --no-pub --reporter expanded --concurrency=2 \
  --dart-define=STUDY_BUDDY_PREVIOUS_LIBRARY="$previous/app/assets/grade_library" \
  --dart-define=STUDY_BUDDY_CINEMA_SBP="$sample")
```
