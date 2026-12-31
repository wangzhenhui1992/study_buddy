"""Validate a same-origin upgrade from a published 1.1.0 or 1.2.1 Web release.

The previous directory must contain index.html. Only the static directory
changes. The profile and all course data are entered via the public UI.
"""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil
from threading import Event

from playwright.sync_api import sync_playwright

from web_family_smoke import TouchFamily, grade_book
from web_grade_routing import BOOK, LESSON, install, learn, load_app, onboard, upgrade_site, waiting
from web_lesson_discovery import ACTIVITY, ANSWER, PROMPT, open_activity
from web_offline_smoke import BUILD, ROOT


def prior_stage(family, previous_js):
    with family.page.expect_response(re.compile(r"/main\.dart\.js(?:\?.*)?$"), timeout=60000) as js:
        family.start()
    assert sha256(js.value.body()).hexdigest() == previous_js
    family.parent()
    family.tap('内容包管理')
    family.tap('安装课程')
    family.expect('SHA-256 校验通过', timeout=30000)
    family.check('04-installed-v1')
    family.tap('返回冒险')
    family.tap('想挑战哪一科')
    family.tap('数学')
    family.reveal('排队上船', footer=120)
    family.tap('排队上船')
    answers = {
        '8 颗松果比 6 颗多': ['对'],
        '哪个数比 7 小': ['5'],
        '把号码从小到大排好': ['2', '4', '6', '9', '排好出发'],
        '让两边的船票一样多': ['8', '放上木板'],
    }
    for i in range(len(answers)):
        family.page.wait_for_timeout(500)
        view = family.snapshot()
        prompt = next((key for key in answers if key in view), None)
        assert prompt, view[:600]
        for name in answers.pop(prompt):
            if name == '排好出发':
                family.reveal(name, footer=96)
            family.tap(name)
        family.tap('下一块木板' if i < 3 else '打开对岸宝箱')
    family.expect('首答 4/4')
    family.check('05-previous-reward')
    family.tap('返回橡果森林岛')
    family.expect('微课剧场')
    xp = re.search(r'XP (\d+)/', family.snapshot())
    assert xp and int(xp[1]) > 0
    return int(xp[1])


def previous_grade_three(family, book, previous_js):
    load_app(family, previous_js)
    onboard(family, previous=False)
    waiting(family, "01-ready")
    install(family, book, "02-prior")
    learn(family)
    family.expect("XP 20/")
    return 20


def change_edition(family, previous, current):
    family.parent()
    family.tap("内容包管理")
    family.expect_book(current)
    grade = current["grade"]
    before, after = previous["version"], current["version"]
    units = current["units"] - previous["units"]
    questions = current["questions"] - previous["questions"]
    assert units > 0 and questions > 0
    summary = f"v{before} → v{after}，多 {units} 课、{questions} 题"
    family.expect(summary)
    family.tap("课程依据与许可")
    family.expect(f"{grade} 年级用书对照")
    family.expect("上海市教委")
    family.expect("肖杨")
    family.expect("Attribution-NonCommercial 4.0 International")
    family.check("07-source")
    family.tap("返回课程")
    for decision in ("取消", "确认更新"):
        family.tap("更新课程")
        family.expect(f"更新{grade}年级课程？")
        family.expect(f"当前为 v{before}，随应用提供的是 v{after}")
        family.expect("保留学习记录")
        if decision == "取消":
            family.check("07-before-upgrade")
        family.tap(decision)
        if decision == "取消":
            family.expect(summary)
            assert "已更新「" not in family.snapshot()
            family.check("07-cancelled")
    family.expect(f"已更新「{current['title']}」 · v{before} → v{after}", timeout=30000)
    family.expect("SHA-256 校验通过")
    family.expect(f"{current['units']} 个单元")
    assert summary not in family.snapshot()
    family.check("08-upgraded-pack")
    family.tap("返回冒险")


