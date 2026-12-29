# 剧情剧场、星光群岛世界观与 5 大轻游戏玩法外壳标准（Story & Game Mode Spec v1.0）

本规范与 `schemas/story-chapter.schema.json`、`schemas/dungeon.schema.json`（`game_mode` / `map_node` / `story_triggers` 扩展）及 `schemas/gamification-catalog.schema.json`（树屋摆件与伙伴互动扩展）一一对应。

核心目标：**让 Study Buddy 成为孩子每天想打开探索的温暖冒险世界——以《星光群岛冒险记》的绘本式分支剧情与 5 种轻游戏玩法外壳包裹真实课标学习，100% 离线声明式驱动，绝不使用联网自由聊天 LLM。**

---

## 1. 《星光群岛冒险记》1–5 年级五岛世界观地图

整个上海小学五·四学制（1–5 年级）构成一片温柔治愈的《星光群岛》（Starlight Archipelago），每个年级对应一座主题岛屿，岛上按学科与素养分为 4 个绘本聚落（`districts[]`）：

| 年级 | 岛屿 ID（`IslandId`） | 主题岛名 | 核心氛围与主题色 | 对应 4 大聚落分区 |
|---|---|---|---|---|
| **1 年级** | `isl.g1.acorn_forest` | **橡果森林岛** | 暖森林绿 `#7BB661`，松果灯笼与阳光树屋 | 数学数字桥 / 语文象形树屋 / 英语阳光坡 / 绿色探索角 |
| **2 年级** | `isl.g2.windmill_valley` | **风车谷岛** | 麦田暖黄 `#E8B84B`，旋转口诀风车与童话谷仓 | 口诀风车坊 / 童话绘本屋 / 拼读草地站 / 生活小工坊 |
| **3 年级** | `isl.g3.coral_lighthouse` | **珊瑚灯塔岛** | 柔海蔚蓝 `#4FA3C7`，彩贝灯塔与潮汐码头 | 算理潮汐港 / 阅览海螺塔 / 对话灯塔台 / 科学海湾角 |
| **4 年级** | `isl.g4.cloud_academy` | **云帆学院岛** | 云端淡紫 `#8E7CC3`，热气球课堂与几何画廊 | 几何云梯阁 / 篇章飞艇馆 / 短文风筝台 / 探索云梦园 |
| **5 年级** | `isl.g5.star_observatory` | **银河天文台岛** | 星空暖靛 `#5B6EA6`，星象仪穹顶与毕业成长廊 | 方程星象厅 / 思辨图书穹 / 表达天文台 / 综合素养港 |

### 1.1 命名规范（对齐 `content-spec/README.md`）

| 实体 | 格式正则（`common.schema.json`） | 示例 |
|---|---|---|
| 岛屿 `island_id` | `^isl\.[a-z0-9_.-]+$` | `isl.g1.acorn_forest` |
| 剧情章节 `story_id` | `^sty\.[a-z0-9]+(\.[a-z0-9_-]+){1,5}$` | `sty.g1s1.acorn_opening`, `sty.g1s1.pinecone_boss_victory` |
| 故事绘本页 `page_id` | `^pg\.[a-z0-9_.-]+$` | `pg.g1s1.acorn_arrival` |

---

## 2. 绘本式分支对话剧场标准（`story-chapter.schema.json`）

### 2.1 7 种剧情触发时机（`trigger_type`）

| `trigger_type` | 触发场景 | `trigger_target_id` 指向 |
|---|---|---|
| `onboarding_intro` | 首次进入内容包的 **60 秒无痛开场教学剧场**（替代文字说明书） | 推荐首个教学副本 `dungeon_id` |
| `unit_intro` | 首次解锁/进入某个新学习单元 | 对应 `unit_id` |
| `dungeon_pre` | 进入副本开战前的简短热身过场（3–5 句） | 对应 `dungeon_id` |
| `dungeon_victory` | 普通副本首次通关后的庆祝对话 | 对应 `dungeon_id` |
| `boss_victory` | 击败单元搞笑 Boss 后的欢庆与宝箱开启过场 | 对应 `dungeon_id` |
| `companion_bond` | 宠物伙伴亲密度达到里程碑时触发的专属树屋小剧场 | 对应 `companion_id` |
| `mistake_cleared` | 清空错题迷雾副本后的彩虹鼓励小剧场 | 对应 `dungeon_id` 或 `unit_id` |

