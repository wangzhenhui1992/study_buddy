"""Find a grade-three lesson and resume it after a reload on a touch tablet.

Run against app/build/web or an extracted offline package (--bundle). All
navigation is by touch. Chinese keywords are delivered to the focused field
as committed text, without setting application state or reading its storage.
"""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
import shutil
from zipfile import ZipFile

from playwright.sync_api import sync_playwright

from web_family_smoke import TouchFamily, grade_book, local_build
from web_grade_routing import BOOK, install, load_app, onboard, waiting
from web_offline_smoke import BUILD, ROOT, packaged_web


MATH = "珊瑚灯亮了"
ACTIVITY = "运动会的休息站"
TOPIC = "上海小队出发"
PROMPT = "运动会休息时，小云想补充水分"
ANSWER = "分几次小口喝"


def upper_count(web, book):
    """Count the unconditionally available fixed challenges in this book."""
    with ZipFile(web / "assets/assets/grade_library" / book["file"]) as archive:
        dungeons = json.loads(archive.read("dungeons/voyage.json"))["dungeons"]
    upper = [d for d in dungeons if d["grade"] == 3 and d["semester"] == "s1"]
    assert {MATH, ACTIVITY} <= {d["title"] for d in upper}
    assert all(d["unlock_rule"]["mode"] == "always_open" for d in upper)
    return sum(d["challenge_source"]["mode"] == "fixed_questions" for d in upper)


def spotlight(family, total, *, prepared):
    family.expect(BOOK)
    family.expect("接着学" if prepared else "下一站")
    family.expect(f"已通关 0 / {total}")
    family.center("去挑战 " + (ACTIVITY if prepared else MATH))
    view = family.snapshot()
    for other_grade in ("橡果森林岛", "森林数字桥", "松果瞭望塔"):
        assert other_grade not in view, view[:600]


def math_filter(family):
    family.tap("按单元找课")
    family.tap("课本参考")
    family.expect("1 两步四则运算与应用题")
    family.expect("沪教目录参考")
    family.search("珊瑚灯")
    family.expect("本单元匹配 1 节活动")
    for action in ("预习", "微课", "挑战"):
        family.center(f"{MATH}，{action}")
    assert "码头装货顺序" not in family.snapshot()
    family.check("04-math")
    family.tap("课外探索")
    family.expect("没找到合适的课")
    assert MATH + "，微课" not in family.snapshot()
    family.check("05-source-excludes-textbook")
    family.tap("清空关键词")
    family.expect("节活动")
    assert "没找到合适的课" not in family.snapshot()
    family.tap("返回地图")


def open_activity(family, *, completed=False):
    family.tap("按单元找课")
    family.tap("综合素养")
    family.tap("课外探索")
    family.search("运动会")
    family.expect(TOPIC)
    family.expect("本单元匹配 1 节活动")
    # The other activity is in the very same collection.
    view = family.snapshot()
    assert "跟外婆学几句上海话" not in view, view[:600]
    assert (f"{ACTIVITY}，微课，已完成" in view) == completed, view[:600]
    family.center(f"{ACTIVITY}，微课")
    if not completed:
        family.tap("课本参考")
        family.expect("没找到合适的课")
        assert f"{ACTIVITY}，微课" not in family.snapshot()
        family.tap("课外探索")
        family.expect(f"{ACTIVITY}，微课")


def answer(family, label):
    """Keep answers clear of the stage above and the fixed hint bar below."""
    for _ in range(6):
        box = family.find(label)
        if not box:
            # The bucket title is sometimes its own accessibility node.
            for locator in (family.page.get_by_text(label, exact=True),
                            family.page.get_by_label(label)):
                if locator.count():
                    box = locator.first.bounding_box()
                    if box:
                        break
        if box:
            x, y = box["x"] + box["width"] / 2, box["y"] + box["height"] / 2
            top = 222 if family.height == 528 else 270
            if top < y < family.height - 80:
                assert 0 < x < family.width, box
                if label == "选好确认":
                    family.expect("已选 2 项")
                    family.check("10-preserved-choices")
                elif label == "分好确认":
                    family.expect("全部物品都放进分类桶啦")
                    family.check("10-buckets")
                family.click(x, y)
                return
            up = y >= family.height - 80
        else:
            up = "往下看" in family.snapshot()
        # Use the child's "more" button for long answers. For a previous
        # choice, swipe the scrollbar margin instead of a draggable card.
        if up and "往下看" in family.snapshot():
            family.tap("往下看")
        else:
            family.swipe(up, column=0.97)
    raise AssertionError(f"Cannot reach {label!r} in {family.snapshot()[:700]}")


