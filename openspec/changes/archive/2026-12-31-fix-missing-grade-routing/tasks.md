# Tasks

## 1. 默认年级

- [x] 1.1 约束岛屿和分册的默认选择，补装与返回后恢复档案年级。运行 `cd app && flutter test --no-pub test/domain/course_scope_test.dart` 及年级状态回归测试。
- [x] 1.2 检查预习、微课、辅导、素养及学习直达路径，验证无隐式跨级入口和学科限制回归。运行对应 Widget 和路由测试。

## 2. 年级引导

- [x] 2.1 加入建档说明、准备页、跨级体验和返回入口。用 Widget 测试覆盖 1024×528 和 1280×800 下的新旧档案。
- [x] 2.2 长按家长验证后定位目标年级，验证取消、成功、重启与卸载。运行 `cd app && flutter test --no-pub test/features/grade_library_widget_test.dart` 和准备页回归测试。

## 3. 内部验收

- [x] 3.1 校验 Schema、内容零漂移和项目规则。运行 `npm --prefix tools/content-kit test`、`node scripts/sync-starter-pack.mjs --check`、`node scripts/build-grade-packs.mjs --check`、`node scripts/harness/check-harness.mjs`。
- [x] 3.2 更新版本及说明，运行 `cd app && flutter analyze --no-pub && flutter test --no-pub` 和 `openspec validate --all --strict`。
- [x] 3.3 构建 `flutter build web --release --no-pub`，在真实浏览器验证选三年级到授权选装、进入本年级课程并刷新保留的流程。
- [x] 3.4 构建 `flutter build apk --release --no-pub`，用 `apksigner verify --print-certs` 与 `aapt dump badging` 核对内部签名、应用 ID 和递增版本。
