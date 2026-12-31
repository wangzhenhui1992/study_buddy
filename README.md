# Study Buddy（学伴冒险）

面向**上海小学 1–5 年级（五·四学制，沪教版 2026 体系）**的本地离线游戏化学习 APP。
用 **「角色养成 + 日常任务 + 副本挑战」** 承载预习、课后巩固、作业辅导、错题复习、习惯养成与综合素养六大场景，让孩子独立打开、愿意每天坚持，同时坚持 **零账号、零社交、零广告、零内购、零外链、100% 本地离线可备份**。

---

## 当前状态

- **已完成**：总体框架与技术选型基线、三端统一 Harness、**M0 `tools/content-kit`**、**M0.5 `story-and-game-spec`**、**M1 `m1-app-core-rpg-mvp`**、**M2 `m2-gameplay-scenarios-mistakes`**、**M3 `m3-rpg-camp-forge-shop-parent`（互动树屋宠物 3 阶段进化与 5 槽位装备、叮当熊 100% 成功铁匠铺、松鼠阿栗纯星尘星光商城、日/周任务与 20 分钟护眼、家长门禁/学情报告/`.sbk` 原子备份与 30 天 3 画像跑测机器人，213 项全绿测试与 APK/Web 双端构建）**（均已合入 `openspec/specs/` 并归档）。
- **当前推进**：进入 **M4 `m4-video-and-sbp-import`**（离线 MP4 微课视频播放器 + 分镜图文语音降级播放 + 中段暂停互动小问、家长端离线 `.sbp` 内容包校验/安装/升级/卸载与多包合并索引）。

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
