"""Run the release in offline Chromium and observe real HTML audio playback.

Use the browser's unmodified decoding, play promises, timing and media events.
No access to Flutter objects, app storage, the OS audio mixer or a microphone.
"""
from argparse import ArgumentParser
from functools import partial
from hashlib import sha256
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import shutil
from threading import Thread
from time import monotonic

from playwright.sync_api import sync_playwright

from web_family_smoke import BUILD, Handler, ROOT, TouchFamily

# just_audio creates detached elements. Register event listeners when play()
# is first called, passing through to the native method with identical results.
MONITOR = """
(() => {
  const original = HTMLMediaElement.prototype.play;
  const elements = [], log = [];
  const measure = (el, event) => ({
    event, id: elements.indexOf(el),
    ms: Math.round(performance.now()),
    volume: el.volume, duration: el.duration || 0, position: el.currentTime,
    active: !el.paused && !el.muted && !el.ended && el.volume > 0,
    ready: el.readyState, local: /^(data:audio|blob:)/.test(el.currentSrc),
    narration: el.currentSrc.startsWith('data:audio/ogg')
  });
  HTMLMediaElement.prototype.play = function(...args) {
    if (!elements.includes(this)) {
      elements.push(this);
      for (const ev of ['playing', 'pause', 'timeupdate', 'ended', 'error', 'volumechange']) {
        this.addEventListener(ev, () => log.push(measure(this, ev)));
      }
    }
    return Reflect.apply(original, this, args);
  };
  window.audioProbe = () => ({
    events: log, current: elements.map(el => measure(el, 'sample'))
  });
})();
"""


class SoundJourney(TouchFamily):
    def audio(self):
        return self.page.evaluate("window.audioProbe()")

    def record(self, name):
        self.info[name] = self.audio()
        self.check(name)

    def playing(self):
        return [m for m in self.audio()["current"] if m["active"] and m["duration"] > 47]

    def music(self, expected):
        self.page.wait_for_function(
            "on => window.audioProbe().current.filter(m => m.active && m.duration > 47).length"
            " === Number(on)", arg=expected, timeout=12000)
        before = self.playing()
        self.page.wait_for_timeout(750)
        after = self.playing()
        if expected:
            assert len(before) == len(after) == 1
            a, b = before[0], after[0]
            assert a["id"] == b["id"] and b["local"] and b["ready"] >= 3, b
            assert abs(b["volume"] - 0.16) < 0.001, b
            assert (b["position"] - a["position"]) % 48 > 0.20, (a, b)
        else:
            assert not before and not after

    def lesson(self, muted):
        self.tap("微课剧场")
        self.expect("松果加法秘密")
        self.music(False)
        self.tap("开始观看")
        self.expect("下一镜")
        self.tap("下一镜")
        self.page.wait_for_timeout(850)
        self.music(False)
        events = self.audio()["events"]
        # Short spoken words now overlap the duration range of button sounds.
        cues = [m for m in events if m["event"] == "playing"
                and not m["narration"] and 0 < m["duration"] < 2]
        if muted:
            assert not cues, cues
        else:
            assert len(cues) >= 2 and all(m["local"] for m in cues), cues
            assert any(m["event"] == "ended" and not m["narration"]
                       and 0.10 < m["position"] < 2 for m in events)
        self.record("muted-storyboard" if muted else "storyboard-sfx")
        self.tap("剧场")
        self.tap("地图")
        self.expect("微课剧场")
        self.music(not muted)

    def verify(self, report, loop):
        self.info = report["audio"] = {}
        self.page.add_init_script(MONITOR)
        self.start()
        self.music(False)
        self.record("waiting-for-gesture")
        self.click(80, 430)
        self.music(True)
        self.record("map-gesture")
        if loop:
            # Let the first cycle complete without seeking or mocking any clocks.
            self.page.wait_for_function("""() => {
              const times = window.audioProbe().events.filter(m =>
                m.event === 'timeupdate' && m.duration > 47);
              return times.some((e, i) => i && times[i - 1].position > 46 && e.position < 2);
            }""", timeout=60000)
            self.music(True)
            self.record("map-loop")
        self.lesson(muted=False)
        self.parent()
        self.music(False)
        self.record("parent-paused")
        self.expect("背景轻音乐")
        self.check("audio-settings")
        # Flutter exposes the three switches separately from their labels.
        switches = self.page.locator('[role=switch], [role=checkbox]')
        assert switches.count() >= 3, self.snapshot()[:1000]
        for i in range(3):
            switch = switches.nth(i)
            assert switch.get_attribute('aria-checked') == 'true', self.snapshot()[:1200]
            box = switch.bounding_box()
            assert box
            self.click(box['x'] + box['width'] / 2, box['y'] + box['height'] / 2)
            assert switch.get_attribute('aria-checked') == 'false'
        self.reveal("保存设置")
        self.tap("保存设置")
        self.swipe(up=False)
        self.expect("家长配置已保存")
        self.check("audio-muted")
        self.tap("返回冒险")
        self.expect("微课剧场")
        self.music(False)
        self.page.reload()
        self.ready("微课剧场")
        self.click(80, 430)
        self.music(False)
        self.record("muted-cold-start")
        self.lesson(muted=True)
        assert not any(m["event"] == 'playing' for m in self.audio()["events"])
        assert not self.failures


def main():
    parser = ArgumentParser()
    parser.add_argument("--out", type=Path, default=ROOT / "app/build/qa-web-sound")
    parser.add_argument("--quick", action="store_true", help="Skip waiting 48s for loop")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    start = monotonic()
    report = {"checks": [], "errors": [], "local_requests": 0, "external_requests": [],
              "viewports": {}, "loop": not args.quick,
              "web_js_sha256": sha256((BUILD / 'main.dart.js').read_bytes()).hexdigest()}
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(BUILD))) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        origin = f"http://127.0.0.1:{server.server_port}/"
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                executable_path=shutil.which("chromium"),
                args=["--enable-unsafe-swiftshader", "--disable-dev-shm-usage",
                      "--disable-background-networking",
                      "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"])
            report["browser"] = browser.version
            family = SoundJourney(browser, origin, args.out / "sound", report, (1280, 800))
            try:
                family.verify(report, loop=not args.quick)
            except Exception as error:
                report["errors"].append(str(error)[:480] or repr(error))
                family.page.screenshot(path=args.out / "failure.png")
                (args.out / "failure.txt").write_text(family.snapshot(), encoding="utf-8")
                report["failure_audio"] = family.audio()
                raise
            finally:
                report["seconds"] = round(monotonic() - start, 1)
                (args.out / "results.json").write_text(
                    json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
                browser.close()
                server.shutdown()


if __name__ == "__main__":
    main()
