"""The firefly bridge. Source lesson, alignment and narration, in seconds."""

PACK = "sh-2026-g1s1-cinema"
STARTER = "sh-2026-g1s1-starter"
UNIT = "sh54.g1.s1.math.u89"
KP = UNIT + ".kp01"
VIDEO = "vid.g1s1.math.u89_lantern_bridge"
GUIDE = "mat.g1s1.math.u89_jump_map"
DUNGEON = "dng.g1s1.math.u89_star_post"
TITLE = "米粒的星灯桥"
TARGET = 100
FPS = 24
POSTER = "assets/images/u89_cover.webp"
MOVIE = "assets/video/u89_lantern_bridge.mp4"
CAPTIONS = "assets/subtitles/u89_lantern_bridge.vtt"
SCENARIOS = ["preview", "consolidation", "homework_hint", "mistake_review"]
GRADE = {"grade": 1, "semester": "s1", "subject": "math"}
COMMON = {"schema_version": "1.0", "pack_id": PACK}
EDITION = {"edition_year": 2026, "curriculum_system": "shanghai_54"}
SPEECH = {"locale": "zh-CN", "speed": "slow", "audio_status": "tts_only"}
REF = "cn-math-taxonomy"

# Each line becomes one WebVTT cue and one separately paced Mandarin utterance.
# The final two columns hold the pose time for the picture-book page, and the
# directed composition. The live question fires before the worked solution.
SCENES = [
    ("hook", "米粒的星灯桥", "curious", [
        (0, "傍晚，橡果森林静悄悄。"),
        (3.5, "小狐狸米粒提着一盏星灯。"),
        (7.5, "咦，桥上的数字排成队！"),
        (11.5, "跳几格，才能把小桥点亮？"),
    ], 13, "傍晚的橡果森林，米粒提着金色星灯跑上木桥，脚下依次浮现从零到十的数字。"),
    ("concept_demo", "往右变大，往左变小", "thinking", [
        (15, "从零开始，顺着箭头看。"),
        (18.5, "每个数都有自己的位置。"),
        (22.5, "每一格都一样宽。"),
        (25, "往右跳，数字变大。"),
        (27.5, "往左跳，数字变小。"),
    ], 26.8, "桥面画出等距刻度和指向右边的箭头。萤火虫先向右飞，再向左飞，沿途照亮数字。"),
    ("worked_example", "从二向右跳三格", "happy", [
        (30, "米粒先站在二上。"),
        (32.5, "站在起点，还不算一步。"),
        (35.5, "请向右跳三格。"),
        (38, "第一跳，到三。"),
        (40, "第二跳，到四。"),
        (42, "第三跳，到五！"),
        (44, "二加三，等于五。"),
    ], 46, "起点二用空心圈标记。米粒向右跳到三、四、五，落地才添一段弧线，依次点亮三盏灯。"),
    ("worked_example", "从五向左跳两格", "encourage", [
        (47, "瞧，一片树叶飘向小桥。"),
        (50.5, "米粒从五向左跳两格。"),
        (54.5, "第一跳，到四。"),
        (56.5, "第二跳，到三。"),
        (58.5, "接住啦！五减二，等于三。"),
        (62.5, "轮到你啦！"),
        (64, "从七向左跳三格，"),
        (67, "落在哪个数？"),
    ], 61, "树叶从树梢旋转落下。米粒从五向左跳两格，在三接到树叶，跳跃轨迹保留到算式出现。"),
    ("pause_check", "从七向左跳三格", "happy", [
        (70, "你帮米粒找到方向啦！"),
        (74, "从七出发，向左跳三格。"),
        (77, "跳到六。"),
        (78.6, "再到五。"),
        (80.2, "最后到四。"),
        (81.8, "七减三，等于四。"),
        (84.5, "星灯亮啦！"),
    ], 75.8, "先停在七请孩子预测落点。答对续播后，米粒依次跳到六、五、四，星灯从桥面升起。"),
    ("summary_chant", "跳一格，记一步", "celebrate", [
        (86, "记住这句口诀。"),
        (88, "站好起点，再起跳。"),
        (91, "加向右，减向左。"),
        (94, "跳一格，记一步。"),
        (96.5, "现在去点亮你的星灯吧！"),
    ], 93.5, "晴朗的星空下，左右两支彩色箭头随口诀亮起，米粒挥手，纸灯缓缓飞向星光群岛。"),
]
HINTS = {
    "橡": "xiàng", "盏": "zhǎn", "桥": "qiáo", "数": "shù",
    "右": "yòu", "左": "zuǒ", "格": "gé", "起": "qǐ",
    "跳": "tiào", "减": "jiǎn", "诀": "jué", "灯": "dēng",
}
# Annotate challenging characters once per scene.
READINGS = ("橡盏桥", "数右左", "起跳格", "左减", "跳减灯", "诀跳格")


def qid(num):
    return f"q.g1s1.math.u89_kp01_{num:03d}"


