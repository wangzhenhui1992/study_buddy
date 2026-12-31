"""Offline M5 family journey in two isolated, touch-enabled Chromium profiles.

Requires an existing Flutter JS release, Python Playwright and Chromium.
Run from the repository root, supplying the small Web edition of the sample:

  python3 scripts/qa/web_family_smoke.py --cinema /path/to/sh-2026-g1s1-cinema.sbp

Uses the accessibility tree to locate controls. Only a loopback static server,
touch input, the real file chooser and browser downloads interact with the app.
"""

from argparse import ArgumentParser
from contextlib import contextmanager
from functools import partial
from hashlib import sha256
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import re
import shutil
from tempfile import TemporaryDirectory
from threading import Thread
from time import monotonic
from urllib.parse import urlsplit
from zipfile import ZipFile

from playwright.sync_api import sync_playwright

from web_offline_smoke import BUILD, Family, Handler, ROOT, packaged_web

CINEMA = "sh-2026-g1s1-cinema"
MOVIE = "vid.g1s1.math.u89_lantern_bridge"
BRIDGE = "dng.g1s1.math.u89_star_post"
SNAPSHOT = "study_buddy_snapshot.json"


def grade_book(web, grade):
    """Verify a packaged book against its own catalog, independently of the UI."""
    library = web / "assets/assets/grade_library"
    books = json.loads((library / "catalog.json").read_bytes())["packs"]
    book, = [item for item in books if item["grade"] == grade]
    path = library / book["file"]
    assert path.stat().st_size == book["size_bytes"], path
    assert sha256(path.read_bytes()).hexdigest() == book["sha256"], path
    with ZipFile(path) as pack:
        manifest = json.loads(pack.read("pack.manifest.json"))
        assert manifest["pack_id"] == book["pack_id"] and manifest["version"] == book["version"]
        assert len(json.loads(pack.read("curriculum.json"))["units"]) == book["units"]
        assert len(json.loads(pack.read("questions/voyage.json"))["questions"]) == book["questions"]
    return book


def read_progress(path, catalog):
    """Check the downloaded file independently. Never read browser storage."""
    with ZipFile(path) as archive:
        assert sorted(archive.namelist()) == ["backup_manifest.json", SNAPSHOT]
        manifest = json.loads(archive.read("backup_manifest.json"))
        data = archive.read(SNAPSHOT)
    assert manifest["storage_format"] == "json_snapshot"
    assert manifest["files_sha256"] == {SNAPSHOT: sha256(data).hexdigest()}
    state = json.loads(data)
    packs = {p["pack_id"] for p in state["installed_packs"]}
    expected = {p["pack_id"] for p in catalog} | {CINEMA, "sh-2026-g1s1-starter"}
    assert packs == expected, packs
    dungeon = next(p for p in state["dungeon_progress"] if p["dungeon_id"] == BRIDGE)
    assert dungeon["clear_count"] == 1 and dungeon["best_stars"] == 3, dungeon
    sessions = [s for s in state["session_logs"] if s["dungeon_id"] in (MOVIE, BRIDGE)]
    assert len(sessions) == 2 and {s["dungeon_id"] for s in sessions} == {MOVIE, BRIDGE}
    assert {s["dungeon_id"]: s["total_count"] for s in sessions} == {MOVIE: 1, BRIDGE: 6}
    assert all(s["correct_count"] == s["total_count"] and s["xp_earned"] > 0
               for s in sessions), sessions
    profile = state["profiles"][0]
    assert profile["xp"] == sum(s["xp_earned"] for s in sessions) == 80
    assert profile["stardust"] == sum(s["stardust_earned"] for s in sessions)
    subjects = sorted(state["parent_settings"][0]["enabled_subjects"])
    assert subjects == ["chinese", "literacy", "math"], subjects
    return {
        "app_version": manifest["app_version"],
        "subjects": subjects,
        "stardust": profile["stardust"],
        "nickname": profile["nickname"],
        "xp": profile["xp"],
        "level": profile["level"],
        "best_stars": dungeon["best_stars"],
        "clear_count": dungeon["clear_count"],
        "questions": {s["dungeon_id"]: s["total_count"] for s in sessions},
        "xp_earned": {s["dungeon_id"]: s["xp_earned"] for s in sessions},
        "pack_ids": sorted(packs),
    }


