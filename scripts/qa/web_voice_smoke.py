"""Check offline touch playback in Chromium, with no speech engine or microphone.

Compare audio entering the browser player with the exact bytes shipped in the
Web build. Capture its decoded output level and exercise a broken index using a
second, disposable profile. No app hooks, private storage or external requests.
"""
from argparse import ArgumentParser
from functools import partial
from hashlib import sha256
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import shutil
import struct
from threading import Thread

from playwright.sync_api import sync_playwright

from web_family_smoke import BUILD, Handler, ROOT, TouchFamily

VOICE = BUILD / 'assets/assets/voice'
SAMPLES = {
    '中文': ('zh-CN', 'slow', '你好！我们一起读故事吧。'),
    '英语': ('en-US', 'slow', 'Hello! Let us read a story together.'),
}

# Only the read-aloud element is observed. captureStream() is a second consumer
# of its local output. No microphone, replacement player or mock media clock.
PROBE = r"""
(() => {
  const log = {clips: [], tts: 0, queries: 0, problems: []};
  if (window.speechSynthesis) {
    window.speechSynthesis.getVoices = () => { log.queries++; return [] };
    window.speechSynthesis.speak = () => { log.tts++; throw Error("No local voice") };
  }
  let ctx;
  const activate = () => {
    if (!ctx) ctx = new AudioContext();
    if (ctx.state === "suspended") ctx.resume();
  };
  window.addEventListener("pointerup", activate, true);
  const play = HTMLMediaElement.prototype.play;
  const seen = new WeakSet();
  function playing() {
    const el = this, src = el.currentSrc;
    if (!src.startsWith("data:audio/ogg")) return;
    const clip = {duration: el.duration, position: el.currentTime,
      ended: false, paused: false, maxRms: 0, volume: el.volume, muted: el.muted};
    log.clips.push(clip);
    const data = Uint8Array.from(atob(src.split(",")[1]), ch => ch.charCodeAt(0));
    crypto.subtle.digest("SHA-256", data).then(hash => {
      clip.sha256 = Array.from(new Uint8Array(hash), b => b.toString(16).padStart(2, "0")).join("");
    });
    const sample = () => { clip.position = Math.max(clip.position, el.currentTime) };
    const end = () => { clip.ended = true; sample() };
    const pause = () => { clip.paused = true; sample() };
    el.addEventListener("timeupdate", sample);
    el.addEventListener("ended", end);
    el.addEventListener("pause", pause);
    let analyser, source, stream, timer;
    function cleanup() {
      clearInterval(timer);
      el.removeEventListener("timeupdate", sample);
      el.removeEventListener("ended", end);
      el.removeEventListener("pause", pause);
      source?.disconnect();
      stream?.getTracks().forEach(t => t.stop());
    }
    el.addEventListener("emptied", cleanup, {once: true});
    try {
      stream = el.captureStream();
      source = ctx.createMediaStreamSource(stream);
      analyser = ctx.createAnalyser();
      source.connect(analyser);
      const window = new Float32Array(analyser.fftSize);
      timer = setInterval(() => {
        if (el.currentSrc !== src) { cleanup(); return; }
        analyser.getFloatTimeDomainData(window);
        clip.maxRms = Math.max(clip.maxRms,
          Math.sqrt(window.reduce((s, x) => s + x * x, 0) / window.length));
        if (el.ended) { end(); cleanup(); }
      }, 40);
    } catch(e) { log.problems.push(e.toString()) }
  }
  HTMLMediaElement.prototype.play = function(...args) {
    if (!seen.has(this)) {
      seen.add(this);
      this.addEventListener("playing", playing);
    }
    return Reflect.apply(play, this, args);
  };
  window.voiceProbe = () => log;
})();
"""


def clip_hash(locale, speed, text):
    key = sha256('\n'.join((locale, speed, text)).encode()).digest()
    index = (VOICE / 'index.bin').read_bytes()
    for script, part, start, length, fingerprint in struct.iter_unpack('<32sIII16s', index[40:]):
        if key == script:
            data = (VOICE / f'{part:02x}.bin').read_bytes()[start:start + length]
            assert sha256(data).digest()[:16] == fingerprint
            return sha256(data).hexdigest()
    raise ValueError('No clip for ' + text)


def status(family):
    return family.page.evaluate('window.voiceProbe()')


