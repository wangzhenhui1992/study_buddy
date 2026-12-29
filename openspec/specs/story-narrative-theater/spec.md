# story-narrative-theater Specification

## Purpose

为 Study Buddy 定义《星光群岛冒险记》的声明式世界观、1–5 年级主题岛屿地图、离线绘本式分支对话剧场与冒险故事书页收集标准（`content-spec/schemas/story-chapter.schema.json`），让孩子在温暖有陪伴感的剧情推进中自然进入学习关卡，避免枯燥题库套皮与联网自由聊天幻觉风险。

## Requirements

### Requirement: 1–5 年级《星光群岛》主题岛屿与剧情章节契约
`content-spec/schemas/story-chapter.schema.json` SHALL 声明岛屿世界观元数据（`island_id`、对应 `grade` 1–5、岛屿主题背景与 4 大聚落分区）及剧情章节实体（`story_id`、`trigger_type`：`onboarding_intro` | `unit_intro` | `dungeon_pre` | `dungeon_victory` | `boss_victory` | `companion_bond` | `mistake_cleared`、`entry_node_id`、`nodes[]` 与可选 `storybook_page`），并要求全部台词与选项文本遵守 `common.schema.json#/$defs/SafeText` 零外链约束且配齐 `voice_script`。

#### Scenario: 声明式定义一年级橡果森林岛开场 60 秒教学剧情
- **GIVEN** 创作者在 `content/packs/sh-2026-g1s1-starter/stories/g1s1-starter-stories.json` 编写开场剧情 `sty.g1s1.acorn_opening`
- **WHEN** 该章节声明 `trigger_type: "onboarding_intro"`、伙伴表情状态、慢速语音剧本与关联首个教学关卡 `dng.g1s1.math.u01_forest_bridge`
- **THEN** 该 JSON 100% 通过 `story-chapter.schema.json` 校验
- **AND** 低龄儿童可在无大段文字说明书的情况下，通过语音与大按钮分支选项完成开场互动引导

#### Scenario: 剧情章节节点提供安全可控的 2 选 1 性格分支对话
- **GIVEN** 某对话节点声明 `choices` 数组（1–3 个面向儿童的短句大按钮回复，每项含 `choice_id`、`label`、`next_node_id` 与可选 `bond_delta`）
- **WHEN** 所有分支最终收敛到声明 `is_ending: true` 的安全终态节点并可附带故事书页解锁（`storybook_page`）
- **THEN** 引擎可完全离线按声明式对话树播放分支剧情与伙伴差异化回应，绝不调用联网 LLM

### Requirement: 可收集冒险故事书页（Storybook Collection）
剧情章节完成后 SHALL 支持声明可收藏的 `storybook_page`（含 `page_id`、绘本插画 `visual`、温暖短句 `summary_text` 与重听朗读 `voice_script`），供孩子在树屋的「冒险故事绘本」中离线回看与重听，形成非功利性的长期收集与陪伴记忆。

#### Scenario: 击败单元 Boss 后解锁专属故事绘本页
- **GIVEN** Boss 胜利剧情 `sty.g1s1.pinecone_boss_victory` 声明 `trigger_type: "boss_victory"` 与 `storybook_page`
- **WHEN** 校验该剧情文件
- **THEN** `storybook_page` 的本地插画路径与 `voice_script` 通过 Schema 校验且零外部 URL
