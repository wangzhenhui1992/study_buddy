"""Exercise a package built by scripts/release/assemble.py on loopback."""
from argparse import ArgumentParser
import csv
from hashlib import file_digest
from http.client import HTTPConnection
import json
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from playwright.sync_api import sync_playwright

from web_offline_smoke import Family, ROOT


def catalog(browser, origin, out):
    page = browser.new_page(viewport={'width': 1280, 'height': 800}, locale='zh-CN')
    errors = []
    page.on('pageerror', lambda e: errors.append(str(e)))
    url = origin + 'Courses.html'

    def document_only(route):
        if route.request.url != url:
            errors.append(route.request.url)
            route.abort()
        else:
            route.continue_()

    page.route('**/*', document_only)
    assert page.goto(url).ok
    rows = page.locator('tbody tr:visible')
    assert rows.count() == 154
    assert page.locator('#count').inner_text() == '154 课 · 720 题'
    page.screenshot(path=out / 'catalog.png')
    page.select_option('#grade', '5')
    page.select_option('#term', 's2')
    page.select_option('#subject', 'literacy')
    assert rows.count() == 3
    page.fill('#search', '时光')
    assert rows.count() == 1 and '上海时光长廊' in rows.first.inner_text()
    page.screenshot(path=out / 'filtered.png')
    page.fill('#search', '---')
    assert rows.count() == 0 and '没有匹配' in page.locator('#count').inner_text()
    page.click('#clear')
    assert rows.count() == 154
    for width in (1024, 390):
        page.set_viewport_size({'width': width, 'height': 710})
        assert page.evaluate('document.documentElement.scrollWidth') <= width
        page.screenshot(path=out / f'catalog-{width}.png')
    assert not errors, errors
    page.close()


def main():
    parser = ArgumentParser()
    parser.add_argument('package', type=Path)
    parser.add_argument('--out', type=Path, default=ROOT / 'app/build/qa-delivery')
    args = parser.parse_args()
    directory, out = args.package.resolve(), args.out
    out.mkdir(exist_ok=True, parents=True)
    for line in (directory / 'SHA256SUMS.txt').read_text(encoding='utf-8').splitlines():
        expected, file = line.split('  ', 1)
        assert Path(file).name == file
        with (directory / file).open('rb') as data:
            assert file_digest(data, 'sha256').hexdigest() == expected
    with (directory / 'Textbook-review.csv').open(encoding='utf-8-sig', newline='') as f:
        lessons = list(csv.DictReader(f))
        assert len({lesson['稳定单元编号'] for lesson in lessons}) == len(lessons) == 154
        assert sum(int(lesson['题数']) for lesson in lessons) == 720
        assert sum(bool(lesson['图谱参考编号']) for lesson in lessons) == 70
        assert all(lesson['核对状态'] == '待复核' for lesson in lessons)
    web, = directory.glob('*-web.zip')
    courses, = directory.glob('*-courses.zip')
    with TemporaryDirectory() as temp, ZipFile(web) as app, ZipFile(courses) as packs:
        assert app.testzip() is None and packs.testzip() is None
        assert app.read('Courses.html') == packs.read('Courses.html') == (directory / 'Courses.html').read_bytes()
        assert app.read('web/Courses.html') == app.read('Courses.html')
        assert app.read('Samples/sh-2026-g1s1-cinema.sbp') == packs.read('Web/sh-2026-g1s1-cinema.sbp')
        assert len([entry for entry in packs.namelist() if entry.endswith('.sbp')]) == 7
        assert app.read('start_web.py') == (ROOT / 'scripts/release/start_web.py').read_bytes()
        app.extractall(temp)
        server = subprocess.Popen([sys.executable, '-Bu', 'start_web.py'], cwd=temp,
                                  stdout=subprocess.PIPE, text=True, encoding='utf-8')
        try:
            url = 'http://127.0.0.1:18438/'
            assert url in server.stdout.readline()
            client = HTTPConnection('127.0.0.1', 18438, timeout=5)
            client.request('GET', '/', headers={'Host': 'invalid'})
            assert client.getresponse().status == 403
            client.close()
            with sync_playwright() as runtime:
                browser = runtime.chromium.launch(
                    executable_path=shutil.which('chromium'),
                    args=['--enable-unsafe-swiftshader', '--disable-dev-shm-usage',
                          '--disable-background-networking',
                          '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1'])
                catalog(browser, url, out)
                family = Family(browser, url, out)
                family.start()
                family.page.reload()
                family.ready('微课剧场')
                family.check('04-cold-start')
                assert not family.failures, family.failures
                result = dict(browser=browser.version, checks=family.checks, errors=family.failures,
                              lessons=len(lessons), questions=720, source='extracted Web package')
                (out / 'results.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
                browser.close()
        finally:
            server.terminate()
            server.wait(timeout=8)
    print('PASS delivery files, offline catalog, local launcher, onboarding and restart')


if __name__ == '__main__':
    main()