def voice(text, readings="", audio=None):
    result = {**SPEECH, "text": text}
    if readings:
        result["pinyin_hints"] = [{"char": c, "pinyin": HINTS[c]} for c in readings]
    if audio:
        result.update(audio_status="ready", audio_path=audio)
    return result


def artwork(stem, alt, ready):
    return {"path": f"assets/images/u89_{stem}.webp",
            "alt_text": alt, "status": "ready" if ready else "planned"}


def scene_end(index):
    return SCENES[index + 1][3][0][0] if index + 1 < len(SCENES) else TARGET


def cues():
    for i, (_, _, _, lines, _, _) in enumerate(SCENES):
        for index, (start, text) in enumerate(lines):
            end = lines[index + 1][0] if index + 1 < len(lines) else scene_end(i)
            yield start, end, text


def movie(ready, web=False):
    rendered = ready and not web
    result = {
        **GRADE, "video_id": VIDEO, "title": TITLE, "kp_ids": [KP],
        "scenarios": ["preview", "consolidation", "mistake_review"],
        "production_status": "rendered" if rendered else "storyboard_ready",
        "target_duration_sec": TARGET, "aspect_ratio": "16:9",
        "style_guide": {
            "art_style": "暖色剪纸绘本，蓝绿森林和奶油色数字桥，跳跃用金色弧线逐格标出。",
            "host_companion_id": "cmp.mili_fox",
            "voice_persona": "温和、清晰的普通话女声，数数时每一步稍作停顿。",
            "max_on_screen_chars_per_scene": 12,
        },
        "media_output": {
            "video_path": MOVIE, "poster_path": POSTER, "subtitle_vtt_path": CAPTIONS,
            "encoding_profile": {"codec": "h264", "audio_codec": "aac",
                                 "resolution": "1280x720", "fps": FPS, "max_size_mb": 12},
        },
        "fallback_slideshow_ready": True,
        "scenes": [],
    }
    for i, (beat, heading, expression, lines, _, direction) in enumerate(SCENES):
        start = lines[0][0]
        key = f"sc{i + 1:02d}"
        scene = {
            "scene_id": key, "beat_type": beat, "start_sec": start,
            "duration_sec": scene_end(i) - start, "on_screen_text": heading,
            "narration": voice("".join(line for _, line in lines), READINGS[i],
                               f"assets/audio/u89_{key}.mp3" if rendered else None),
            "visual_direction": direction,
            "image_generation_prompt": "横版森林剪纸绘本。橙色小狐狸米粒，头顶嫩芽，奶油色尾尖。" + direction,
            "frame_asset": artwork(key, heading, ready),
            "companion_expression": expression, "sfx_cue": "none",
        }
        if beat == "pause_check":
            scene["pause_question_id"] = qid(1)
        result["scenes"].append(scene)
    return result


def curriculum():
    return {
        **GRADE, "unit_id": UNIT, "order": 89,
        "title": "在数射线上跳一跳", "subtitle": TITLE,
        "textbook_variant": "hujiao_2024rev",
        "textbook_chapter_ref": "一上第4单元 10以内数的加减法 · 原创延伸活动",
        "theme_story": "米粒要让桥上的星灯亮起来，帮她沿着数字桥，一格一格跳到指定位置。",
        "estimated_minutes": 10,
        "knowledge_points": [{
            "kp_id": KP, "order": 1, "title": "借助数射线理解10以内加减法",
            "kid_friendly_title": "米粒跳到哪儿了",
            "summary": "从起点开始，每跳一格记一步。向右跳相当于加，向左跳相当于减。",
            "learning_objectives": ["能指出起点、跳跃方向和格数", "能找出落点，并把跳跃过程与加减算式配对"],
            "prerequisites": [], "soft_prerequisites": ["sh54.g1.s1.math.u01.kp02"],
            "external_refs": [
                {"source": REF, "ref_id": "cnm_p010", "note": "一年级上册第4单元，10以内的加法"},
                {"source": REF, "ref_id": "cnm_p011", "note": "一年级上册第4单元，10以内的减法"},
            ],
            "target_scenarios": SCENARIOS,
            "mastery_criteria": {"min_accuracy": .8, "min_attempts": 3,
                                 "recommended_review_days": [1, 3, 7, 14, 30]},
            "tags": ["数射线", "10以内加减法", "方向与步数"],
        }],
    }


# Each illustration shows the movement, without numeric labels for the answers
# to the two independent introductory checks.
SLIDES = [
    ("找到起点", "米粒先站在二上。站好起点，不算一步。", "mǐ lì xiān zhàn zài èr shàng zhàn hǎo qǐ diǎn bú suàn yí bù",
     "start", "指一指起点", "脚下的二是起点。"),
    ("向右跳", "从二向右跳三格，依次落在三、四、五。", "cóng èr xiàng yòu tiào sān gé yī cì luò zài sān sì wǔ",
     "sc03", "看看怎么算", "二加三，等于五。"),
    ("向左跳", "从五向左跳两格，先到四，再到三。", "cóng wǔ xiàng zuǒ tiào liǎng gé xiān dào sì zài dào sān",
     "sc04", "说说怎么算", "五减二，等于三。"),
]