### 2.2 对话节点与情绪状态契约

每条对话节点（`nodes[]`）必须声明：
- `speaker_type`：`companion`（宠物伙伴，须通过 `speaker_id` 关联已定义 `CompanionId`）| `npc`（岛上角色，如松果大王、叮当熊、松鼠阿栗）| `narrator`（温暖旁白）| `hero`（小冒险家本人）。
- `expression`：复用 7 种标准儿童绘本表情（`CompanionExpression`）：`idle`、`curious`、`happy`、`thinking`、`celebrate`、`encourage`、`rest_stretch`。
- `text`（遵守 `SafeText` 零外链约束）与必填的 `voice_script`（1–2 年级建议 `speed: "slow"` 并补充 `pinyin_text`），确保不识字或识字少的一年级儿童纯靠听觉与大按钮也能畅玩。
- **低文字预算**：1–2 年级单节点对话尽量 `<= 32` 个汉字；3–5 年级 `<= 55` 个汉字。

### 2.3 安全可控的性格分支对话与 DAG 图门禁

- 节点可通过 `choices[]` 提供 **1–3 个面向儿童的短句大按钮选项**（含 `choice_id`、`label`、`next_node_id` 与可选正向亲密度加成 `bond_delta: 0..20`）。
- 选项设计原则：**永远无“选错扣分”的惩罚选项**，仅体现孩子的表达偏好（如热情打招呼 vs 害羞摸耳朵），让伙伴给出温暖的差异化回应后自然收敛到主线终态。
- **机器图论硬约束（由 `tools/content-kit/src/story-checker.mjs` 强制检验）**：
  1. `entry_node_id` 必须存在于 `nodes[]` 且全章 `node_id` 唯一；
  2. 所有 `next_node_id` 与 `choices[].next_node_id` 必须指向真实存在的节点；
  3. 从 `entry_node_id` 出发必须构成 **有向无环图（DAG，零死循环）**；
  4. 每个可达的非终态节点都必须至少有一条路径通向声明了 `is_ending: true` 的安全终态节点；
  5. 存在从入口不可达的孤立节点时触发 `UNREACHABLE_STORY_NODE` 告警，提醒清理废稿。

### 2.4 可收集冒险故事书页（`storybook_page`）

剧情章节可声明 `storybook_page`（含 `page_id`、`title`、`summary_text`、`voice_script`、`visual`），完成后自动收入树屋的「冒险故事绘本」，供孩子离线翻看插画与重听配音，形成纯粹、温暖的成长记忆收集。

---

## 3. 5 大轻游戏玩法外壳与题型兼容矩阵（`dungeon.schema.json#game_mode`）

为了让“同一套高质量课标题库”呈现为多姿多彩的小游戏，副本可通过可选字段 `game_mode`（`kind`、`arena_theme`、可选 `visual_prop`）声明玩法外壳；旧版 v1.0 未填写 `game_mode` 的副本 100% 向后兼容，引擎自动回退到标准闯关舞台。

### 3.1 权威兼容矩阵（静态校验源：`tools/content-kit/src/game-mode-compat.mjs`）