def chapter_upgrade(family, previous, current, report):
    xp = report["prior_xp"]
    grade = previous["grade"]

    def reload_map(expected_xp):
        load_app(family, report["current_js"], reload=True, expected="按单元找课")
        family.expect(f"XP {expected_xp}/")
        family.expect(BOOK if grade == 3 else "当前1 年级上册")

    # First change only the application. The child's old SBP stays installed
    # until a parent explicitly confirms the separate local course update.
    reload_map(xp)
    family.check("06-upgraded-app")
    change_edition(family, previous, current)
    reload_map(xp)
    if grade == 1:
        family.tap("想挑战哪一科")
        family.tap("数学")
        family.reveal("排队上船，已通关", footer=120)
        family.check("09-retained-stage")
        family.tap("按单元找课")
        family.tap("课本参考")
        family.tap("2 认识图形")
        family.expect("沪教目录参考")
        family.reveal("松果瞭望塔，微课")
        family.check("10-chapter")
        family.watch_lesson("松果瞭望塔", "哪个最适合放在塔底", "大方盒", "11-new")
    else:
        family.expect("接着学")
        family.center("去挑战 珊瑚灯亮了")
        family.tap("按单元找课")
        family.expect(f"{LESSON}，已完成")
        family.check("09-retained-video")
        family.tap("返回地图")
        open_activity(family)
        family.check("10-exploration")
        family.watch_lesson(ACTIVITY, PROMPT, ANSWER, "11-new")
    reload_map(xp + 20)
    if grade == 1:
        family.tap("按单元找课")
        family.tap("2 认识图形")
        family.expect("松果瞭望塔，微课，已完成")
    else:
        family.center(f"去挑战 {ACTIVITY}")
        open_activity(family, completed=True)
    family.check("14-new-history")
    report["final_xp"] = xp + 20


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--previous", required=True, type=Path)
    parser.add_argument("--current", type=Path, default=BUILD)
    parser.add_argument("--out", type=Path, default=ROOT / "app/build/qa-upgrade")
    parser.add_argument("--width", type=int, choices=(1024, 1280), default=1280)
    parser.add_argument("--previous-only", action="store_true")
    args = parser.parse_args()
    previous = args.previous.resolve()
    current = args.current.resolve()
    prior_version = json.loads((previous / "version.json").read_bytes())["version"]
    grade, prior_course = {"1.1.0": (1, "1.0.0"), "1.2.1": (3, "1.1.0")}[prior_version]
    old_book = grade_book(previous, grade)
    assert old_book["version"] == prior_course
    report = {
        "checks": [], "errors": [], "local_requests": 0, "external_requests": [],
        "viewports": {}, "passed": False, "grade": grade,
        "previous_version": prior_version, "previous_book": old_book,
        "previous_js": sha256((previous / "main.dart.js").read_bytes()).hexdigest(),
    }
    if not args.previous_only:
        report["version"] = json.loads((current / "version.json").read_bytes())
        assert report["version"]["version"] == "1.3.0"
        report["current_js"] = sha256((current / "main.dart.js").read_bytes()).hexdigest()
        new_book = grade_book(current, grade)
        assert new_book["pack_id"] == old_book["pack_id"] and new_book["version"] == "1.2.0"
        report["current_book"] = new_book

    upgraded = Event()
    with upgrade_site(previous, current, upgraded) as origin, sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"), args=[
            "--enable-unsafe-swiftshader", "--disable-dev-shm-usage", "--disable-background-networking",
            "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
        report["browser"] = browser.version
        size = (1024, 528) if args.width == 1024 else (1280, 800)
        family = TouchFamily(browser, origin, args.out / "upgrade", report, size)
        try:
            report["prior_xp"] = (prior_stage(family, report["previous_js"]) if grade == 1 else
                                  previous_grade_three(family, old_book, report["previous_js"]))
            if not args.previous_only:
                upgraded.set()
                chapter_upgrade(family, old_book, new_book, report)
            assert not report["errors"], report["errors"]
            report["passed"] = True
        except Exception as error:
            report["errors"].append(str(error)[:480] or repr(error))
            family.page.screenshot(path=args.out / "failure.png")
            (args.out / "failure.txt").write_text(family.snapshot(), encoding="utf-8")
            raise
        finally:
            browser.close()
            (args.out / "results.json").write_text(
                json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("PASS prior course" if args.previous_only else "PASS previous reward, upgrade, new lesson and reload")


if __name__ == "__main__":
    main()