def guide(ready):
    slides = []
    for i, (name, text, pinyin, image, action, reward) in enumerate(SLIDES, 1):
        slides.append({
            "slide_id": f"s{i:02d}", "heading": name, "body_text": text,
            "pinyin_text": pinyin, "voice_script": voice(text),
            "visual": artwork(image, text, ready),
            "interactive_action": {"kind": "tap_reveal", "label": action, "feedback_text": reward},
            "key_takeaway": reward,
        })
    return {
        **GRADE, "material_id": GUIDE, "kp_ids": [KP], "material_type": "preview_guide",
        "scenarios": ["preview"], "title": "米粒的跳格地图", "estimated_minutes": 3,
        "companion_intro": voice("我们用手指扮小狐狸，一起在桥上跳一跳！"),
        "slides": slides, "quick_check_question_ids": [qid(2), qid(3)],
        "related_video_id": VIDEO, "tags": ["数射线", "预习", "加减法"],
    }


def dungeon(ready):
    return {
        **GRADE, "dungeon_id": DUNGEON, "dungeon_type": "subject_stage",
        "title": "星灯邮路", "story_theme": "搭好桥，帮米粒把星灯送到小树屋。",
        "unit_id": UNIT, "kp_ids": [KP], "unlock_rule": {"mode": "always_open"},
        "recommended_minutes": 5, "preview_material_ids": [GUIDE], "video_ids": [VIDEO],
        "challenge_source": {"mode": "fixed_questions", "question_ids": [qid(i) for i in (2, 3, 1, 4, 6, 5)]},
        "star_rules": {"one_star_min_accuracy": .5, "two_star_min_accuracy": .75,
                       "three_star_min_accuracy": .9, "hint_l1_penalty": False},
        "rewards": {"first_clear_xp": 60, "repeat_clear_xp": 24, "stardust": 18,
                    "guaranteed_drops": ["rew.pet_snack.honey_pinecone"],
                    "material_drops": [{"reward_id": "rew.mat.acorn_wood", "min_qty": 1, "max_qty": 2}]},
        "game_mode": {"kind": "bridge_builder", "arena_theme": "萤火虫陪米粒过桥送星灯"},
        "map_node": {"island_id": "isl.g1.acorn_forest", "x_pct": 33, "y_pct": 24,
                     "fog_radius_pct": 10, "icon": artwork("lamp", "暖黄色的小星灯", ready)},
        "companion_dialogue": {
            "intro": voice("提好星灯，看看从哪儿起跳！"),
            "mid_cheer": voice("看，桥上亮起了一串小灯！"),
            "victory": voice("过桥啦！星灯把小树屋照得暖洋洋的。"),
            "gentle_retry": voice("再来一次。手指按住起点，跳一格，记一步。"),
        },
    }


def documents(ready, web=False):
    from questions import exercises
    items = {
        "materials": guide(ready), "dungeons": dungeon(ready), "videos": movie(ready, web),
    }
    questions = exercises(ready)
    if web:
        prompt = questions[0]["prompt"]
        prompt["voice_script"] = voice(prompt["text"])
    book = {"curriculum": "curriculum.json", "gamification": []}
    pack = {"curriculum.json": {**COMMON, **EDITION, "units": [curriculum()]}}
    for kind in [*items, "questions"]:
        path = f"{kind}/u89.json"
        book[kind] = [path]
        pack[path] = {**COMMON, kind: questions if kind == "questions" else [items[kind]]}
    pack["pack.manifest.json"] = {
        **COMMON, **EDITION, "title": "米粒的星灯桥 · 一上数学动画",
        "description": "跟着米粒在数字桥上跳格子，体验十以内加减。含离线动画、分镜、导学和六道互动练习。",
        "version": "1.0.0", "grades": [1], "semesters": ["s1"], "subjects": ["math"],
        "textbook_editions": [{
            "subject": "math", "publisher": "上海教育出版社",
            "textbook_variant": "hujiao_2024rev",
            "edition_note": "原创拓展活动。参考一上第四单元公开目录草案，待纸本复核。内部编号 u89 与教材单元序号无关。",
        }],
        "files": book, "dependencies": [STARTER],
        "safety_declaration": {"offline_only": True, "no_external_urls": True,
                               "no_ads_or_iap": True, "age_band": "6-8"},
        "authors": ["Study Buddy", "cn-math-taxonomy 主题索引 · xiaoyang111222 · CC BY-NC 4.0"],
        "updated_at": "2026-12-31",
    }
    if web:
        pack["pack.manifest.json"].update(
            title="米粒的星灯桥 · 一上数学绘本",
            description="轻量分镜版。含六幅绘本、文字讲解、导学和六道互动练习，与同名动画版共用进度。",
        )
    return pack
