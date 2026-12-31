"""Run the JS release as a family with only a loopback static server.

Requires Python Playwright + Chromium, an existing app/build/web, Node and
the content-kit dev environment. No external hosts or application hooks.
"""
from argparse import ArgumentParser
from contextlib import contextmanager
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "app/build/web"


@contextmanager
def packaged_web(folder):
    """Use the exact offline entry point included in a tested distribution."""
    launcher = Path(folder) / "start_web.py"
    if launcher.is_symlink() or launcher.read_bytes() != (
            ROOT / "scripts/release/start_web.py").read_bytes():
        raise ValueError("Unexpected Web launcher")
    url = "http://127.0.0.1:18438/"
    with subprocess.Popen([sys.executable, "-I", "-Bu", "start_web.py"], cwd=folder,
                          stdout=subprocess.PIPE, text=True, encoding="utf-8") as server:
        try:
            if url not in server.stdout.readline():
                raise RuntimeError("Local launcher failed. Check port 18438.")
            yield url
        finally:
            server.terminate()
            server.wait(timeout=8)


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


class Family:
    def __init__(self, browser, origin, out):
        self.page = browser.new_page(viewport={"width": 1024, "height": 600},
                                     locale="zh-CN", service_workers="block")
        self.origin = origin
        self.out = out
        out.mkdir(parents=True, exist_ok=True)
        self.failures, self.checks = [], []
        page = self.page

        def offline(route):
            url = urlsplit(route.request.url)
            if url.scheme in ("http", "https") and url.netloc != urlsplit(origin).netloc:
                self.failures.append("external " + route.request.url[:200])
                route.abort()
            else:
                route.continue_()

        page.route("**/*", offline)
        page.on("response", lambda r: self.failures.append(str(r.status) + " " + r.url[:180])
                if r.status >= 400 else None)
        page.on("console", lambda m: self.failures.append(m.text[:200])
                if m.type == "error" or "Could not find a set of Noto" in m.text else None)
        page.on("pageerror", lambda e: self.failures.append(str(e)[:240]))
        page.set_default_timeout(15000)

    def check(self, name):
        self.page.screenshot(path=self.out / (name + ".png"))
        self.checks.append(name)
        print("PASS", name, flush=True)

    def ready(self, expected):
        self.page.locator("flutter-view").wait_for(state="attached", timeout=45000)
        self.page.locator("flt-semantics-placeholder").evaluate("(el) => el.click()")
        self.expect(expected, timeout=45000)

    def snapshot(self):
        return self.page.locator("body").aria_snapshot()

    def expect(self, text, timeout=12000):
        self.page.wait_for_function("""value => Array.from(
          document.querySelectorAll('flt-semantics')).some(el =>
            [el.innerText, el.getAttribute('aria-label')].some(s => s && s.includes(value)))""",
                                    arg=text, timeout=timeout)
        self.page.wait_for_timeout(350)

    def center(self, name):
        self.expect(name)
        hit = self.page.get_by_role("button", name=re.compile(re.escape(name))).first
        box = hit.bounding_box()
        assert box, name
        return box["x"] + box["width"] / 2, box["y"] + box["height"] / 2

    def click(self, x, y, ms=75):
        self.page.mouse.click(x, y, delay=ms)
        self.page.wait_for_timeout(540)

    def tap(self, name, ms=75):
        self.click(*self.center(name), ms)

    def parent(self):
        self.tap("长按 2 秒", 3200)
        self.expect("请计算")
        challenge = re.search(r"(\d+)\s*([×÷])\s*(\d+)\s*=", self.snapshot())
        assert challenge, "Unknown parent challenge"
        left, operation, right = challenge.groups()
        value = int(left) * int(right) if operation == "×" else int(left) // int(right)
        for digit in str(value):
            self.tap(digit)
        self.tap("确认验证")
        self.expect("家长守护中心")
        self.page.wait_for_timeout(450)

    def select_pack(self, path):
        with self.page.expect_file_chooser(timeout=6000) as chooser:
            self.click(*self.center("选择本机文件"))
        chooser.value.set_files(path)
        self.page.wait_for_timeout(850)

    def start(self):
        self.page.goto(self.origin, wait_until="load", timeout=60000)
        self.ready("开启冒险")
        self.check("01-profile")
        self.tap("小星")
        self.tap("开启冒险")
        self.expect("第 1 幕")
        self.check("02-story")
        for _ in range(8):
            view = self.snapshot()
            if "收进树屋" in view:
                break
            if "挥挥手" in view:
                self.tap("挥挥手")
            else:
                self.tap("完成故事" if "完成故事" in view else "继续")
        self.tap("收进树屋")
        self.expect("微课剧场")
        self.check("03-island")

    def m4(self, archive):
        self.parent()
        self.tap("内容包管理")
        self.expect("选择本机文件")
        self.select_pack([])
        self.select_pack(archive)
        self.expect("已安装「灯塔湾探险包」")
        self.check("04-import")
        self.tap("返回冒险")
        self.expect("换座岛")
        self.tap("换座岛")
        self.tap("灯塔湾")
        self.expect("灯塔栈桥")
        self.check("05-bay")
        self.tap("微课剧场")
        self.expect("灯塔湾的数字灯")
        self.check("06-cinema")
        self.tap("灯塔湾的数字灯")
        self.expect("下一镜")
        self.check("07-storyboard")
        self.tap("下一镜")
        self.tap("下一镜")
        self.expect("互动小问")
        self.tap("6 颗")
        self.tap("伙伴提示")
        self.expect("方法拆解")
        self.check("08-question")
        self.tap("7 颗")
        self.tap("看完啦")
        self.expect("经验 +20")
        self.check("09-settled")
        self.tap("回地图")
        self.expect("微课剧场")
        self.page.set_viewport_size({"width": 1280, "height": 800})
        self.page.reload()
        self.ready("换座岛")
        self.expect("XP 20/100")
        self.expect("待清雾 1 题")
        self.check("10-reloaded")
        self.parent()
        self.tap("内容包管理")
        self.expect("灯塔湾探险包")
        self.check("11-library")
        self.tap("卸载")
        self.tap("确认卸载")
        self.expect("已卸载「灯塔湾探险包」")
        self.check("12-removed")
        self.tap("返回冒险")
        self.expect("橡果森林岛")
        self.expect("XP 20/100")
        assert "待清雾 1 题" not in self.snapshot()
        assert "换座岛" not in self.snapshot()
        self.check("13-history")
        self.parent()
        self.tap("内容包管理")
        self.select_pack(archive)
        self.expect("已安装「灯塔湾探险包」")
        self.tap("返回冒险")
        self.expect("换座岛")
        self.expect("待清雾 1 题")
        self.expect("XP 20/100")
        self.check("14-reinstalled")


