# 学伴原创拓展教案

五份远航课共 154 课、720 题、50 组剧情。每课含一组四页导学、一个互动分镜和一场副本。每学期含四科开场和一段守护者分支。启航包保留原样。[米粒的星灯桥](cinema/README.md) 独立提供第 155 个拓展活动及 6 题。应用内的公共音效和地图音乐另见 [音频说明](SOUND.md)。

| 年级 | 岛屿 | 课 | 题 |
| --- | --- | ---: | ---: |
| 一 | 橡果森林岛（与启航包共用） | 31 | 136 |
| 二 | 风车谷岛 | 30 | 132 |
| 三 | 珊瑚灯塔岛 | 31 | 142 |
| 四 | 云帆学院岛 | 30 | 150 |
| 五 | 银河天文台岛 | 32 | 160 |

## 来源与适用范围

题目、解析、导学与故事为原创。教研目录片段摘选、合并自 [xiaoyang111222 / cn-math-taxonomy](https://github.com/xiaoyang111222/cn-math-taxonomy)，适用 [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/)。供家庭与非商业教学内部使用。再分发请保留署名、许可和改编说明。上游资料未对本应用或课程作背书。

`references.json` 仅保留本批使用的 70 项主题、年级、册次、单元及先修编号。下表记录核对时的 Git 文件对象 ID。编译器按学科和册次检查来源，课程仅引用同一分册包中已出现的先修课，不携带网页地址、原始题库或整套图谱。

| 上游文件 | Git blob |
| --- | --- |
| `data/mappings/hujiao-math.json` | `a469938a5c4b7b35b667312c9b8e4a03c0217ab5` |
| `data/mappings/hujiao-english.json` | `7cd799d27c949d7e6b507087f7af2c22c50834c1` |
| `data/topics.json` | `4edfb2db34246f6c1691a09a6414be5aed1756a9` |
| `data/dependencies.json` | `3310d643ab4aaad73c72d9f3a8dea1eb9b41b907` |

所有课程与学校在用纸本的对应关系仍待复核。数学一、二年级上下册与三至五年级上册参考新版目录。三至五年级下册 16 课暂按过渡目录定位，标记为 `hujiao_legacy`。英语仅三、四年级上册共 6 课挂接参考条目。其余英语、语文和综合素养均以原创分级主题组织。复核时逐课记录学校、年级、分册、版次、目录单元和调整意见，避免记录儿童姓名或学号。

## 复现与验真

在仓库根目录用 Node.js 24.22.3 执行。首次配置用 `npm ci --prefix tools/content-kit` 安装锁定的依赖。常规构建只需本机文件。

~~~sh
node scripts/build-grade-packs.mjs --check
node scripts/curriculum/lessons.test.mjs
node scripts/sync-starter-pack.mjs --check
~~~

`--check` 在 `app/build/grade-packs/` 的独立目录编译每个年级，逐一执行 content-kit 的 validate、package、verify-sbp，逐字节比对 `app/assets/grade_library/` 中的五个包与目录。测试覆盖损坏的归档、泄题提示、引用错册、重号、分支和多音字。命令末尾打印本次可审阅的 JSON 路径。

修改教案后，先复核内容与低年级注音。需要更新注音时，在安装了 `pypinyin==0.55.0` 的 Python 环境执行 `node scripts/build-grade-packs.mjs --refresh-pinyin`，人工抽查 `pinyin.json` 的改动。再用 `node scripts/build-grade-packs.mjs` 写入选装包与目录，重跑上述三项检查，并执行 `cd app && flutter test --no-pub test/data/grade_library_end_to_end_test.dart`。

包名为 `sh-2026-gN-voyage`，依赖应用自带的启航包。年级、学期、学科、课序号共同决定知识点、导学、影片和关卡 ID，题号还包含原课内序号。已分发的 ID 要留给原内容，以免复装后错题和进度发生错配。发布修订时同步更新内容版本和生成日期，保留旧课的编号。

## 教案格式

每科一份课程模块 `content/extensions/courses/{chinese,english,math,literacy}.mjs`，默认导出教案对象数组。各教案对应一个知识点，均为静态内容。每行自足，问题不能假设孩子正在看某张卡片。使用数字 grade 1–5、term 1 或 2、number 10–79，同一学科同一学期内的序号唯一且冻结。每科每学期两个及以上主题，结合行程/小伙伴或上海生活，每课至少四题、三种交互。书写自己的故事和例句，语言友好、无外链、无个人信息。系列名称、角色、课程均来自本项目。年级包是原创分级拓展，教材目录与纸本仍需核对。

~~~js
export default [{
  grade: 1, term: 1, number: 10, title: '雨后的小路', topic: '按事情先后说话',
  mode: 'bridge_builder',
  cards: [
    ['小鞋印', '早上，小狐狸米粒穿好雨鞋。'],
    ['先做什么', '米粒先推开门，再走下台阶。'],
    ['最后呢', '最后，他沿着小路走到树屋。'],
    ['说一说', '试着用先、再、最后，说说自己出门的三件事。']
  ],
  questions: [
    ['single', '先戴帽，再出门。先做什么？', ['戴帽','出门','关灯'],
     '找表示顺序的小字。', '看看哪个动作挨着“先”。', '从句子的开头慢慢读，读到“再”前停下。',
     '“先”后面是戴帽，这件事排在出门前。', '把先后的动作说反了。'],
    // 后续题目
  ]
}];
~~~

- title 为孩子看到的活动名（建议 ≤9 个汉字），topic 为具体教学目标（建议 ≤14 个字），可选 `ref` 为已核对的沪教图谱键，素养课另给 `domain` 枚举。每课四页 cards，每页 [小标题, 正文]，正文兼作微课分镜讲述，依次为生活钩子、方法、演示、小结迁移。小标题不超过 10 字，一二年级正文建议 ≤35 字，三至五年级建议 ≤55 字。避免讲解直接给出练习题的答案。
- 每题为八元组 [kind, 题干, payload, 方向提示, 方法提示, 示范提示, 答后解析, 常见错因]，可选第九项为显式拼音拼读覆盖。前两级提示不直接给结果，示范保留最后一步。三条提示逐步具体，错因点出误区，勿给儿童贴标签。首题是暂停题，选 single、tf、fill、listen 中的一种。前两题用于预习，后续题目有变式且适合巩固与辅导。1–2 年级题干尽量 ≤25 字，高年级 ≤60 字。编译阶段会打散选项与排序、保留逐题正确关联。

| kind | payload 规则 |
| --- | --- |
| single | [正确项, 干扰项, 干扰项]，所有选项均为字符串 |
| tf | 布尔值 true/false，对一条清楚完整的陈述作判断 |
| fill | [含一个 ___ 的短句或算式, 正确词块, 干扰项, 干扰项] |
| multi | [[正确项1, 正确项2], [干扰项1, 干扰项2]]，3–5 年级 |
| match | [[左1, 右1], [左2, 右2], [左3, 右3]]，左右各不重复 |
| order | [第一, 第二, 第三]，给出正确顺序，每项文字唯一 |
| sort | [[类名1, [成员1, 成员2]], [类名2, [成员3, 成员4]]] |
| listen | [要听的英文或中文短句, 正确项, 干扰项, 干扰项]，题干中另给无声可用的书面线索 |
| repeat | 一句供跟读的英文字符串，题干用中文解释要求 |
| steps | [[小问题, [正确项, 干扰项, 干扰项], 这一步的提示], …]，2–4 步 |
| spot | [[应点标签1, 应点标签2], [其他标签1, 其他标签2]]，图文指认，标签不重复 |

mode 必须兼容本课所有题型，bridge_builder 用 single tf fill match order，magic_kitchen 用 single multi tf fill sort steps，bubble_sorting 用 sort match listen repeat tf，treasure_hunt 用 spot single tf match listen，boss_beam_battle 可用全部题型。每学期不同科目和教案尽量多样，Boss 每个年级至少一个。仅在讲解全部知识点时才考虑配套原版教材，不把未验证的映射写成事实。
