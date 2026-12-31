"""Validate the same-origin upgrade from the unmodified M5 Web release.

The previous directory must contain index.html. Only the static directory
changes. The profile and all course data are entered via the public UI.
"""
from argparse import ArgumentParser
from hashlib import sha256
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import re
import shutil
from threading import Thread

from playwright.sync_api import sync_playwright

from web_family_smoke import TouchFamily
from web_offline_smoke import BUILD, Handler, ROOT


def prior_stage(family):
    family.start()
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


def chapter_upgrade(family, xp):
    family.page.reload()
    family.ready('按单元找课')
    family.expect(f'XP {xp}/')
    family.check('06-upgraded-app')
    family.parent()
    family.tap('内容包管理')
    family.tap('课程依据与许可')
    family.expect('肖杨')
    family.expect('Attribution-NonCommercial 4.0 International')
    family.check('07-source')
    family.tap('返回课程')
    for decision in ('取消', '确认切换'):
        family.tap('切换版本')
        family.expect('当前为 v1.0.0')
        family.expect('随应用提供的是 v1.1.0')
        if decision == '取消':
            family.check('07-before-upgrade')
        family.tap(decision)
    family.expect('v1.0.0 → v1.1.0', timeout=30000)
    family.check('08-upgraded-pack')
    family.tap('返回冒险')
    family.page.reload()
    family.ready('按单元找课')
    family.expect(f'XP {xp}/')
    family.tap('想挑战哪一科')
    family.tap('数学')
    family.reveal('排队上船', footer=120)
    family.expect('排队上船，已通关')
    family.check('09-retained-stage')
    family.tap('按单元找课')
    family.expect('认识图形')
    family.tap('2 认识图形')
    family.expect('松果瞭望塔')
    family.expect('沪教目录参考')
    family.check('10-chapter')
    family.tap('松果瞭望塔，微课')
    family.expect('下一镜')
    family.check('11-new-lesson')
    for _ in range(3):
        family.tap('下一镜')
    family.expect('哪个最适合放在塔底')
    family.check('12-new-question')
    family.tap('大方盒')
    family.tap('看完啦')
    family.expect('经验 +20')
    family.check('13-new-reward')
    family.tap('回地图')
    family.page.reload()
    family.ready('按单元找课')
    family.expect(f'XP {xp + 20}/')
    family.tap('按单元找课')
    family.tap('2 认识图形')
    family.expect('松果瞭望塔，微课，已完成')
    family.check('14-new-history')
    assert not family.failures, family.failures


def main():
    parser = ArgumentParser()
    parser.add_argument('--previous', required=True, type=Path)
    parser.add_argument('--current', type=Path, default=BUILD)
    parser.add_argument('--out', type=Path, default=ROOT / 'app/build/qa-upgrade')
    parser.add_argument('--previous-only', action='store_true')
    args = parser.parse_args()
    previous = args.previous.resolve()
    current = args.current.resolve()
    assert json.loads((previous / 'version.json').read_bytes())['version'] == '1.1.0'
    if not args.previous_only:
        assert json.loads((current / 'version.json').read_bytes())['version'] in ('1.2.0', '1.2.1')
    serve = previous
    report = {
        'checks': [], 'errors': [], 'local_requests': 0, 'external_requests': [], 'viewports': {},
        'previous_js': sha256((previous / 'main.dart.js').read_bytes()).hexdigest(),
        'current_js': sha256((current / 'main.dart.js').read_bytes()).hexdigest(),
    }

    def serve_files(*args):
        return Handler(*args, directory=str(serve))

    with ThreadingHTTPServer(('127.0.0.1', 0), serve_files) as server, sync_playwright() as pw:
        Thread(target=server.serve_forever, daemon=True).start()
        origin = f'http://127.0.0.1:{server.server_port}/'
        browser = pw.chromium.launch(executable_path=shutil.which('chromium'), args=[
            '--enable-unsafe-swiftshader', '--disable-dev-shm-usage', '--disable-background-networking',
            '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1'])
        report['browser'] = browser.version
        family = TouchFamily(browser, origin, args.out / 'upgrade', report, (1280, 800))
        try:
            report['prior_xp'] = prior_stage(family)
            if not args.previous_only:
                serve = current
                chapter_upgrade(family, report['prior_xp'])
                report['final_xp'] = report['prior_xp'] + 20
            report['passed'] = True
        except Exception:
            family.page.screenshot(path=args.out / 'failure.png')
            (args.out / 'failure.txt').write_text(family.snapshot(), encoding='utf-8')
            raise
        finally:
            browser.close()
            server.shutdown()
            (args.out / 'results.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print('PASS prior course' if args.previous_only else 'PASS previous reward, upgrade, new lesson and reload')


if __name__ == '__main__':
    main()