def main():
    parser = ArgumentParser()
    parser.add_argument("--out", type=Path, default=ROOT / "app/build/qa-web")
    args = parser.parse_args()
    assert (BUILD / "main.dart.js").is_file(), "Run flutter build web in app first"
    with TemporaryDirectory() as work, ThreadingHTTPServer(
            ("127.0.0.1", 0), partial(Handler, directory=str(BUILD))) as server:
        subprocess.run(["node", "app/test/fixtures/build_m4_pack.mjs", work],
                       cwd=ROOT, check=True)
        Thread(target=server.serve_forever, daemon=True).start()
        with sync_playwright() as pw:
            browser = pw.chromium.launch(executable_path=shutil.which("chromium"),
                                         args=["--enable-unsafe-swiftshader"])
            family = Family(browser, f"http://127.0.0.1:{server.server_port}/", args.out)
            try:
                family.start()
                family.m4(Path(work) / "bay.sbp")
                assert not family.failures, family.failures[:4]
            except Exception:
                family.page.screenshot(path=args.out / "failure.png")
                print(family.snapshot()[:950])
                raise
            finally:
                (args.out / "results.json").write_text(json.dumps({
                    "browser": browser.version, "checks": family.checks,
                    "errors": family.failures,
                }, indent=2, ensure_ascii=False), encoding="utf-8")
                browser.close()
                server.shutdown()


if __name__ == "__main__":
    main()
