# Study Buddy 内容库与题库标准（Content Spec v1.0）

本目录定义了 Study Buddy 的**跨平台、声明式内容生产标准**。无论由 **Codex**、**Antigravity** 还是人工编写学习资料、题库、副本、养成物品或微课视频分镜，均以本目录与 `schemas/*.schema.json` 为唯一权威契约。

---

## 1. 设计目标

1. **内容与引擎彻底解耦**：扩充 1–5 年级任意学科/单元/主题时，仅需新增内容包（Content Pack），无需修改 App 源码。
2. **面向 AI 流水线友好**：支持分阶段生产——先产出 100% 通过 Schema 校验的结构化 JSON（资料、试题、副本、视频分镜与配图/配音提示词），再由多媒体工具逐批补齐离线图片（WebP/SVG）、离线配音（MP3/Opus）与微课视频（MP4），期间应用可通过 TTS 与分镜幻灯片无缝降级运行。
3. **机器可验证**：每一类文件都有对应的 Draft 2020-12 JSON Schema 与跨文件引用/安全检查规则。

---

## 2. 内容包标准目录结构

所有内容包存放在 `content/packs/<pack_id>/`，打包分发格式为 `.sbp`（Study Buddy Pack，即标准 ZIP 归档）：

```text
content/packs/<pack_id>/
├── pack.manifest.json               # 清单：版本、沪教版2026教材版本声明、文件索引、儿童安全声明
├── curriculum.json                  # 课标树：Grade -> Semester -> Subject -> Unit -> KnowledgePoint
├── materials/                       # 学习资料：预习导学卡、知识精讲卡、绘本阅读、跟读、小实验
│   └── *.json
├── questions/                       # 结构化互动题库（11种玩法 + 3级提示梯 + 错因诊断）
│   └── *.json
├── dungeons/                        # 学科副本、Boss战、错题副本模板、综合素养主题副本
│   └── *.json
├── videos/                          # 微课视频脚本、分镜、互动暂停题与离线编码规格
│   └── *.json
├── gamification/                    # （可选）角色成长阶段、伙伴、装扮、技能、徽章、任务模板
│   └── *.json
└── assets/                          # 纯本地静态媒体资源（严禁外部 URL）
    ├── images/                      # .webp / .svg / .png
    ├── audio/                       # .mp3 / .opus / .ogg
    ├── video/                       # .mp4 (H.264 + AAC)
    └── subtitles/                   # .vtt
```

---

## 3. 全局命名规范（ID Conventions）

为保证跨内容包合并、多 Agent 并行生产与多年掌握度不冲突，所有 ID 必须严格遵守以下格式：

| 实体 | 格式规则 | 示例 |
|---|---|---|
| 内容包 `pack_id` | `sh-<edition>-<scope>`（小写字母+数字+短横线） | `sh-2026-g1s1-starter`, `sh-2026-g2s1-math` |
| 单元 `unit_id` | `sh54.g<1-5>.<s1\|s2\|all>.<subject>.u<01-99>` | `sh54.g1.s1.math.u01` |
| 知识点 `kp_id` | `<unit_id>.kp<01-99>` | `sh54.g1.s1.math.u01.kp01` |
| 学习资料 `material_id` | `mat.<grade_sem>.<subject>.<slug>` | `mat.g1s1.math.u01_add10_preview` |
| 试题 `question_id` | `q.<grade_sem>.<subject>.<slug>` | `q.g1s1.math.u01_kp01_001` |
| 副本 `dungeon_id` | `dng.<grade_sem>.<subject>.<slug>` | `dng.g1s1.math.u01_forest_bridge` |
| 微课视频 `video_id` | `vid.<grade_sem>.<subject>.<slug>` | `vid.g1s1.math.u01_add10_story` |
| 养成奖励 `reward_id` | `rew.<category>.<slug>` | `rew.outfit.star_hat`, `rew.badge.first_clear` |
| 伙伴 `companion_id` | `cmp.<slug>` | `cmp.mili_fox` |
| 任务模板 `template_id` | `qt.<cadence>.<slug>` | `qt.daily.preview_one_unit` |

