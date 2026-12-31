# Study Buddy（学伴冒险）

面向**上海小学 1–5 年级（五·四学制，沪教版 2026 体系）**的本地离线游戏化学习 APP。
用 **「角色养成 + 日常任务 + 副本挑战」** 承载预习、课后巩固、作业辅导、错题复习、习惯养成与综合素养六大场景，让孩子独立打开、愿意每天坚持，同时坚持 **零账号、零社交、零广告、零内购、零外链、100% 本地离线可备份**。

---

## 下载 Android 家庭验收版

支持 Android 7.0 及以上平板。请从下表选择一份安装包。不确定设备型号时选通用版。若浏览器拦截 APK 下载，可改用 ZIP，解压后点其中的 APK。升级前请长按「家长」2 秒，进入「离线备份 → 另存到设备」导出档案，再覆盖安装。如提示签名冲突，请保留原应用和数据。

| 适用设备 | 直接安装 | 解压后安装 | 核对 APK |
| --- | --- | --- | --- |
| 小米 Pad 等 64 位 ARM 平板 | [APK · 35.1 MiB](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/5e557b6640d830817427bb7cfd6adfab3e0abf25/StudyBuddy-1.2.1-arm64.apk) | [ZIP · 22.8 MiB](https://github.com/wangzhenhui1992/study_buddy/archive/refs/tags/android-1.2.1-arm64.zip) | [SHA-256](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/5e557b6640d830817427bb7cfd6adfab3e0abf25/SHA256SUMS.txt) |
| 通用版，支持 ARM64、32 位 ARM 和 x86_64 | [APK · 78.9 MiB](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/52f7eb9328ee1b55c1ba3f1e7283def26197c66c/StudyBuddy-1.2.1-internal-release.apk) | [ZIP · 42.6 MiB](https://github.com/wangzhenhui1992/study_buddy/archive/refs/tags/android-1.2.1-universal.zip) | [SHA-256](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/52f7eb9328ee1b55c1ba3f1e7283def26197c66c/SHA256SUMS.txt) |

[查看 v1.2.1 预发布说明](https://github.com/wangzhenhui1992/study_buddy/releases/tag/v1.2.1) · [安装与备份指南](docs/RELEASE.md) · [旧版 1.2.0](https://github.com/wangzhenhui1992/study_buddy/releases/tag/v1.2.0)

## 当前状态

**1.2.1（构建号 4）家庭内部验收版**，支持 Android 横屏平板和本地 Web。两个安装包均为 Release 构建，沿用 1.2.0 的调试证书签名，仅供家庭非商业试用。请妥善保管未加密的学习备份。

**修复选三年级却进入一年级修桥关的问题。** 共同开场后，未安装本年级课程的孩子会看到准备页。家长长按黄色按钮 2 秒并完成验证，点「安装课程 → 返回冒险」，就能进入对应岛屿。三年级请在「珊瑚灯塔岛」选择上、下册，点「按单元找课」。若孩子主动体验其他年级，点「回到 3 年级」或重启即可返回。[查看三年级选课图解](docs/GRADE_3.md)。

原启航包保持不变。家长可在「内容包管理」离线选装[五份分级拓展](content/extensions/README.md)，覆盖一至五年级上下册的语文、数学、英语和综合素养，共 492 课、2149 题。每课配导学、互动分镜和副本。家长可按学期与学科选课，卸载课程后保留学习历史。旧家庭可在「内容包管理」确认将课程 1.0.0 切换到 1.1.0。

地图新增「按单元找课」。[教材对照说明](docs/TEXTBOOK_ALIGNMENT.md)列出沪教数学 195 个知识点和英语 46 个主题的实际册次，区分目录草案、旧版过渡、通用主题和原创拓展。家长可用离线目录按图谱编号、单元或活动名检索，点开活动名还能回看相关基础课。

另附[《米粒的星灯桥》样课](content/extensions/cinema/README.md)。导入后打开「微课剧场 → 1 年级上册 → 数学」，带独立插画或影片的课排在前面。Android 可播放带字幕的 100 秒本地影片，解码失败时可切换绘本。Web 导入轻量版后使用六幅分镜。影片在第 70 秒、绘本在第 4 页结束时邀请孩子回答同一道小问。

开发环境、复验步骤和设备边界见[客户端说明](app/README.md)及[验收记录](docs/QA.md)。[教材对照规格](openspec/specs/textbook-alignment/spec.md)和[年级课程规格](openspec/specs/grade-expansion-library/spec.md)约定了来源校验、各册适用范围和升级要求。项目按非商业家庭学习用途交付，课程目录的参考来源、改编说明和署名见[拓展教案](content/extensions/README.md)。

[M4 与 M5](docs/ROADMAP.md#各里程碑详细范围与验收标准) 已通过家庭内部软件验收。分册选装和设备交付要求已归入[分册课程规格](openspec/specs/grade-expansion-library/spec.md)与[离线家庭交付规格](openspec/specs/offline-family-distribution/spec.md)。实体平板复验及教学观察仍待完成。

---

## 核心文档导航

| 文档 | 用途 |
|------|------|
| [AGENTS.md](AGENTS.md) / [CLAUDE.md](CLAUDE.md) | Claude Code、Antigravity、Codex 统一入口、**OpenSpec 开发方式**与开发红线 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 系统框架设计、已确认技术选型（理由/备选/风险）、核心引擎与数据模型 |
| [docs/GAME_DESIGN_AND_PRODUCTION.md](docs/GAME_DESIGN_AND_PRODUCTION.md) | AI 游戏开发 11 模块裁剪指南（核心循环、数值平衡、2D 美术/动画 FSM、手感、音频、PCG 与跑测） |
| [docs/ROADMAP.md](docs/ROADMAP.md) | M0–M5 渐进式可运行里程碑与验收标准 |
| [docs/AGENT_COLLABORATION.md](docs/AGENT_COLLABORATION.md) | 多人 × 三端 Agent（Claude Code / Antigravity / Codex）Harness、Hooks 与协同流程 |
| [openspec/config.yaml](openspec/config.yaml) | OpenSpec 规格驱动项目约束与产物规则 |
| [content-spec/README.md](content-spec/README.md) | **题库 / 学习资料 / 副本 / 视频微课标准总览**（AI 批量建库依据） |
| [content-spec/SHANGHAI_REFERENCE_SOURCES.md](content-spec/SHANGHAI_REFERENCE_SOURCES.md) | 上海小学知识图谱参考源（`cn-math-taxonomy` 沪教映射与游戏化转化规范） |
| [content/packs/sh-2026-g1s1-starter/](content/packs/sh-2026-g1s1-starter/) | 沪教版 2026 一年级上册黄金样例内容包 |

---

## 开发方式

本项目统一采用 **OpenSpec (`spec-driven`)** 开发方式：

1. 提出并评审变更：`openspec-propose`（在 `openspec/changes/<name>/` 生成 proposal / specs / design / tasks）
2. 按任务小步实施与测试：`openspec-apply-change`
3. 验收通过后归档合入主规格：`openspec-archive-change`
