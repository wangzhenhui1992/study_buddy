"""Run the same authored lesson through all three chapter actions using touch."""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil

from playwright.sync_api import sync_playwright

from web_family_smoke import TouchFamily, grade_book, local_build
from web_offline_smoke import BUILD, packaged_web


def chapter(family):
    family.tap("按单元找课")
    family.tap("课本参考")
    family.tap("2 认识图形")
    family.expect("松果瞭望塔")
    family.expect("沪教目录参考")


def preview(family):
    family.reveal("松果瞭望塔，预习")
    family.tap("松果瞭望塔，预习")
    for idx, title in enumerate(("搭座小塔", "试试底座", "圆柱怎么放", "再加一层")):
        family.expect(title)
        family.check("05-card-" + str(idx+1))
        family.tap("下一张导学卡" if idx < 3 else "进入微自测")
    for idx, (prompt, answer, finish) in enumerate([
        ("哪个最适合放在塔底", "大方盒", "下一道微自测"),
        ("圆柱横着放", "对", "完成侦察领奖励"),
    ]):
        family.expect(prompt)
        family.reveal(answer)
        family.tap(answer)
        family.reveal(finish)
        family.check("06-quiz-" + str(idx+1))
        family.tap(finish)
    family.expect("预习侦察大成功")
    family.check("07-previewed")
    family.tap("返回地图")
    family.expect("按单元找课")


def movie(family):
    family.expect("松果瞭望塔，预习，已完成")
    family.reveal("松果瞭望塔，微课")
    family.tap("松果瞭望塔，微课")
    family.expect("下一镜")
    for _ in range(3):
        family.tap("下一镜")
    family.expect("哪个最适合放在塔底")
    family.check("08-pause")
    family.tap("大方盒")
    family.tap("看完啦")
    family.expect("经验 +20")
    family.check("09-watched")
    family.tap("回地图")
    family.expect("按单元找课")


def challenge(family):
    family.expect("松果瞭望塔，微课，已完成")
    family.reveal("松果瞭望塔，挑战")
    family.tap("松果瞭望塔，挑战")
    answers = {
        "哪个最适合放在塔底": ["大方盒"],
        "圆柱横着放": ["对"],
        "把积木和能做的动作连起来":
            ["球", "滚向四方", "正方体", "换个面还能稳稳叠", "圆柱", "躺下滚，立起站", "连好确认"],
        "挑两个摆法": ["纸盒平放", "圆柱直立", "点好确认"],
    }
    for idx in range(4):
        family.page.wait_for_timeout(550)
        view = family.snapshot()
        prompt = next((q for q in answers if q in view), None)
        assert prompt, view[:640]
        family.check("10-question-" + str(idx+1))
        for option in answers.pop(prompt):
            family.reveal(option, footer=96)
            family.tap(option)
        family.tap("点亮下一颗星" if idx < 3 else "打开星空宝箱")
    family.expect("返回橡果森林岛")
    family.expect("首答 4/4")
    family.check("11-cleared")
    family.tap("返回橡果森林岛")
    family.expect("按单元找课")
    family.check("12-map")


def main():
    parser = ArgumentParser()
    parser.add_argument("--bundle", type=Path, help="Extracted folder containing start_web.py")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--width", type=int, choices=(1024, 1280), default=1024)
    args = parser.parse_args()
    web = args.bundle / "web" if args.bundle else BUILD
    book = grade_book(web, 1)
    report = {
        "checks": [], "errors": [], "external_requests": [], "local_requests": 0,
        "viewports": {}, "source": "extracted Web package" if args.bundle else "Flutter build",
        "passed": False, "version": json.loads((web / "version.json").read_bytes()),
        "course_version": book["version"], "units": book["units"], "questions": book["questions"],
        "web_js_sha256": sha256((web / "main.dart.js").read_bytes()).hexdigest(),
    }
    site = packaged_web(args.bundle) if args.bundle else local_build()
    with site as origin, sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"), args=[
            "--enable-unsafe-swiftshader", "--disable-dev-shm-usage", "--disable-background-networking",
            "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
        report["browser"] = browser.version
        size = (1024, 528) if args.width == 1024 else (1280, 800)
        family = TouchFamily(browser, origin, args.out / "chapter", report, size)
        try:
            family.start()
            family.parent()
            family.tap("内容包管理")
            family.expect_book(book)
            family.tap("安装课程")
            family.expect("SHA-256 校验通过", timeout=30000)
            family.tap("返回冒险")
            chapter(family)
            family.check("04-new-lesson")
            preview(family)
            chapter(family)
            movie(family)
            chapter(family)
            challenge(family)
            xp = re.search(r"XP (\d+)/", family.snapshot())
            assert xp and int(xp[1]) == 85, "Expected 20 for preview, 20 for video and 45 for challenge"
            report["xp"] = int(xp[1])
            family.page.reload()
            family.ready("按单元找课")
            family.expect(xp[0])
            chapter(family)
            for label in ("预习", "微课", "再练"):
                family.expect(f"松果瞭望塔，{label}，已完成")
            family.check("13-after-reload")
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


if __name__ == "__main__":
    main()