class TouchFamily(Family):
    def __init__(self, browser, origin, out, report, size):
        self.origin, self.out = origin, out
        self.checks = report["checks"]
        self.failures = report["errors"]
        self.width, self.height = size
        report["viewports"][out.name] = list(size)
        self.out.mkdir(exist_ok=True, parents=True)
        self.context = browser.new_context(
            viewport={"width": self.width, "height": self.height},
            locale="zh-CN", has_touch=True, service_workers="block",
            accept_downloads=True,
        )

        def offline(route):
            url = urlsplit(route.request.url)
            if url.scheme == "http" and url.netloc == urlsplit(origin).netloc:
                report["local_requests"] += 1
                route.continue_()
            elif url.scheme in ("data", "blob"):
                route.continue_()
            else:
                report["external_requests"].append(route.request.url[:150])
                self.failures.append("external " + route.request.url[:150])
                route.abort()

        def block_socket(ws):
            report["external_requests"].append(ws.url[:150])
            self.failures.append("unexpected socket " + ws.url[:150])
            ws.close()

        self.context.route("**/*", offline)
        self.context.route_web_socket("**/*", block_socket)
        self.page = self.context.new_page()
        self.cdp = self.context.new_cdp_session(self.page)
        self.page.set_default_timeout(15000)
        self.page.on("response", lambda r: self.failures.append(f"{r.status} {r.url[:150]}")
                     if r.status >= 400 else None)
        self.page.on("console", lambda m: self.failures.append(m.text[:260])
                     if m.type == "error" or "Could not find a set of Noto" in m.text else None)
        self.page.on("pageerror", lambda err: self.failures.append(str(err)[:260]))

    def check(self, name):
        # Capturing the rendered Flutter canvas can be slow under SwiftShader
        # on a busy builder. Keep the UI interaction timeouts independent.
        name = f"{self.out.name}-{name}"
        self.page.screenshot(path=self.out / (name + ".png"), timeout=45000)
        assert not self.failures, self.failures[:4]
        self.checks.append(name)
        print("PASS", name, flush=True)

    def touch(self, event, x=None, y=None):
        points = [] if x is None else [{"x": x, "y": y}]
        self.cdp.send("Input.dispatchTouchEvent", {"type": event, "touchPoints": points})

    def click(self, x, y, ms=75):
        if ms > 100:
            self.touch("touchStart", x, y)
            self.page.wait_for_timeout(ms)
            self.touch("touchEnd")
        else:
            self.page.touchscreen.tap(x, y)
        self.page.wait_for_timeout(365)

    def swipe(self, up=True, *, column=0.55):
        x = self.width * column
        start, end = (0.76, 0.42) if up else (0.42, 0.76)
        self.touch("touchStart", x, self.height * start)
        for i in range(1, 11):
            self.touch("touchMove", x, self.height * (start + (end - start) * i / 10))
            self.page.wait_for_timeout(24)
        self.page.wait_for_timeout(150)
        self.touch("touchEnd")
        self.page.wait_for_timeout(350)

    def find(self, name):
        """Prefer exact button names over substring matches in navigation bars."""
        # Flutter exposes a ticket containing a labelled picture as a group.
        for role in ("button", "group"):
            for match in (name, re.compile(re.escape(name))):
                targets = self.page.get_by_role(role, name=match, exact=isinstance(match, str))
                if targets.count():
                    # Retain the page's timeout while Flutter settles the
                    # semantics tree after an animated island transition.
                    return targets.first.bounding_box()
        return None

    def center(self, name):
        box = self.find(name)
        if not box:
            self.expect(name)
            box = self.find(name)
        assert box, f"No target for {name!r}"
        x, y = box["x"] + box["width"] / 2, box["y"] + box["height"] / 2
        assert 0 <= x < self.width and 0 <= y < self.height, (name, box)
        return x, y

    def reveal(self, name, *, footer=15):
        # Flutter can keep a scrolled-off target in its accessibility tree,
        # under the pinned hint or navigation bar. Scroll the real panel first.
        for _ in range(12):
            box = self.find(name)
            if box and 0 < box["y"] + box["height"] / 2 < self.height - footer:
                return
            self.swipe()
        raise AssertionError(f"Could not scroll to {name!r}")

    def expect_book(self, book):
        self.expect(book["title"])
        self.expect(f"{book['units']} 课 · {book['questions']} 题")

    def search(self, query):
        """Type committed Chinese text into the visible Flutter search field."""
        # Flutter Web may retain a tiny offstage IME input from a previous
        # search. Only the currently rendered, full-size field is tappable.
        boxes = [el.bounding_box() for el in self.page.get_by_role("textbox").all()]
        box = next((b for b in boxes if b and b["width"] > 80 and b["height"] > 10
                    and b["x"] >= 0 and b["y"] > 0), None)
        assert box, (boxes, self.snapshot()[:500])
        x, y = box["x"] + box["width"] / 2, box["y"] + box["height"] / 2
        assert x < self.width and y < self.height, box
        self.click(x, y)
        self.page.keyboard.insert_text(query)
        self.page.keyboard.press("Enter")
        self.expect("清空关键词")

    def watch_lesson(self, lesson, prompt, answer, checkpoint):
        """Play an authored five-scene lesson with a known independent answer."""
        self.tap(lesson + "，微课")
        self.expect("下一镜")
        for _ in range(3):
            self.tap("下一镜")
        self.expect(prompt)
        self.check(checkpoint + "-question")
        self.tap(answer)
        self.tap("看完啦")
        self.expect("经验 +20")
        self.check(checkpoint + "-watched")
        self.tap("回地图")
        self.expect("按单元找课")

    def install(self, catalog, cinema, *, restoring=False):
        self.tap("内容包管理")
        self.expect("安装课程")
        if restoring:
            self.swipe()
            self.expect("本地文件缺失")
            self.check("06-missing-files")
            self.swipe(up=False)
        for book in catalog:
            self.tap(f"{book['grade']} 年级")
            self.expect_book(book)
            self.tap("安装课程")
            self.expect("SHA-256 校验通过", timeout=30000)
            self.expect(f"「{book['title']}」")
            self.check(f"10-grade-{book['grade']}")
        self.reveal("选择本机文件")
        self.select_pack(cinema)
        self.expect("「米粒的星灯桥 · 一上数学绘本」", timeout=30000)
        self.expect("共 7 个")
        self.check("11-import-cinema")
        self.tap("返回冒险")
        self.expect("共 5 座岛")

    def courses(self):
        self.tap("切换岛屿")
        self.tap("银河天文台岛")
        self.expect("当前5 年级上册")
        self.tap("想看哪一册")
        self.tap("5 年级下册")
        self.expect("当前5 年级下册")
        self.tap("想挑战哪一科")
        self.tap("英语")
        self.reveal("毕业旅行便条", footer=120)
        self.check("12-grade5-english")
        self.tap("按单元找课")
        self.tap("课本参考")
        self.expect("人教英语主题")
        self.expect("天文台值班簿")
        assert "沪教主题参考" not in self.snapshot()
        self.check("12-supplementary")
        self.tap("返回地图")
        self.tap("切换岛屿")
        self.tap("珊瑚灯塔岛")
        self.expect("当前3 年级上册")
        self.tap("按单元找课")
        self.tap("英语")
        self.tap("课本参考")
        self.expect("沪教主题参考")
        self.expect("Unit 2 Proud of you, proud of myself")
        self.expect("海星才艺章")
        self.check("12-english-unit")
        self.tap("返回地图")
        self.tap("想看哪一册")
        self.tap("3 年级下册")
        self.tap("按单元找课")
        self.tap("数学")
        self.tap("课本参考")
        self.tap("二、乘与除")
        self.expect("过渡目录")
        self.expect("灯塔票根簿")
        self.check("12-provisional-math")
        self.tap("返回地图")
        self.tap("切换岛屿")
        self.tap("橡果森林岛")
        self.expect("当前1 年级上册")

    def lesson(self, *, replay=False):
        self.tap("微课剧场")
        self.expect("全部")
        assert ("英语" in self.snapshot()) == (not replay)
        self.tap("数学")
        # The first illustrated title must be visible even after reinstalling
        # all five books. No scroll or click on an off-screen semantics node.
        self.expect("米粒的星灯桥")
        box = self.find("米粒的星灯桥")
        assert box and box["x"] < 50 and box["y"] >= 140, box
        assert box["y"] + box["height"] <= self.height, box
        self.expect("第3单元 10以内的数")
        self.check("12-theater")
        if replay:
            self.expect("看过啦")
            self.check("16-video-history")
            self.tap("地图")
            return
        self.tap("米粒的星灯桥")
        self.expect("下一镜")
        self.check("13-storyboard")
        for _ in range(4):
            self.tap("下一镜")
        self.expect("互动小问")
        self.expect("从7向左跳3格")
        self.check("14-pause-check")
        self.tap("4")
        self.tap("看完啦")
        self.expect("经验 +20")
        self.check("15-video-reward")
        self.tap("回地图")
        self.expect("XP 20/100")

    def bridge(self, *, history=False):
        self.tap("想挑战哪一科")
        self.expect("全部学科")
        assert ("英语" in self.snapshot()) == (not history)
        self.tap("数学")
        self.reveal("星灯邮路", footer=120)
        if history:
            self.expect("星灯邮路，已通关")
            self.check("17-bridge-history")
            return
        self.tap("星灯邮路")
        # Exercise the six authored prompts with independently specified answers.
        answers = {
            "从3向右跳1格": ["对"],
            "从6向左跳1格": ["5", "放上木板"],
            "从7向左跳3格": ["4"],
            "从6向右跳3格": ["7", "8", "9", "排好出发"],
            "从4向右跳到7": ["3格"],
            "把算式和落点连起来": ["3 + 2", "5", "9 − 2", "7", "8 − 5", "3", "连好确认"],
        }
        for i in range(6):
            self.page.wait_for_timeout(500)
            view = self.snapshot()
            prompt = next((q for q in answers if q in view), None)
            assert prompt, view[:850]
            if i == 0:
                self.check("16-bridge")
            for label in answers.pop(prompt):
                if label in ("排好出发", "连好确认"):
                    self.reveal(label, footer=96)
                    self.check("16-order" if label == "排好出发" else "16-match")
                self.tap(label)
            if prompt == "从6向左跳1格":
                self.check("16-solved")
            self.tap("下一块木板" if i < 5 else "打开对岸宝箱")
        self.expect("返回橡果森林岛")
        self.expect("首答 6/6")
        self.check("17-bridge-reward")
        self.tap("返回橡果森林岛")
        self.expect("微课剧场")

    def export(self, path, catalog, *, disable_english=False):
        self.parent()
        if disable_english:
            self.expect("启用学科")
            self.tap("英语")
            self.reveal("保存设置")
            self.tap("保存设置")
            self.swipe(up=False)
            self.expect("家长配置已保存")
            self.check("17-subjects")
        self.tap("离线备份")
        with self.page.expect_download() as pending:
            self.tap("另存到设备")
        download = pending.value
        assert download.suggested_filename.endswith(".sbk")
        download.save_as(path)
        self.expect("已请求下载")
        self.check("18-save-as")
        return read_progress(path, catalog)

    def pick_backup(self, path):
        with self.page.expect_file_chooser() as pending:
            self.tap("从设备恢复")
        pending.value.set_files(path)
        self.expect("恢复这个备份")

    def restore(self, path, progress):
        self.expect("XP 0/100")
        self.parent()
        self.tap("离线备份")
        self.pick_backup(path)
        self.tap("取消")
        self.expect("从设备恢复")
        assert "恢复这个备份" not in self.snapshot()

        # Keep the ZIP and JSON valid but make the snapshot differ from the
        # recorded checksum. The blank profile must survive this attempt.
        damaged = path.with_name("damaged.sbk")
        with ZipFile(path) as old, ZipFile(damaged, "w") as new:
            new.writestr("backup_manifest.json", old.read("backup_manifest.json"))
            new.writestr(SNAPSHOT, old.read(SNAPSHOT) + b"\n")
        self.pick_backup(damaged)
        self.tap("确认恢复")
        self.expect("SHA-256）不匹配")
        self.expect("原有学习档案完整无损")
        self.check("04-rejected")
        self.tap("返回冒险")
        self.expect("XP 0/100")
        self.parent()
        self.tap("离线备份")
        self.pick_backup(path)
        self.check("04-confirm-restore")
        self.tap("确认恢复")
        self.expect("学习档案已恢复")
        self.expect(f"XP {progress['xp']}/")
        self.expect("家长身份需重新验证")
        self.expect("长按 2 秒")
        assert "离线备份" not in self.snapshot()
        assert "切换岛屿" not in self.snapshot()
        self.check("05-restored")
        self.parent()


