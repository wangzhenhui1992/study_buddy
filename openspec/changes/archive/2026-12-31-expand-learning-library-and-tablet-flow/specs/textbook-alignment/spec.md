# Spec Delta

## ADDED Requirements

### Requirement: 分册增补与课外实践来源可查

十册离线课程 SHALL 在 1.1.0 基线上增加至少 220 课和 1,100 道原创互动题，保留旧课题标识、题干及答案，并继续遵守 `content-spec/schemas/` 的 `pack-manifest.schema.json`、`curriculum-tree.schema.json`、`learning-material.schema.json`、`question-item.schema.json`、`dungeon.schema.json`、`story-chapter.schema.json` 和 `video-lesson.schema.json`。

#### Scenario: 各册都能学新内容

- **GIVEN** 一至五年级上下学期共十册已离线安装
- **WHEN** 按年级和学科对照旧版
- **THEN** 每册的数学、语文、英语、素养均有新增课程，三下数学新增至少二十课，各册有贴近生活的课外实践、数学错因辨析和分级阅读
- **AND** 每节新增课含四屏导学、暂停题、可玩副本、至少五题三种互动和逐级提示，低年级保留注音，更新前的记录重启后可读

#### Scenario: 查证出处与适用范围

- **GIVEN** 固定版本知识点索引、公开用书资料和自编情境
- **WHEN** 家长对照分册目录和来源说明
- **THEN** 能区分教材单元、主题参考、旧版过渡与原创实践，新增至少四十个有依据的知识点引用
- **AND** 用书目录本身不作题目或章节出处，未核实项目不伪造教材映射，应用内无外链
