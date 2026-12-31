"""Independent practice and diagnosis for the number-ray lesson."""

from lesson import GRADE, GUIDE, KP, artwork, qid, voice


def choice(key, label, pinyin):
    return {"id": key, "label": label, "pinyin": pinyin}


def question(num, mode, level, text, pinyin, interaction, value, explanation,
             hints, mistakes, ready, visual=None):
    scenarios = ["consolidation", "mistake_review"]
    if level == 1:
        scenarios.append("preview")
    else:
        scenarios.append("homework_hint")
    prompt = {"text": text, "pinyin_text": pinyin,
              "voice_script": voice(text, audio="assets/audio/u89_prompt.mp3"
                                    if ready and num == 1 else None)}
    if visual:
        prompt["media"] = artwork(f"q{num}", visual, ready)
    errors = []
    for trigger, tag, cause, feedback, tip in mistakes:
        error = {"error_tag": tag, "misconception": cause, "kid_feedback": feedback,
                 "remediation_tip": tip, "recommended_material_id": GUIDE}
        if trigger is not None:
            error["trigger_value"] = trigger
        errors.append(error)
    return {
        **GRADE, "question_id": qid(num), "kp_ids": [KP],
        "scenarios": scenarios, "gameplay_type": mode,
        "difficulty": level, "cognitive_level": ["understand", "apply", "transfer"][level - 1],
        "estimated_seconds": [30, 40, 50][level - 1], "prompt": prompt,
        "interaction": interaction,
        "answer": {"value": value, "explanation_for_kid": explanation,
                   "explanation_voice": voice(explanation)},
        "hint_ladder": [
            {"level": i, "kind": kind, "text": hint,
             "voice_script": voice(hint), "reveals_final_answer": False}
            for i, (kind, hint) in enumerate(zip(
                ("direction", "method", "worked_step"), hints, strict=True
            ), 1)
        ],
        "error_diagnosis": errors, "rewards": {"base_xp": 12, "mastery_weight": 1.0},
        "tags": ["数射线", "十以内加减法", "星灯桥"],
    }


