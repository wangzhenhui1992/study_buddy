"""Exercise a grade 3 profile with only the starter island installed, offline."""
from argparse import ArgumentParser
from contextlib import contextmanager
from hashlib import sha256
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import re
import shutil
from threading import Event, Thread

from playwright.sync_api import sync_playwright

from web_family_smoke import TouchFamily, grade_book, local_build
from web_offline_smoke import BUILD, ROOT, Handler, packaged_web


PREPARE = "准备 3 年级课程"
INSTALL_GATE = "长按 2 秒，验证后选择本地课程"
TRIAL = "先体验 1 年级"
RETURN = "回到 3 年级"
BOOK = "当前3 年级上册"
LESSON = "珊瑚灯亮了，微课"


@contextmanager
def upgrade_site(previous, current, upgraded):
    """Keep the browser origin and profile while swapping only static files."""
    def serve_files(*args):
        root = current if upgraded.is_set() else previous
        return Handler(*args, directory=str(root))

    with ThreadingHTTPServer(("127.0.0.1", 0), serve_files) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            yield f"http://127.0.0.1:{server.server_port}/"
        finally:
            server.shutdown()


def load_app(family, expected_js, *, reload=False, expected=None):
    with family.page.expect_response(re.compile(r"/main\.dart\.js(?:\?.*)?$"), timeout=60000) as js:
        if reload:
            family.page.reload()
        else:
            family.page.goto(family.origin, wait_until="load", timeout=60000)
    assert sha256(js.value.body()).hexdigest() == expected_js, "Unexpected Web release loaded"
    family.ready(expected or (PREPARE if reload else "开启冒险"))


def onboard(family, *, previous):
    family.tap("小星")
    if family.height == 528:
        # The profile scrolls independently of the companion on the right.
        x = family.width * .25
        family.touch("touchStart", x, family.height * .76)
        for i in range(1, 11):
            family.touch("touchMove", x, family.height * (.76 - .03 * i))
            family.page.wait_for_timeout(24)
        family.touch("touchEnd")
        family.page.wait_for_timeout(450)
    family.tap("三年级")
    if not previous:
        family.expect("三年级课程，开场后请家长安装")
    family.check("01-profile")
    family.tap("开启冒险")
    family.expect("第 1 幕")
    for _ in range(8):
        view = family.snapshot()
        if "收进树屋" in view:
            break
        if "挥挥手" in view:
            family.tap("挥挥手")
        else:
            family.tap("完成故事" if "完成故事" in view else "继续")
    family.tap("收进树屋")
    if previous:
        family.expect("橡果森林岛")
        family.expect("森林数字桥")
        assert PREPARE not in family.snapshot()
        family.check("01-previous-wrong-island")


def waiting(family, checkpoint):
    family.expect(PREPARE)
    family.center(INSTALL_GATE)
    family.center(TRIAL)
    view = family.snapshot()
    for hidden in ("请计算", "返回冒险", "橡果森林岛", "森林数字桥",
                   "按单元找课", "预习侦察", "微课剧场", "学伴实验室"):
        assert hidden not in view, f"Unexpected {hidden} during {checkpoint}"
    family.check(checkpoint)


def trial_and_cancel(family):
    waiting(family, "02-missing-grade")
    family.tap(INSTALL_GATE)
    waiting(family, "03-short-tap")
    family.tap(INSTALL_GATE, 3200)
    family.expect("请计算")
    family.tap("暂不验证，返回")
    waiting(family, "04-cancel")
    family.tap(TRIAL)
    family.expect("橡果森林岛")
    family.expect("1 年级上册 · 体验中")
    family.expect(RETURN)
    family.check("05-explicit-trial")
    family.tap(RETURN)
    waiting(family, "06-return")
    family.tap(TRIAL)
    family.expect(RETURN)
    family.page.reload()
    family.ready(PREPARE)
    waiting(family, "07-trial-expired")


def install(family, book, checkpoint):
    # The ordinary parent button opens settings. Only the dedicated button
    # should open the library with the profile's grade already selected.
    family.tap(INSTALL_GATE, 3200)
    family.expect("请计算")
    challenge = re.search(r"(\d+)\s*([×÷])\s*(\d+)\s*=", family.snapshot())
    assert challenge, "Unknown parent challenge"
    left, operation, right = challenge.groups()
    value = int(left) * int(right) if operation == "×" else int(left) // int(right)
    for digit in str(value):
        family.tap(digit)
    family.tap("确认验证")
    family.expect("家长守护中心")
    family.expect_book(book)
    family.expect("安装课程")
    family.check(checkpoint + "-preselected")
    family.tap("安装课程")
    family.expect("SHA-256 校验通过", timeout=30000)
    family.expect(f"已安装「{book['title']}」 · v{book['version']}")
    family.check(checkpoint + "-installed")
    family.tap("返回冒险")
    family.expect(BOOK)
    family.expect(book["island"])
    assert "森林数字桥" not in family.snapshot()
    family.check(checkpoint + "-map")