@contextmanager
def local_build():
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(BUILD))) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            yield f"http://127.0.0.1:{server.server_port}/"
        finally:
            server.shutdown()


def main():
    parser = ArgumentParser()
    parser.add_argument("--bundle", type=Path, help="Extracted folder containing start_web.py")
    parser.add_argument("--cinema", type=Path, required=True, help="Web sample .sbp")
    parser.add_argument("--out", type=Path, default=ROOT / "app/build/qa-web-family")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    web = args.bundle / "web" if args.bundle else BUILD
    index = web / "assets/assets/grade_library/catalog.json"
    assert index.is_file(), "Build the M5 Web JS release first"
    catalog = [grade_book(web, grade) for grade in range(1, 6)]
    assert [p["grade"] for p in json.loads(index.read_bytes())["packs"]] == list(range(1, 6))
    assert args.cinema.is_file(), args.cinema
    start = monotonic()
    report = {
        "checks": [], "errors": [], "local_requests": 0, "external_requests": [],
        "source": "extracted Web package" if args.bundle else "Flutter build",
        "viewports": {}, "version": json.loads((web / "version.json").read_bytes()),
        "web_js_sha256": sha256((web / "main.dart.js").read_bytes()).hexdigest(),
        "cinema_sha256": sha256(args.cinema.read_bytes()).hexdigest(),
        "grade_catalog_sha256": sha256(index.read_bytes()).hexdigest(),
        "courses": sum(p["units"] for p in catalog),
        "questions": sum(p["questions"] for p in catalog),
        "passed": False,
    }
    site = packaged_web(args.bundle) if args.bundle else local_build()
    with TemporaryDirectory() as work, site as origin:
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                executable_path=shutil.which("chromium"),
                args=["--enable-unsafe-swiftshader", "--disable-dev-shm-usage",
                      "--disable-background-networking",
                      "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"],
            )
            report["browser"] = browser.version
            family = None
            try:
                backup = Path(work) / "family.sbk"
                family = TouchFamily(browser, origin, args.out / "source", report, (1280, 800))
                family.start()
                family.parent()
                family.install(catalog, args.cinema)
                family.courses()
                family.lesson()
                family.bridge()
                report["progress"] = family.export(backup, catalog, disable_english=True)
                report["backup_bytes"] = backup.stat().st_size
                family.context.close()

                family = TouchFamily(browser, origin, args.out / "restored", report, (1024, 528))
                family.start()
                family.restore(backup, report["progress"])
                family.install(catalog, args.cinema, restoring=True)
                family.page.reload()
                family.ready("共 5 座岛")
                family.expect(f"XP {report['progress']['xp']}/")
                family.check("12-reloaded")
                family.tap("按单元找课")
                family.expect("沪教目录参考")
                assert "英语" not in family.snapshot()
                family.tap("课本参考")
                family.tap("2 认识图形")
                family.expect("松果瞭望塔")
                family.check("12-compact-directory")
                family.tap("返回地图")
                family.lesson(replay=True)
                family.bridge(history=True)
                restored = family.export(Path(work) / "restored.sbk", catalog)
                assert restored == report["progress"], (report["progress"], restored)
                assert not report["errors"], report["errors"]
                report["restored_progress"] = restored
                version = report["version"]
                build = f"{version['version']}+{version['build_number']}"
                assert restored["app_version"] == build, (restored["app_version"], build)
                report["passed"] = True
                print("PASS fresh-profile history and progress", flush=True)
            except Exception as error:
                report["errors"].append(str(error)[:480] or repr(error))
                if family and not family.page.is_closed():
                    family.page.screenshot(path=args.out / "failure.png")
                    (args.out / "failure.txt").write_text(family.snapshot(), encoding="utf-8")
                    print(family.snapshot()[:1400], flush=True)
                raise
            finally:
                report["seconds"] = round(monotonic() - start, 1)
                (args.out / "results.json").write_text(
                    json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
                browser.close()


if __name__ == "__main__":
    main()
