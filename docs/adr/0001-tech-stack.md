# ADR-0001: Use Flutter + Drift + Riverpod for Android Tablet App and Node.js CLI for Content Kit

**Date**: 2026-12-29
**Status**: accepted
**Deciders**: Project Owner, Antigravity

## Context

Study Buddy（学伴冒险）是一款面向上海小学 1–5 年级（五·四学制，沪教版 2026 体系）儿童独立使用的本地离线游戏化学习 APP，优先运行在安卓平板，严守零账号、零社交、零广告、零内购、零外链、无后端微服务红线，且要求内容与引擎严格分离，由多人借助 Claude Code、Antigravity 与 Codex 协同迭代。我们需要在写任何应用代码前确定主应用与内容工具链的技术栈。

## Decision

我们采用双层解耦技术栈：
1. **移动端应用本体（`app/`）**：使用 **Flutter 3.x (Dart 3.x)** + **Riverpod 2.x**（不可变状态管理）+ **GoRouter**（路由隔离儿童端与家长门禁）+ **Drift (SQLite)**（类型安全本地持久化与迁移）+ **`just_audio` + `flutter_tts` 双轨离线音频** + **`video_player`（ExoPlayer/Media3 离线 MP4）** + **Flutter 动画 / Rive / Lottie（2D 状态机）**，优先编译交付安卓平板 APK/AAB。
2. **内容校验与打包工具链（`tools/content-kit/`）**：使用 **Node.js 22 CLI + Ajv (Draft 2020-12)**，与移动端框架完全解耦，负责内容包 Schema 校验、跨文件引用闭环检查、儿童安全扫描与 `.sbp` 离线打包。

## Alternatives Considered

### Alternative 1: Kotlin + Jetpack Compose + Room（纯原生 Android）
- **Pros**: APK 体积最小，安卓底层 API（Media3、SAF、沉浸模式）零封装层，性能最优。
- **Cons**: Gradle/JVM 编译与冷启动偏重；UI 自动化验证多依赖 Robolectric 或模拟器，Agent 迭代反馈慢于 `flutter test`；2D 游戏化动效与分层换装样板代码更多；100% 绑定 Android，后续无桌面预览能力。
- **Why not**: 本项目由多 Agent 高频迭代并强调丰富儿童互动玩法，Flutter 在离线原生能力不输的前提下提供更快的无模拟器测试闭环与更自然的 2D 动效表达。

### Alternative 2: React + TypeScript + Vite + Capacitor（WebView 混合套壳）
- **Pros**: TS/React 生态与 AI 编码速度极快，桌面浏览器预览最直接，与 JSON Schema 校验同语言。
- **Cons**: 国产安卓平板（华为/小米/联想/荣耀）系统 WebView 碎片化严重，离线音频自动播报、大包读取与拖拽手势稳定性风险高；SQLite、文件系统、TTS 仍需 Capacitor 原生插件桥接，反而增加双运行时维护成本；IndexedDB 在低存储空间下存在清理风险。
- **Why not**: 目标是长期儿童平板原生感游戏化 APP，WebView 兼容与存储可靠性风险偏高。

### Alternative 3: Unity / Godot 游戏引擎
- **Pros**: 2D/3D 游戏表现力与粒子/骨骼管线最完整。
- **Cons**: 中文拼音注音排版、图文阅读卡、家长配置表单、SQLite 学情聚合与纯逻辑单元测试繁琐且包体臃肿。
- **Why not**: 违背反过度工程与小步快速验收约束。

## Consequences

### Positive
- **流畅儿童平板体验**：Skia/Impeller 60/120fps 自绘，横屏平板适配、2D 伙伴状态机与 11 种互动题型交互体验一致。
- **极速 Agent 测试闭环**：`flutter test` 无模拟器即可运行纯领域单测、30 天虚拟玩家跑测机器人与 Widget 交互测试。
- **内容生产与移动端解耦**：纯 Node.js 22 的 `tools/content-kit/` 让未装 Flutter SDK 的 Codex/Claude Code 环境也能 100% 独立生产并验证内容包。
- **可靠离线数据与备份**：Drift/SQLite 单库快照易于实现版本迁移与 `.sbk`（ZIP + SHA-256）一键原子备份恢复。

### Negative
- 团队应用代码开发需具备 Flutter/Dart 工具链（云端 Antigravity VM 已预装 Flutter 3.50 + Android SDK 34–36；本地协作者需安装 Flutter）。
- 音视频及多年级资源不能全部硬打进主 APK，必须坚持内置启航包 + 外部 `.sbp` 离线包架构。

### Risks
- **国产平板 TTS 音色机械/缺英语**：采用内容包预生成离线音频优先 + `flutter_tts` 自动降级 + 字幕高亮双轨策略缓解。
- **离线视频撑大包体**：强制 H.264 720p30 + AAC 单节 `<= 15MB`，并支持 `fallback_slideshow_ready` 有声分镜幻灯片降级。
- **沪教版 2024–2026 教材微调**：掌握度与错题永久绑定规范 `kp_id` 而非教材单元序号。
