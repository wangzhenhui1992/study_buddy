"""Upgrade a real 1.3.0 Web profile and play grade-three voice clips offline."""

from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
import shutil
from threading import Event

from playwright.sync_api import sync_playwright

from web_family_smoke import BUILD, ROOT, TouchFamily, grade_book
from web_grade_routing import (BOOK, LESSON, chapter, install, learn, load_app,
                               onboard, upgrade_site)
from web_voice_smoke import PROBE, clip_hash, status, watch


def mute_autoplay(family):
    family.parent()
    family.expect('低年级自动语音朗读')  # Label in 1.3.0, before the upgrade.
    switches = family.page.locator('[role=switch], [role=checkbox]')
    assert switches.count() >= 3
    switch = switches.nth(2)
    assert switch.get_attribute('aria-checked') == 'true'
    box = switch.bounding_box()
    family.click(box['x'] + box['width'] / 2, box['y'] + box['height'] / 2)
    assert switch.get_attribute('aria-checked') == 'false'
    family.reveal('保存设置')
    family.tap('保存设置')
    family.swipe(up=False)
    family.expect('家长配置已保存')
    family.tap('返回冒险')
    family.expect(BOOK)
    family.check('14-before-upgrade')


def verify(family, upgraded, report):
    page = family.page
    load_app(family, report['previous_js'])
    onboard(family, previous=False)
    install(family, grade_book(BUILD, 3), '02-old')
    learn(family)
    mute_autoplay(family)
    page.add_init_script(PROBE)
    upgraded.set()
    load_app(family, report['current_js'], reload=True, expected=BOOK)
    chapter(family, '15-kept-completion', completed=True)
    family.tap(LESSON)
    family.expect('下一镜')
    assert not status(family)['clips']
    scene = '灯塔上层有五串贝壳灯，每串六盏，下面另挂四盏。一共有几盏？'
    watch(family, clip_hash('zh-CN', 'normal', scene), '重听', finish=False)
    for _ in range(3):
        family.tap('下一镜')
    question = '算8＋3×7，先算哪一部分？'
    family.expect(question)
    result = status(family)
    assert len(result['clips']) == 1 and not result['clips'][0]['ended'], result
    digest = clip_hash('zh-CN', 'normal', question)
    watch(family, digest, '再听一次题目')
    watch(family, digest, '再听一次题目')
    family.check('16-grade-3-replay')
    family.reveal('伙伴提示')
    family.tap('伙伴提示')
    hint = '先看看有哪些运算符号。'
    family.expect(hint)
    family.reveal('朗读语音')
    assert len(status(family)['clips']) == 3
    watch(family, clip_hash('zh-CN', 'normal', hint), '朗读语音')
    family.check('17-grade-3-hint')
    result = status(family)
    assert len(result['clips']) == 4
    assert not result['queries'] and not result['tts'] and not result['problems']
    return result


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--previous', required=True, type=Path,
                        help='Path to the published 1.3.0 web directory')
    parser.add_argument('--out', type=Path, default=ROOT / 'app/build/qa-voice-upgrade')
    args = parser.parse_args()
    report = {'checks': [], 'errors': [], 'local_requests': 0, 'external_requests': [],
              'viewports': {}, 'passed': False}
    for key, folder, version in (('previous', args.previous, '1.3.0'),
                                 ('current', BUILD, '1.3.1')):
        report[key] = json.loads((folder / 'version.json').read_bytes())
        assert report[key]['version'] == version
        report[key + '_js'] = sha256((folder / 'main.dart.js').read_bytes()).hexdigest()
    assert grade_book(args.previous, 3) == grade_book(BUILD, 3)
    upgraded = Event()
    with upgrade_site(args.previous, BUILD, upgraded) as origin, sync_playwright() as pw:
        browser = pw.chromium.launch(
            executable_path=shutil.which('chromium'),
            args=['--enable-unsafe-swiftshader', '--disable-dev-shm-usage',
                  '--disable-background-networking',
                  '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1'])
        report['browser'] = browser.version
        family = TouchFamily(browser, origin, args.out, report, (1024, 600))
        try:
            report['audio'] = verify(family, upgraded, report)
            assert not report['errors'] and not report['external_requests']
            report['passed'] = True
            print('PASS same-origin upgrade, grade 3 progress, manual replay and hint')
        except Exception as error:
            report['errors'].append(str(error)[:520] or repr(error))
            report['last'] = family.page.evaluate('window.voiceProbe?.() || {}')
            family.page.screenshot(path=args.out / 'failure.png', timeout=45000)
            (args.out / 'failure.txt').write_text(family.snapshot(), encoding='utf-8')
            raise
        finally:
            (args.out / 'results.json').write_text(
                json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
            browser.close()


if __name__ == '__main__':
    main()