def watch(family, digest, button, *, finish=True):
    last = len(status(family)['clips'])
    family.tap(button)
    page = family.page
    page.wait_for_function('n => window.voiceProbe().clips.length > n', arg=last, timeout=20000)
    page.wait_for_function('n => !!window.voiceProbe().clips[n].sha256', arg=last)
    if finish:
        page.wait_for_function('n => window.voiceProbe().clips[n].ended', arg=last, timeout=30000)
    clip = status(family)['clips'][last]
    assert clip['sha256'] == digest and clip['volume'] > 0 and not clip['muted'], clip
    if finish:
        assert clip['duration'] > .3 and clip['position'] > .85 * clip['duration'], clip
        assert clip['maxRms'] > .008, clip
    return last


def run(family, broken):
    page = family.page
    page.add_init_script(PROBE)
    if broken:
        page.route('**/assets/assets/voice/index.bin',
                   lambda route: route.fulfill(body=b'broken', content_type='application/octet-stream'))
    family.start()
    family.parent()
    family.expect('声音与朗读')
    family.reveal('试听中文')
    family.check('parent-audio')
    if broken:
        family.tap('试听中文')
        family.expect('中文试听未能播放')
        family.check('unavailable-at-home')
    else:
        digests = {label: clip_hash(*spec) for label, spec in SAMPLES.items()}
        for label, digest in digests.items():
            watch(family, digest, '试听' + label)
            family.expect(label + ' · 内置语音播放完成')
            family.check('chinese' if label == '中文' else 'english')
        interrupted = watch(family, digests['中文'], '试听中文', finish=False)
        watch(family, digests['英语'], '试听英语')
        family.expect('英语 · 内置语音播放完成')
        assert not status(family)['clips'][interrupted]['ended']
        watch(family, digests['英语'], '试听英语', finish=False)
        family.tap('停止英语')
        family.expect('已停止试听')
        family.check('stopped')
    family.tap('返回冒险')
    family.expect('森林数字桥')
    family.tap('森林数字桥')
    family.expect('点亮森林数字桥')
    if broken:
        family.tap('听一遍')
        family.expect('这次没能朗读')
        family.check('unavailable-while-reading')
        assert not status(family)['clips']
    else:
        story = json.loads((BUILD / 'assets/assets/packs/sh-2026-g1s1-starter/stories'
                            / 'g1s1-starter-stories.json').read_bytes())
        scene = next(s for s in story['stories'] if s['story_id'] == 'sty.g1s1.forest_bridge_pre')
        cue = next(n for n in scene['nodes'] if n['node_id'] == scene['entry_node_id'])['voice_script']
        watch(family, clip_hash(cue['locale'], cue['speed'], cue['text']), '听一遍', finish=False)
        family.check('replay-story')
    family.tap('米粒陪我慢慢算')
    family.expect('完成故事')
    family.check('navigation')
    result = status(family)
    assert result['tts'] == 0 and not result['problems'], result
    if broken:
        assert result['queries'] > 0
    else:
        assert result['queries'] == 0
    return result


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'app/build/qa-web-voice')
    args = parser.parse_args()
    report = {'checks': [], 'errors': [], 'local_requests': 0, 'external_requests': [],
              'viewports': {}, 'main_js': sha256((BUILD / 'main.dart.js').read_bytes()).hexdigest()}
    with ThreadingHTTPServer(('127.0.0.1', 0), partial(Handler, directory=str(BUILD))) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        origin = f'http://127.0.0.1:{server.server_port}/'
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                executable_path=shutil.which('chromium'),
                args=['--enable-unsafe-swiftshader', '--disable-dev-shm-usage',
                      '--disable-background-networking',
                      '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1'])
            report['browser'] = browser.version
            try:
                for case in ('local', 'broken'):
                    family = TouchFamily(browser, origin, args.out / case, report, (1024, 600))
                    report[case] = run(family, case == 'broken')
                    family.context.close()
                assert not report['errors'] and not report['external_requests']
                print('PASS offline output, replay, interruption and failure feedback')
            except Exception as error:
                report['errors'].append(str(error)[:500] or repr(error))
                report['last'] = status(family)
                family.page.screenshot(path=args.out / 'failure.png', timeout=45000)
                (args.out / 'failure.txt').write_text(family.snapshot(), encoding='utf-8')
                raise
            finally:
                (args.out / 'results.json').write_text(
                    json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
                browser.close()
                server.shutdown()


if __name__ == '__main__':
    main()
