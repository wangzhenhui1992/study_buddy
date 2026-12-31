# Study Buddy（学伴冒险）

面向**上海五四学制小学一至五年级**的离线学习游戏。按年级和学期组织课程，注明教材参考范围和原创拓展主题。
用 **「角色养成 + 日常任务 + 副本挑战」** 承载预习、课后巩固、作业辅导、错题复习、习惯养成与综合素养六大场景，让孩子独立打开、愿意每天坚持，同时坚持 **零账号、零社交、零广告、零内购、零外链、100% 本地离线可备份**。

---

## 下载 Android 家庭验收版

支持 Android 7.0 及以上平板。两个版本选一个即可，下载 APK 后直接安装。浏览器拦截 APK 时可改下 ZIP，先解压再点 APK。

| 设备 | 直接安装 | 备用下载 | 核对文件 |
| --- | --- | --- | --- |
| 小米 Pad 等 64 位 ARM 平板 | [APK · 35.7 MiB](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/e733017841861679c058a594acca16716f76184a/StudyBuddy-1.3.0-arm64.apk) | [ZIP](https://github.com/wangzhenhui1992/study_buddy/archive/refs/tags/android-1.3.0-arm64.zip) | [SHA-256](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/e733017841861679c058a594acca16716f76184a/SHA256SUMS.txt) |
| 通用版，支持 ARM64、32 位 ARM 和 x86_64 | [APK · 79.7 MiB](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/a8ddd148cd31561ee47ab55d7a60331ed3cbdee2/StudyBuddy-1.3.0-internal-release.apk) | [ZIP](https://github.com/wangzhenhui1992/study_buddy/archive/refs/tags/android-1.3.0-universal.zip) | [SHA-256](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/a8ddd148cd31561ee47ab55d7a60331ed3cbdee2/SHA256SUMS.txt) |

[查看 v1.3.0 预发布说明](https://github.com/wangzhenhui1992/study_buddy/releases/tag/v1.3.0) · [安装与备份指南](docs/RELEASE.md) · [三年级选课图解](docs/GRADE_3.md) · [旧版 1.2.1](https://github.com/wangzhenhui1992/study_buddy/releases/tag/v1.2.1)

## 升级到 1.3.0

**应用 1.3.0（构建号 5）与课程 1.2.0**。两个安装包均为 Release 构建，沿用 1.2.1 的内部调试签名，仅供家庭非商业验收。请私下保存未加密的学习备份。

1. 在旧版长按「家长」2 秒，通过验证后到「离线备份 → 另存到设备」，把档案保存在应用外。
2. 直接覆盖安装，保留原应用和学习数据。若系统提示签名冲突，请保留原应用，勿卸载。
3. **更新年级课程**。在「家长 → 内容包管理」选孩子的年级，点「更新课程 → 确认更新」。第一次用该年级点「安装课程」。新版分册已随应用提供，无需另下资料包。
4. 确认所选年级的按钮变为「已安装」，并在下方列表核对 **v1.2.0**。课数和题数在更新前就会显示。
5. 以三年级为例，返回「珊瑚灯塔岛」，在「按单元找课」选数学。上册搜「折返照相点」，下册搜「展柜里的几分之一」。

## 本版课程

本版新增 240 课、1,200 道原创互动题，共 732 课、3,349 题。包含数学纠错、古诗阅读、英语短读、科学观察及上海生活实践。三年级新增 70 课、350 题，其中下册数学从 5 课增至 25 课。原启航包独立保留。

地图上的「下一站」推荐新关卡。「接着学」可以继续预习过或看过微课、还没通关的课程。「按单元找课」可以搜课名、单元、知识点，也能按「课本参考」和「课外探索」筛选。长题会提示「往下看」。本版还修复了保存失败后重试可能重复结算、跨周任务记错、过期家长操作及损坏分册误替换等问题。

![三年级上册的下一站和学科筛选](docs/images/v1.3.0/install-map.png)

课程以原创练习为主，487 个目录编号可追溯。沪教数学 195 个知识点含 24 个旧版过渡条目。三至五年级下册数学沿用过渡目录，沪教英语主题对照限三上、四上。请结合学校版本和进度选用。 [教材对照](docs/TEXTBOOK_ALIGNMENT.md)和[上海用书核对记录](docs/SHANGHAI_SCHOOL_BOOKS.md)说明各册依据与局限。

## 练习册和离线资料

[十册家庭共学选课单](docs/FAMILY_PRACTICE.md)从本次新增课程中挑出 44 课，附三年级的滨江散步与自然展柜活动。

每本含四科。点封面选学科，点目录跳到单课。每课一页，含学习卡和练习。三年级上册第 36 页用折返路线学路程，下册第 23 页边折纸边学分数。目录资料包中的 `Courses.html` 可离线筛选新增课、预览和打印单课。

| 年级 | 上册练习册 | 下册练习册 | 共计 |
| --- | --- | --- | --- |
| 一年级 | [上册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g1s1.pdf) | [下册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g1s2.pdf) | 131 课 · 580 题 |
| 二年级 | [上册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g2s1.pdf) | [下册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g2s2.pdf) | 130 课 · 576 题 |
| 三年级 | [上册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g3s1.pdf) | [下册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g3s2.pdf) | 170 课 · 792 题 |
| 四年级 | [上册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g4s1.pdf) | [下册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g4s2.pdf) | 161 课 · 742 题 |
| 五年级 | [上册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g5s1.pdf) | [下册 PDF](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/StudyBuddy-1.3.0-g5s2.pdf) | 140 课 · 659 题 |

[十本练习册 ZIP](https://github.com/wangzhenhui1992/study_buddy/archive/refs/tags/workbooks-1.3.0.zip) · [离线选课目录、分册和样课 ZIP](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/2478f35f7689c736bb853e2cd4b6310517acc437/StudyBuddy-1.3.0-courses.zip) · [电脑 Web 版 ZIP](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/2478f35f7689c736bb853e2cd4b6310517acc437/StudyBuddy-1.3.0-web.zip) · [练习册校验值](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/daa2dc84332eb7802ef66bd62780618e7eae3193/SHA256SUMS.txt) · [课程与 Web 校验值](https://raw.githubusercontent.com/wangzhenhui1992/study_buddy/2478f35f7689c736bb853e2cd4b6310517acc437/SHA256SUMS.txt)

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