def chapter(family, checkpoint, *, completed):
    family.expect(BOOK)
    family.expect("XP 20/" if completed else "XP 0/")
    family.tap("按单元找课")
    family.expect("1 两步四则运算与应用题")
    family.expect(LESSON)
    view = family.snapshot()
    assert (f"{LESSON}，已完成" in view) == completed, view[:640]
    assert "松果瞭望塔" not in view
    family.check(checkpoint)


def learn(family):
    chapter(family, "09-math", completed=False)
    family.tap(LESSON)
    family.expect("下一镜")
    for _ in range(3):
        family.tap("下一镜")
    family.expect("算8＋3×7，先算哪一部分？")
    family.check("10-grade-3-question")
    family.tap("3×7")
    family.tap("看完啦")
    family.expect("经验 +20")
    family.check("11-watched")
    family.tap("回地图")
    family.expect(BOOK)
    family.page.reload()
    family.ready(BOOK)
    chapter(family, "12-after-reload", completed=True)
    family.tap("返回地图")


def reinstall(family, book):
    family.expect(BOOK)
    family.parent()
    family.tap("内容包管理")
    family.reveal("卸载")
    family.tap("卸载")
    family.tap("确认卸载")
    family.expect(f"已卸载「{book['title']}」")
    family.tap("返回冒险")
    waiting(family, "13-uninstalled")
    install(family, book, "14-reinstall")
    chapter(family, "15-retained-progress", completed=True)


def main():
    parser = ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--bundle", type=Path, help="Extracted folder containing start_web.py")
    mode.add_argument("--previous", type=Path, help="Serve a 1.1.0, 1.2.0 or 1.2.1 Web root first")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--width", type=int, choices=(1024, 1280), default=1024)
    args = parser.parse_args()
    suffix = "-upgrade" if args.previous else ""
    out = args.out or ROOT / "app/build" / f"qa-grade{suffix}-{args.width}"
    web = args.bundle / "web" if args.bundle else BUILD
    index = web / "assets/assets/grade_library/catalog.json"
    book = grade_book(web, 3)
    report = {
        "checks": [], "errors": [], "external_requests": [], "local_requests": 0,
        "viewports": {}, "passed": False, "pack": book["pack_id"],
        "source": "extracted Web package" if args.bundle else "Flutter build",
        "version": json.loads((web / "version.json").read_bytes()),
        "web_js_sha256": sha256((web / "main.dart.js").read_bytes()).hexdigest(),
        "grade_catalog_sha256": sha256(index.read_bytes()).hexdigest(),
        "course_version": book["version"],
        "units": book["units"], "questions": book["questions"],
    }
    if args.previous:
        report["previous_version"] = json.loads((args.previous / "version.json").read_bytes())
        report["previous_js_sha256"] = sha256((args.previous / "main.dart.js").read_bytes()).hexdigest()
        assert report["previous_version"]["version"] in ("1.1.0", "1.2.0", "1.2.1")
        assert report["previous_js_sha256"] != report["web_js_sha256"], "Build the new Web release first"
        upgraded = Event()
        site = upgrade_site(args.previous, web, upgraded)
    else:
        site = packaged_web(args.bundle) if args.bundle else local_build()
    with site as origin, sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"), args=[
            "--enable-unsafe-swiftshader", "--disable-dev-shm-usage", "--disable-background-networking",
            "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
        report["browser"] = browser.version
        size = (1024, 528) if args.width == 1024 else (1280, 800)
        family = TouchFamily(browser, origin, out / "grade", report, size)
        try:
            load_app(family, report.get("previous_js_sha256", report["web_js_sha256"]))
            # 1.2.1 introduced the grade preparation screen. Older releases
            # showed grade-one challenges even after selecting grade three.
            wrong_island = args.previous and report["previous_version"]["version"] != "1.2.1"
            onboard(family, previous=bool(wrong_island))
            if args.previous:
                if not wrong_island:
                    waiting(family, "01-previous-awaiting-install")
                upgraded.set()
                load_app(family, report["web_js_sha256"], reload=True)
            trial_and_cancel(family)
            install(family, book, "08-install")
            family.expect("下一站")
            family.center("去挑战 珊瑚灯亮了")
            learn(family)
            family.expect("接着学")
            family.center("去挑战 珊瑚灯亮了")
            reinstall(family, book)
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