def exercises(ready):
    return [
        question(
            1, "single_choice_visual", 2,
            "从7向左跳3格，落在哪个数？",
            "cóng qī xiàng zuǒ tiào sān gé luò zài nǎ ge shù",
            {"options": [choice("A", "5", "wǔ"), choice("B", "4", "sì"),
                         choice("C", "10", "shí")]},
            "B", "找到了！往左跳，先到6，再到5，最后落在4。",
            [
                "先找到起点，再看箭头朝哪边。",
                "从起点旁边那一格开始，跳一下，记一步。",
                "米粒从7往左，先跳到6，再到5。还差最后一跳！",
            ], [
                ("A", "counting_off_by_one", "把起点也算成一步。",
                 "方向找对了！脚下的7还没动，跳出去才算第一步。", "圈出起点，只数跳过的格。"),
                ("C", "operation_sign_misread", "从7向右增加了3格。",
                 "跳了三格呢！看看箭头，往左走时数字应该变小哦。", "先辨别左右，再决定向哪边数。"),
            ], ready, "小狐狸站在数字7上，箭头指向左边。"),
        question(
            2, "true_false_visual", 1,
            "从3向右跳1格到4，对吗？",
            "cóng sān xiàng yòu tiào yì gé dào sì duì ma",
            {"options": [choice("T", "对", "duì"), choice("F", "不对", "bú duì")]},
            "T", "看得仔细！3右边紧挨着4，跳一格就到了。",
            [
                "找到米粒脚下的数。她要往哪边跳？",
                "指一指右边紧挨着的数，和题目比一比。",
                "像从0向右跳到1那样，把手指从3向右挪一格。",
            ], [
                ("F", "direction_confusion", "没找到3右边相邻的数。",
                 "谢谢你试一试！让手指站在3上，往右只挪一格再看看。", "先指出左右，再读相邻数。"),
            ], ready, "起点是3，箭头指向右边。"),
        question(
            3, "fill_blank_tiles", 1,
            "从6向左跳1格，填上落点。",
            "cóng liù xiàng zuǒ tiào yì gé tián shàng luò diǎn",
            {"template_text": "6 − 1 = ___", "tile_bank": [
                choice("N6", "6", "liù"), choice("N7", "7", "qī"), choice("N5", "5", "wǔ"),
            ]},
            ["N5"], "正好落在5！从6向左跳一格，就是6减1。",
            [
                "先看清是往左跳，还是往右跳。",
                "左边的数比起点小。只看紧挨着起点的格子。",
                "把手指按在6上，沿箭头挪一格，再读脚下的数。",
            ], [
                (["N6"], "start_as_finish", "把起点认作落点。",
                 "你找到了起点！米粒还得往左跳一下。", "把起点和落点用不同的记号标出。"),
                (["N7"], "direction_confusion", "减一误走向右边。",
                 "只跳一格，步数对啦！换到左边试试看。", "给减号配一个向左的箭头。"),
            ], ready, "小狐狸在数字6上，箭头指向左边。"),
        question(
            4, "ordering_sequence", 2,
            "从6向右跳3格，依次点出落脚数。",
            "cóng liù xiàng yòu tiào sān gé yī cì diǎn chū luò jiǎo shù",
            {"sequence_items": [
                {"item_id": "leaf", "label": "8"}, {"item_id": "apricot", "label": "9"},
                {"item_id": "plum", "label": "7"},
            ]},
            ["plum", "leaf", "apricot"], "脚印排好啦！从6向右跳，依次落在7、8、9。",
            [
                "想一想，向右走时数字会怎样变化？",
                "从起点旁边开始，一次只挪一格，别跳过中间的数。",
                "第一步从6到7，后面的两步继续向右。",
            ], [
                (["apricot", "leaf", "plum"], "sequence_reversed", "倒着排列落点。",
                 "你排得很整齐！向右跳要让数字越来越大哦。", "按箭头方向读出相邻数字。"),
                (None, "pattern_step_missed", "落脚顺序不连贯。",
                 "三张卡都找到了！先点离6最近的那张，再依次往右。", "一跳一读，确认相邻两数只差一。"),
            ], ready, "起点是6，箭头指向右边。"),
        question(
            5, "matching_pairs", 3,
            "把算式和落点连起来。",
            "bǎ suàn shì hé luò diǎn lián qǐ lái",
            {"pairs": [
                {"left_id": "A", "left_label": "3 + 2", "right_id": "P", "right_label": "5"},
                {"left_id": "B", "left_label": "9 − 2", "right_id": "Q", "right_label": "7"},
                {"left_id": "C", "left_label": "8 − 5", "right_id": "R", "right_label": "3"},
            ]},
            {"A": "P", "B": "Q", "C": "R"},
            "全都送到了！3加2得5，9减2得7，8减5得3。",
            [
                "每道算式的第一个数是起点。先看看中间的符号。",
                "加号向右跳，减号向左跳。第二个数告诉你跳几格。",
                "先试第一条路。从3向右，第一跳到4，再跳一格。",
            ], [
                (None, "sign_or_distance", "配对时混淆起点、加减号或步数。",
                 "已有线索啦！先挑一个算式，认准方向和步数，连好再换下一个。", "逐式检查起点、方向、步数和落点。"),
            ], ready),
        question(
            6, "single_choice_visual", 3,
            "从4向右跳到7，跳了几格？",
            "cóng sì xiàng yòu tiào dào qī tiào le jǐ gé",
            {"options": [choice("A", "4格", "sì gé"), choice("B", "2格", "liǎng gé"),
                         choice("C", "3格", "sān gé")]},
            "C", "数得真稳！从4到5、到6、再到7，一共跳了3格。",
            [
                "这次要找的是跳了几格，先标出起点和终点。",
                "手指每挪到下一个数，就记一步。落在终点时停下来。",
                "从4跳到5记第一步。手指继续向右，跳到7时数到几？",
            ], [
                ("A", "counting_off_by_one", "把数字个数当作格数。",
                 "两头都找到了！站在4上还没跳，跨过一格才记一步。", "比较点的个数和两点间的格数。"),
                ("B", "endpoint_omitted", "只数了起点与终点之间的两个数。",
                 "你看到了中间的数字！落在7上的最后一跳也要记上。", "在每次落脚的位置点一下，记得算上终点。"),
            ], ready, "米粒站在4上，星灯挂在7的上方。"),
    ]