> **关键不变量**：孩子对知识点的掌握度与错题本永久锚定在 `kp_id` 上。同一内容包升级版本号时，**禁止复用已有 `kp_id` 去指代完全不同的知识点**。

---

## 4. Schema 与子规范索引

| 子规范文档 | 对应 JSON Schema | 用途 |
|---|---|---|
| [SHANGHAI_REFERENCE_SOURCES.md](SHANGHAI_REFERENCE_SOURCES.md) | `schemas/curriculum-tree.schema.json`（`external_refs`） | 上海小学权威知识图谱参考源（`cn-math-taxonomy` 沪教映射、CC BY-NC 4.0 合规与游戏化转化流程） |
| [PEDAGOGY_AND_CURRICULUM.md](PEDAGOGY_AND_CURRICULUM.md) | `schemas/pack-manifest.schema.json`<br>`schemas/curriculum-tree.schema.json`<br>`schemas/learning-material.schema.json` | 沪教版 2026 五四制课标映射、六大场景、导学资料与 SRS 原则 |
| [QUESTION_AND_GAMEPLAY_SPEC.md](QUESTION_AND_GAMEPLAY_SPEC.md) | `schemas/question-item.schema.json`<br>`schemas/dungeon.schema.json` | 11 种互动题型契约、难度分级、3 级提示梯、错因标签与副本规则 |
| [VIDEO_AND_AUDIO_SPEC.md](VIDEO_AND_AUDIO_SPEC.md) | `schemas/video-lesson.schema.json` | 微课视频分镜脚本、TTS 语音、字幕、互动暂停题与离线编码标准 |
| 通用定义与养成目录 | `schemas/common.schema.json`<br>`schemas/gamification-catalog.schema.json` | 共享枚举、安全文本规则、本地资源路径规则与养成/任务模板 |

---

## 5. 内容包准入门禁（6 项必检）

在合并任何新内容包前，必须全部通过：
1. **Schema 校验**：`pack.manifest.json` 及清单引用的所有 JSON 文件 100% 通过对应 Draft 2020-12 Schema。
2. **清单文件存在性**：`files` 中列出的每个相对 JSON 路径均存在于包内。
3. **跨文件引用闭环**：所有 `kp_id`、`material_id`、`question_id`、`video_id`、`reward_id`、`companion_id`、`required_dungeon_ids`、`pause_question_id` 均能解析到真实实体（跨包依赖需在 `dependencies` 中声明）。
4. **安全红线扫描**：包内任意文本字段不含 `http://`、`https://`、`www.`，无广告/诱导付费/负面羞辱措辞；所有媒体路径均为 `assets/...` 且无 `..`。
5. **教学防剧透检查**：每道题 `hint_ladder` 中 `level 1`、`level 2` 的 `reveals_final_answer` 必须为 `false`，且正文不直接暴露最终正确选项或得数。
6. **学科事实抽检**：数学答案经独立算式验算，语文拼音与汉字准确，英语拼写语法自然地道，难度与年级匹配不超纲。

### 官方机器校验与打包命令（`tools/content-kit`）

```bash
# 全量校验内容包（支持 --json 输出机器可读报告）
node tools/content-kit/bin/content-kit.mjs validate content/packs/<pack_id>

# 打包为带 SHA-256 清单的确定性离线 .sbp 归档
node tools/content-kit/bin/content-kit.mjs package content/packs/<pack_id> --out /tmp/<pack_id>.sbp

# 离线验真 .sbp 归档（防 Zip-Slip + SHA-256 核验 + 全量内容校验）
node tools/content-kit/bin/content-kit.mjs verify-sbp /tmp/<pack_id>.sbp
```
