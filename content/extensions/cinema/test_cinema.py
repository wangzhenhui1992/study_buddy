"""Check the authored maths, alignment, stills, fallback and pack integrity."""

from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from zipfile import ZipFile

from cutouts import font, mark
from film import STEM, subtitles
from lesson import PACK, STARTER, TARGET, cues, documents, movie, qid
from questions import exercises
from stage import CARDS, DEMONSTRATIONS

ROOT = Path(__file__).resolve().parents[3]


class CinemaTest(unittest.TestCase):
    def setUp(self):
        self.questions = exercises(True)
        self.video = movie(True)

    def test_recalculate_choices(self):
        for n, expected in [(1, 7-3), (2, 3+1 == 4), (3, 6-1), (6, 7-4)]:
            q = self.questions[n-1]
            choices = q["interaction"]
            options = choices.get("options") or choices["tile_bank"]
            answer = q["answer"]["value"]
            if isinstance(answer, list):
                answer, = answer
            label = ("对" if expected else "不对") if n == 2 else str(expected)
            keys = [item["id"] for item in options if item["label"].removesuffix("格") == label]
            self.assertEqual(keys, [answer], q["question_id"])

    def test_order_and_match(self):
        order, match = self.questions[3:5]
        values = {item["item_id"]: int(item["label"]) for item in order["interaction"]["sequence_items"]}
        self.assertEqual([values[k] for k in order["answer"]["value"]], [7, 8, 9])
        self.assertNotEqual(list(values.values()), [7, 8, 9])
        pairs = match["interaction"]["pairs"]
        targets = {int(pair["right_label"]): pair["right_id"] for pair in pairs}
        self.assertEqual(len(targets), len(pairs))
        for item in pairs:
            a, operator, b = item["left_label"].split()
            result = {"+": int(a)+int(b), "−": int(a)-int(b)}[operator]
            self.assertEqual(match["answer"]["value"][item["left_id"]], targets[result])

    def test_hint_steps_and_independent_checks(self):
        self.assertEqual(len({q["gameplay_type"] for q in self.questions}), 5)
        for q in self.questions:
            steps = q["hint_ladder"]
            self.assertEqual([h["level"] for h in steps], [1, 2, 3])
            self.assertTrue(all(not h["reveals_final_answer"] for h in steps))
            for hint in steps[:2]:
                self.assertNotRegex(hint["text"], r"[0-9=]|答案|选项|选[ABC]")
        ids = documents(True)["materials/u89.json"]["materials"][0]["quick_check_question_ids"]
        self.assertEqual(ids, [qid(2), qid(3)])
        self.assertNotIn(qid(1), ids)

    def test_pinyin_alignment(self):
        guide = documents(True)["materials/u89.json"]["materials"][0]
        for item in guide["slides"] + [q["prompt"] for q in self.questions]:
            text = item.get("body_text") or item["text"]
            self.assertEqual(len(re.findall(r"[一-龥0-9]", text)), len(item["pinyin_text"].split()), text)
        for scene in self.video["scenes"]:
            voice = scene["narration"]
            for reading in voice["pinyin_hints"]:
                self.assertIn(reading["char"], voice["text"])

    def test_no_missing_glyphs(self):
        for _, title, subtitle in CARDS:
            for text, face in ((title, "latin" if "=" in title else "zh"), (subtitle, "zh")):
                lettering = font(face, 48)
                missing = bytes(lettering.getmask("\U0010ffff"))
                for glyph in set(text.replace(" ", "")):
                    self.assertNotEqual(bytes(lettering.getmask(glyph)), missing, glyph)

    def test_narration_alignment(self):
        cursor = 0
        for start, end, line in cues():
            self.assertEqual(start, cursor)
            self.assertGreater(end-start, 1)
            self.assertLessEqual(len(line), 12)
            cursor = end
        self.assertEqual(cursor, TARGET)
        for scene in self.video["scenes"]:
            head, tail = scene["start_sec"], scene["start_sec"]+scene["duration_sec"]
            script = "".join(line for start, end, line in cues() if head <= start and end <= tail)
            self.assertEqual(scene["narration"]["text"], script)

    def test_reviewed_stem_and_script_stay_together(self):
        # Changing the words requires recording and listening to the new line.
        self.assertEqual(sha256(STEM.read_bytes()).hexdigest(),
                         "9782c8e527b22c4daee491c100e400aab07a2755d42eaf89a5316cb37d510778")
        self.assertEqual(sha256(subtitles().encode()).hexdigest(),
                         "50553db90b0cf93ba3a1ec62cf5fd5b2de353d1a0fd0f1b40443f23984ccebb9")

    def test_exact_landings_and_pause_before_answer(self):
        self.assertEqual({mark(i+1)-mark(i) for i in range(10)}, {104})
        for demo, expected in zip(DEMONSTRATIONS, [[3, 4, 5], [4, 3], [6, 5, 4]], strict=True):
            _, number, sign, times, duration = demo
            landings = [number+sign*(index+1) for index in range(len(times))]
            self.assertEqual(landings, expected)
            self.assertTrue(all(a+duration < b for a, b in zip(times, times[1:])))
        check, = [s for s in self.video["scenes"] if s["beat_type"] == "pause_check"]
        self.assertEqual(check["pause_question_id"], qid(1))
        self.assertEqual(check["start_sec"], 70)
        self.assertLess(70, DEMONSTRATIONS[-1][3][0])
        self.assertFalse(any("7 − 3 = 4" in card for start, card, _ in CARDS if start <= 70))
        self.assertEqual("".join(line for start, end, line in cues() if 64 <= start and end <= 70),
                         "从七向左跳三格，落在哪个数？")

    def test_web_alternative_keeps_the_same_lesson(self):
        full, web = documents(True), documents(True, web=True)
        for name in ("curriculum.json", "dungeons/u89.json", "materials/u89.json"):
            self.assertEqual(full[name], web[name])
        self.assertEqual(web["pack.manifest.json"]["dependencies"], [STARTER])
        self.assertEqual(web["pack.manifest.json"]["pack_id"], PACK)
        lite = web["videos/u89.json"]["videos"][0]
        self.assertEqual(lite["production_status"], "storyboard_ready")
        self.assertTrue(lite["fallback_slideshow_ready"])
        for page, scene in zip(lite["scenes"], self.video["scenes"], strict=True):
            self.assertEqual(page["frame_asset"], scene["frame_asset"])
            self.assertEqual(page["frame_asset"]["status"], "ready")
            self.assertNotIn("audio_path", page["narration"])
            self.assertEqual(page["narration"]["text"], scene["narration"]["text"])
            self.assertEqual(page.get("pause_question_id"), scene.get("pause_question_id"))

    def test_content_kit_rejects_tampered_pack(self):
        kit = ["node", str(ROOT / "tools/content-kit/bin/content-kit.mjs")]
        deps = ["--packs-root", str(ROOT / "content/packs")]
        with tempfile.TemporaryDirectory() as folder:
            directory = Path(folder)
            for name, obj in documents(False).items():
                target = directory / PACK / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(json.dumps(obj, ensure_ascii=False), encoding="utf-8")
            good, corrupt = directory / "good.sbp", directory / "corrupt.sbp"
            subprocess.run(kit + ["package", directory / PACK, "--out", good] + deps,
                           check=True, stdout=subprocess.DEVNULL)
            with ZipFile(good) as source, ZipFile(corrupt, "w") as altered:
                for name in source.namelist():
                    data = source.read(name)
                    altered.writestr(name, data + b" " if name == "curriculum.json" else data)
            check = subprocess.run(kit + ["verify-sbp", corrupt] + deps, capture_output=True, text=True)
            self.assertNotEqual(check.returncode, 0)
            self.assertRegex(check.stdout + check.stderr, r"CHECKSUM|HASH_MISMATCH")


if __name__ == "__main__":
    unittest.main()
