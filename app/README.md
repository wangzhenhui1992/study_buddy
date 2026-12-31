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

常规测试使用随应用 1.3.0 发布的 1.2.0 年级包。在仓库根目录分别导出应用 1.1.0 和 1.2.1 的五份旧包，可额外复测两代课程升级、错题与重启。保留旧版 Web 静态目录时也可在同一回环地址复测实际浏览器中的版本切换。

```sh
previous="$(mktemp -d)"
aligned="$(mktemp -d)"
git archive a3b71fe app/assets/grade_library | tar -x -C "$previous"
git archive 6c9d474 app/assets/grade_library | tar -x -C "$aligned"
(cd app && flutter test --no-pub \
  --dart-define=STUDY_BUDDY_PREVIOUS_LIBRARY="$previous/app/assets/grade_library" \
  --dart-define=STUDY_BUDDY_ALIGNED_LIBRARY="$aligned/app/assets/grade_library" \
  test/data/grade_library_end_to_end_test.dart)
python3 -B scripts/qa/web_chapter_upgrade.py --previous /path/to/1.1.0/web
python3 -B scripts/qa/web_chapter_upgrade.py --previous /path/to/1.2.1/web
python3 -B scripts/qa/web_lesson_discovery.py --out app/build/qa-lesson-discovery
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
  --dart-define=STUDY_BUDDY_ALIGNED_LIBRARY="$aligned/app/assets/grade_library" \
  --dart-define=STUDY_BUDDY_CINEMA_SBP="$sample")
```

## 家庭目录与练习册

在仓库根目录执行。构建 PDF 需要 Python 3.11 以上、Playwright、Chromium、中文字体和 PyMuPDF。离线课程目录只需 Python 标准库。练习册校验逐页核对目录、书签、页内跳转、文字、选项与署名。十册一起检查时，还会核对[家庭共学选课单](../docs/FAMILY_PRACTICE.md)中的册次、标题、页码和题数。

```sh
python3 -B scripts/release/build_catalog.py --out app/build/catalog
python3 -B scripts/release/workbooks.py --out app/build/workbooks
python3 -B scripts/qa/check_workbooks.py app/build/workbooks
```

仅需一册时，生成与检查命令都可加 `--book g3s2` 等册次。若另有使用同一证书签名的 ARM64 安装包，可在 `scripts/qa/check_release.py` 或 `scripts/release/assemble.py` 命令上加 `--arm64 <已签名的平板 APK>`，检查 16 KiB 对齐、证书以及全部共享文件与通用版相同。

## 从同一通用包生成平板验收版

在仓库根目录执行。此流程适用于当前最低 API 24 的 1.3.0 构建，保留通用版的包名、版本号和构建号，仅排除两套非 ARM64 动态库。不要改动通用包。设置 `ANDROID_HOME`，用 `SIGNING_STORE` 和 `SIGNING_ALIAS` 指向签署通用包的本地密钥库和别名。按签名工具提示在本机输入口令。私钥及口令均不随源码或安装包分发。

```sh
set -eu
temp="$(mktemp -d)"
tools="$ANDROID_HOME/build-tools/36.0.0"
python3 - "$temp" <<'PY'
from pathlib import Path
from sys import argv
from zipfile import ZipFile, ZipInfo

with ZipFile("app/build/app/outputs/flutter-apk/app-release.apk") as source, \
     ZipFile(Path(argv[1]) / "arm64.apk", "x") as target:
    for entry in source.infolist():
        if entry.filename.startswith(("lib/armeabi-v7a/", "lib/x86_64/")):
            continue
        info = ZipInfo(entry.filename, entry.date_time)
        info.create_system = entry.create_system
        info.external_attr = entry.external_attr
        target.writestr(info, source.read(entry), entry.compress_type, compresslevel=9)
PY
"$tools/zipalign" -P 16 4 "$temp/arm64.apk" "$temp/arm64-aligned.apk"
"$tools/apksigner" sign --ks "$SIGNING_STORE" --ks-key-alias "$SIGNING_ALIAS" \
    --v1-signing-enabled false --v2-signing-enabled true \
    --v3-signing-enabled false --v4-signing-enabled false \
    --out "$temp/StudyBuddy-1.3.0-arm64.apk" "$temp/arm64-aligned.apk"
python3 -B scripts/qa/check_release.py --arm64 "$temp/StudyBuddy-1.3.0-arm64.apk"
```

只有证书相同的包才能覆盖此验收版。换环境后自动生成的调试证书通常不同。对外上架前应规划独立的正式签名与升级流程。