| `game_mode.kind` | 中文轻游戏外壳 | 核心游戏视觉与反馈 | 兼容的 `gameplay_type` 列表 |
|---|---|---|---|
| `bridge_builder` | **魔法修桥** | 每答对 1 题铺设一块发光彩虹木板并点亮桥灯，全对后伙伴欢呼过桥 | `single_choice_visual`, `true_false_visual`, `fill_blank_tiles`, `matching_pairs`, `ordering_sequence` |
| `magic_kitchen` | **魔法厨房** | 答对挑选正确食材投入魔法锅，熬出香气四溢的伙伴点心或驱雾果酱 | `fill_blank_tiles`, `single_choice_visual`, `multi_choice_visual`, `true_false_visual`, `sorting_buckets`, `step_by_step_guided` |
| `bubble_sorting` | **泡泡/传送带分拣** | 泡泡随微风漂浮，点破泡泡或拖入分类篮完成垃圾分类、拼音听辨与跟读 | `sorting_buckets`, `matching_pairs`, `audio_listen_pick`, `speak_repeat`, `true_false_visual` |
| `boss_beam_battle` | **回合制搞笑 Boss 战** | 每答对 1 题蓄力发射彩虹星光射线敲裂搞笑 Boss 护盾，答错消耗 1 格容错盾并弹提示再试 | **全部 11 种题型**（推荐并优先用于 `boss_challenge`） |
| `treasure_hunt` | **星空寻宝** | 在绘本大场景中寻找线索热点、解开宝箱谜题，点亮星图收获宝藏 | `spot_and_tap`, `single_choice_visual`, `true_false_visual`, `matching_pairs`, `audio_listen_pick` |

> **防呆门禁**：`content-kit validate` 会自动检查声明了 `game_mode` 的固定题库副本中每一道 `challenge_source.question_ids` 是否落在对应兼容集合内，不兼容即报 `GAME_MODE_INCOMPATIBLE_QUESTION` 阻断。

---

## 4. 岛屿迷雾地图节点与剧情触发绑定

副本可在 `dungeon.schema.json` 中声明两个可选对象，直接驱动 2D 绘本大地图与过场衔接：

1. **`map_node`**：
   - `island_id`：必须闭环指向某份 `stories/*.json` 中已定义的 `IslandId`；
   - `x_pct` / `y_pct`（`0–100`）：副本节点在 16:9 / 16:10 横屏岛屿底图上的百分比坐标；
   - `fog_radius_pct`（`5–40`）：未通关前覆盖在节点周围的柔雾半径，通关后播放散雾动画；
   - `icon`（`MediaRef`）：本地节点插画图标；
   - `connected_dungeon_ids`（可选 `DungeonId[]`）：在地图上绘制虚线路径指向后续关卡。
2. **`story_triggers`**：
   - `before_story_id`（可选 `StoryId`）：进入该副本前播放的战前小剧场；
   - `victory_story_id`（可选 `StoryId`）：首次通关该副本后播放的胜利过场剧情。

---

## 5. 可互动秘密树屋规范（Secret Treehouse）

孩子在每次学习结束后的温暖基地是「秘密树屋」，由 `gamification-catalog.schema.json` 声明式配置：

1. **4 大树屋摆件槽位（`rewards[].treehouse_slot`）**：
   - `wall_lantern`（墙面灯笼，如森林星光灯笼）
   - `desk_prop`（书桌摆件，如橡果星图小地球仪）
   - `window_view`（窗外风景，如彩虹森林窗景）
   - `floor_rug`（树屋地毯，如暖暖苔藓编织地毯）
2. **伙伴即时有声互动（`companions[].pet_interactions`）**：
   - `pet_tap`（轻点摸头互动的语音与反应）
   - `feed_snack`（喂食最爱零食时的语音与反应）
   - `equip_gear`（为伙伴戴上专属 `pet_gear` 装备时的开心台词）
   - 所有互动台词均采用 `VoiceScript`（零外链、推荐低年级 `slow` 语速），点击即得正向陪伴反馈。

---

## 6. 关联文档

- 目录结构、ID 总表与 CLI 校验命令：[README.md](README.md)
- 宠物进化、装备槽位、铁匠铺与星光商城标准：[RPG_PETS_FORGE_SHOP_SPEC.md](RPG_PETS_FORGE_SHOP_SPEC.md)
- 11 种互动题型与 3 级不剧透提示梯：[QUESTION_AND_GAMEPLAY_SPEC.md](QUESTION_AND_GAMEPLAY_SPEC.md)
- 2D 美术风格圣经与动画/音效规范：[../docs/GAME_DESIGN_AND_PRODUCTION.md](../docs/GAME_DESIGN_AND_PRODUCTION.md)
