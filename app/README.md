# 学伴冒险客户端

本地横屏 Flutter 应用，支持 Android 和 Web。家庭内部安装、分册目录、样片、外部备份和升级方法见[家庭指南](../docs/RELEASE.md)。当前两种 APK 使用相同调试证书，仅限内部验收。

## 开发与复验

使用 Flutter 3.50.0、Dart 3.14、JDK 21 和 Android SDK 36。在仓库根目录安装 Node 24 和 `tools/content-kit` 锁定的依赖。日常开发保留 `pubspec.lock`、Drift 生成文件、原启航资源和已验真的五个年级包。

```sh
npm ci --prefix tools/content-kit
node scripts/sync-starter-pack.mjs --check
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
- [内容和编译方法](../content/extensions/README.md)
- [自动化和设备验收记录](../docs/QA.md)
- [离线签名和交付流程](../docs/RELEASE.md)