def challenge(family, total):
    family.tap(f"去挑战 {ACTIVITY}")
    family.expect(ACTIVITY)
    # Prompt order may change. Expected answers come from the scenarios,
    # never from the grade pack's recorded solutions.
    answers = {
        PROMPT: [ANSWER],
        "跑步时突然头晕": ["停止跑步", "马上告诉老师", "选好确认"],
        "运动中同伴说自己很不舒服": ["对"],
        "把能帮老师尽快找到人": [
            "在起点旁", "有帮助", "同伴头晕", "有帮助",
            "队旗图案", "暂时无关", "去年名次", "暂时无关", "分好确认",
        ],
        "老师问小云哪里不舒服": ["刚才头晕，现在还晕"],
    }
    for index in range(5):
        family.page.wait_for_timeout(450)
        view = family.snapshot()
        prompt = next((key for key in answers if key in view), None)
        assert prompt, view[:720]
        family.check(f"10-question-{index + 1}")
        for label in answers.pop(prompt):
            answer(family, label)
        family.tap("下一勺彩虹果酱" if index < 4 else "驱散迷雾领奖")
    family.expect("首答 5/5")
    family.check("11-reward")
    family.tap("返回珊瑚灯塔岛")
    family.expect(f"已通关 1 / {total}")
    family.expect("XP 65/")


def discover(family, book, report):
    total = report["upper_challenges"]
    load_app(family, report["web_js_sha256"])
    onboard(family, previous=False)
    waiting(family, "02-prepare")
    install(family, book, "03-install")
    spotlight(family, total, prepared=False)
    math_filter(family)
    open_activity(family)
    family.check("06-exploration")
    family.watch_lesson(ACTIVITY, PROMPT, ANSWER, "07-lesson")
    family.expect("XP 20/")
    spotlight(family, total, prepared=True)
    family.tap("按单元找课")
    family.center(f"{ACTIVITY}，微课，已完成")
    assert "清空关键词" not in family.snapshot()
    family.check("08-bookmark")
    family.tap("返回地图")
    load_app(family, report["web_js_sha256"], reload=True, expected=BOOK)
    family.expect("XP 20/")
    spotlight(family, total, prepared=True)
    family.check("09-resume")
    challenge(family, total)
    load_app(family, report["web_js_sha256"], reload=True, expected=BOOK)
    family.expect("XP 65/")
    family.expect(f"已通关 1 / {total}")
    family.center(f"去挑战 {MATH}")
    open_activity(family, completed=True)
    family.expect(f"{ACTIVITY}，再练，已完成")
    family.check("12-saved")
    report["xp"] = 65
    report["first_try_correct"] = 5


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", type=Path, help="Extracted folder containing start_web.py")
    parser.add_argument("--width", type=int, choices=(1024, 1280), default=1024)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    out = args.out or ROOT / "app/build" / f"qa-discovery-{args.width}"
    web = args.bundle / "web" if args.bundle else BUILD
    book = grade_book(web, 3)
    report = {
        "checks": [], "errors": [], "external_requests": [], "local_requests": 0,
        "viewports": {}, "passed": False, "version": json.loads((web / "version.json").read_bytes()),
        "source": "extracted Web package" if args.bundle else "Flutter build",
        "web_js_sha256": sha256((web / "main.dart.js").read_bytes()).hexdigest(),
        "course_version": book["version"], "pack_sha256": book["sha256"],
        "units": book["units"], "questions": book["questions"],
        "upper_challenges": upper_count(web, book),
    }
    site = packaged_web(args.bundle) if args.bundle else local_build()
    with site as origin, sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"), args=[
            "--enable-unsafe-swiftshader", "--disable-dev-shm-usage", "--disable-background-networking",
            "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
        report["browser"] = browser.version
        size = (1024, 528) if args.width == 1024 else (1280, 800)
        family = TouchFamily(browser, origin, out / "discovery", report, size)
        try:
            discover(family, book, report)
            assert not report["errors"], report["errors"]
            report["passed"] = True
        except Exception as error:
            report["errors"].append(str(error)[:480] or repr(error))
            family.page.screenshot(path=out / "failure.png")
            (out / "failure.txt").write_text(family.snapshot(), encoding="utf-8")
            raise
        finally:
            browser.close()
            (out / "results.json").write_text(
                json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
