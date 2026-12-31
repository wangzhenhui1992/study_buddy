# Textbook Alignment

## Purpose

用固定版本的教研资料为上海小学家庭建立可追溯的单元和知识点索引。明确展示可学习内容、映射证据及缺口，保证无网时仍可查阅并进入原创活动。

## Requirements

### Requirement: 按真实来源区分教材单元与主题

系统 SHALL 固定来源版本和文件摘要，按知识点记录学科、册次、单元、证据类别及先修关系，编译时校验实际课目与引用，保留署名、许可和改编说明。

#### Scenario: 核对沪教数学与英语映射

- **GIVEN** 用户指定图谱在提交 `64a1614` 的两张沪教小学映射表
- **WHEN** 对照已打包课程、知识点和家长目录
- **THEN** 表中 195 条数学和 46 条英语引用均能定位到同册可学活动，按不同编号去重统计
- **AND** 新版数学目录中的 171 个关联、过渡数学 24 个关联与英语的主题关联分开说明，标明映射为草案
- **AND** 无条目的单元、五年级英语和其他缺少沪教映射的册次不虚构沪教单元，不把编号覆盖率当成整册教材覆盖率

#### Scenario: 通用知识目录和原创主题

- **GIVEN** 统编语文、科学、道德与法治等主题只有通用图谱
- **WHEN** 家长筛选分册查看对应关系
- **THEN** 逐册区分同册通用目录与原创活动，注明参考学科，语文 80 个单元均有对应练习，综合素养保留七类主题
- **AND** 无依据的活动没有虚构的知识点引用、沪教章名、页码或认证说明

#### Scenario: 来源或落点失效

- **GIVEN** 输入来源摘要不符、编号被移除、学科不符、册次不符或旧版被误标为新版
- **WHEN** 执行来源核验或离线编译
- **THEN** 操作失败并指出冲突项，原始课程不被替换，常规构建无需网络

### Requirement: 可实学的知识点与离线对照

分册 SHALL 按照 `content-spec/schemas/` 下的 `curriculum-tree.schema.json`、`pack-manifest.schema.json`、`learning-material.schema.json`、`video-lesson.schema.json`、`question-item.schema.json`、`story-chapter.schema.json` 与 `dungeon.schema.json` 组织课程、出处和可玩内容。

#### Scenario: 可追踪且有练习的课

- **GIVEN** 一个通过验证的参考编号
- **WHEN** 在离线家长目录中按编号或单元查询
- **THEN** 能定位学科、分册、活动名和来源状态，解包后该活动有同一知识点的导学、分镜、暂停题、至少四题三种互动与可结算的副本
- **AND** 先修和建议复习关系只引用可解析的本地知识点，不把别册缺失的先修设为强制门槛

#### Scenario: 低年级独立使用

- **GIVEN** 没有外部网络和语音服务的低年级设备
- **WHEN** 打开新增练习
- **THEN** 可以使用拼音、文字提示和儿童触控操作完成学习，含三级提示与错因讲解，不包含上游题库原文、可点击外链或个人信息收集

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
