"""Exercise a package built by scripts/release/assemble.py on loopback."""
from argparse import ArgumentParser
import csv
from collections import Counter
from hashlib import file_digest, sha256
from http.client import HTTPConnection
from io import BytesIO
import json
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from playwright.sync_api import sync_playwright

from web_offline_smoke import Family, ROOT, packaged_web
from check_worksheets import check_printing, extract_sheets, verify_paper


def check_every_card(page, lessons):
    """Check the published table and every navigable prerequisite with no server."""
    page.context.set_offline(True)
    page.set_viewport_size({'width': 1280, 'height': 800})
    references = {r['图谱参考编号']: r for r in lessons if r['图谱参考编号']}
    links = unlinked = 0
    visible = page.locator('tbody tr:not([hidden])')
    related = page.locator('#related button')
    for index, row in enumerate(lessons, 1):
        unit = row['稳定单元编号']
        ref = row['图谱参考编号']
        query = ref or unit
        page.fill('#search', query)
        assert visible.count() == 1, query
        assert page.inner_text('#count') == f"1 课 · {row['题数']} 题", query
        visible.locator('.lesson').click()
        assert page.inner_text('#activity') == row['活动'], query
        assert row['知识目标'] in page.inner_text('#goal'), query
        assert (row['参考单元'] or '原创拓展') in page.inner_text('#route'), query
        assert page.inner_text('#identity') == ' · '.join(filter(None, (ref, unit))), query
        assert page.inner_text('#edition') == row['上海用书范围'], query
        assert page.locator('#preview .card').count() == 4, query
        assert page.locator('#preview .prompt').count() == int(row['题数']), query
        expected = [i for key in ('直接先修编号', '建议先修编号') for i in row[key].split('、') if i]
        destinations = [i for i in expected if i in references]
        absent = [i for i in expected if i not in references]
        assert related.count() == len(destinations), query
        if absent:
            notice = page.inner_text('#related')
            assert all(i in notice for i in absent), query
            unlinked += len(absent)
        for position, target in enumerate(destinations):
            title = references[target]['活动']
            button = related.nth(position)
            assert title in button.inner_text(), (query, target)
            button.click()
            assert page.inner_text('#activity') == title, (query, target)
            assert target in page.inner_text('#identity'), (query, target)
            page.click('#back')
            assert unit in page.inner_text('#identity') and not page.is_visible('#back'), query
            links += 1
        page.click('#done')
        assert page.input_value('#search') == query and not page.is_visible('#info'), query
        if index % 50 == 0:
            print(f'Checked {index}/{len(lessons)} offline catalog cards', flush=True)
    page.click('#clear')
    assert visible.count() == len(lessons)
    assert (links, unlinked) == (415, 288)
    return dict(cards=len(lessons), references=len(references),
                linked_prerequisites=links, listed_only=unlinked)


def catalog(browser, origin, out, lessons, questions, *, every_card=False):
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
    assert rows.count() == len(lessons)
    assert page.locator('#count').inner_text() == f'{len(lessons)} 课 · {questions} 题'
    page.screenshot(path=out / 'catalog.png')
    for key, expected in [('hujiao', 171), ('theme', 46), ('legacy', 24), ('field', 120), ('original', 125)]:
        page.select_option('#kind', key)
        assert rows.count() == expected
    page.click('#clear')
    page.fill('#search', 'Cnm_P022')
    assert rows.count() == 1 and '米粒的行李箱' in rows.first.inner_text()
    page.fill('#search', 'cnm_p254')
    assert rows.count() == 1
    rows.first.locator('.lesson').click()
    assert page.locator('#activity').inner_text() == '松果瞭望塔'
    assert '2 认识图形' in page.locator('#route').inner_text()
    page.locator('#related button', has_text='会滚的小包裹').click()
    assert 'cnm_p014' in page.locator('#identity').inner_text()
    assert page.locator('#activity').inner_text() == '会滚的小包裹'
    page.click('#back')
    assert page.locator('#activity').inner_text() == '松果瞭望塔'
    page.screenshot(path=out / 'prerequisite.png')
    page.keyboard.press('Escape')
    assert page.locator('#info').is_hidden()
    assert page.locator('#search').input_value() == 'cnm_p254' and rows.count() == 1
    page.click('#clear')
    page.select_option('#grade','3')
    page.select_option('#term','s1')
    page.select_option('#subject','english')
    assert page.locator('#chapter option').count() == 12
    page.select_option('#kind', 'theme')
    assert page.locator('#chapter option').count() == 7
    page.select_option('#chapter','Unit 2 Proud of you, proud of myself')
    assert rows.count() == 4
    page.screenshot(path=out / 'english-unit.png')
    page.select_option('#grade','5')
    assert page.locator('#chapter').input_value() == ''
    page.select_option('#kind','theme')
    assert rows.count() == 0 and page.locator('#chapter').is_disabled()
    page.click('#clear')
    page.select_option('#grade', '5')
    page.select_option('#term', 's2')
    page.select_option('#subject', 'literacy')
    assert rows.count() == sum(row['分册']=='5 年级下册' and row['学科']=='综合素养' for row in lessons)
    page.fill('#search', '上海时光长廊')
    assert rows.count() == 1 and '上海时光长廊' in rows.first.inner_text()
    page.screenshot(path=out / 'filtered.png')
    page.fill('#search', '---')
    assert rows.count() == 0 and '没有匹配' in page.locator('#count').inner_text()
    page.click('#clear')
    assert rows.count() == len(lessons)
    for width in (1024, 390):
        page.set_viewport_size({'width': width, 'height': 710})
        assert page.evaluate('document.documentElement.scrollWidth') <= width
        page.screenshot(path=out / f'catalog-{width}.png')
        page.fill('#search', 'cnm_p254')
        rows.first.locator('.lesson').click()
        assert page.locator('#info').evaluate('el => el.scrollWidth <= el.clientWidth')
        assert page.locator('#related button').count() == 1
        page.screenshot(path=out / f'prerequisite-{width}.png')
        page.click('#done')
        page.click('#clear')
        assert rows.count() == len(lessons)
    check_printing(page, out)
    summary = check_every_card(page, lessons) if every_card else None
    assert not errors, errors
    page.close()
    return summary


def verify_courses(packs, app, lessons):
    index = json.loads(packs.read('Grades/catalog.json'))['packs']
    assert len(index) == 5
    by_id = {row['稳定单元编号']:row for row in lessons}
    assert len(by_id) == len(lessons) == sum(book['units'] for book in index)
    questions = sum(int(row['题数']) for row in lessons)
    assert questions == sum(book['questions'] for book in index)
    assert (len(lessons), questions) == (732, 3349)
    sheets = extract_sheets(packs.read('Courses.html'))
    assert len(sheets['lessons']) == len(lessons) and len(sheets['notes']) == 10
    previous = json.loads((ROOT / 'content/extensions/progress-v1.1.json').read_bytes())
    refs = set()
    types = Counter(row['核对状态'] for row in lessons)
    assert types == {
        '沪教数学目录参考': 171, '数学旧版过渡': 24, '沪教英语主题参考': 46,
        '统编语文单元参考': 102, '教科版科学主题': 43, '统编道德与法治主题': 47,
        '人教英语主题': 54, '原创拓展': 125, '课外探索': 120,
    }
    counts = list(csv.DictReader(packs.read('Coverage.csv').decode('utf-8-sig').splitlines()))
    groups = {(row['分册'], row['学科'], row['核对状态']) for row in lessons}
    assert len(groups) == len(counts)
    for row in counts:
        key = row['分册'], row['学科'], row['参考类别']
        groups.remove(key)
        same = [r for r in lessons if (r['分册'], r['学科'], r['核对状态']) == key]
        assert len(same) == int(row['活动数'])
        assert sum(int(r['题数']) for r in same) == int(row['题数'])
        assert len({r['图谱参考编号'] for r in same} - {''}) == int(row['图谱编号数'])
        assert len({r['参考单元'] for r in same} - {''}) == int(row['有练习的单元数'])
    assert not groups
    for book in index:
        raw = packs.read('Grades/' + book['file'])
        assert book['version'] == '1.2.0'
        assert len(book['school_notes']) == 2
        assert sha256(raw).hexdigest() == book['sha256']
        assert raw == app.read('web/assets/assets/grade_library/' + book['file'])
        with ZipFile(BytesIO(raw)) as sbp:
            units = json.loads(sbp.read('curriculum.json'))['units']
            stages = json.loads(sbp.read('dungeons/voyage.json'))['dungeons']
            prompts = {q['question_id']:q for q in json.loads(sbp.read('questions/voyage.json'))['questions']}
            materials = {m['material_id']:m for m in json.loads(sbp.read('materials/voyage.json'))['materials']}
            by_unit = {d['unit_id']:d for d in stages}
            assert len(units) == len(by_unit) == book['units']
            for unit in units:
                key = unit['unit_id']
                row = by_id.pop(key)
                assert (row['本次新增'] == '是') == (key not in previous[book['pack_id']]['lessons'])
                note = book['school_notes'][0 if unit['semester'] == 's1' else 1]
                assert row['上海用书范围'] == sheets['notes'][row['分册']] == note
                verify_paper(sheets['lessons'].pop(key), by_unit[key], materials, prompts)
                assert row['知识目标'] == unit['title']
                assert row['活动'] == by_unit[key]['title']
                assert row['编写依据'] == unit['textbook_chapter_ref']
                assert int(row['题数']) == len(by_unit[key]['challenge_source']['question_ids'])
                if row['图谱参考编号']:
                    ref, = unit['knowledge_points'][0]['external_refs']
                    assert ref['ref_id'] == row['图谱参考编号'] and ref['ref_id'] not in refs
                    assert row['图谱提交'].startswith('64a1614') and row['图谱知识点'] in ref['note']
                    refs.add(ref['ref_id'])
                else:
                    kind = '课外探索' if row['编写依据'].startswith('课外探索 · ') else '原创拓展'
                    assert row['核对状态'] == kind and not unit['knowledge_points'][0]['external_refs']
    assert not by_id and not sheets['lessons']
    assert sum(ref.startswith('cnm_') for ref in refs) == 195
    assert len(refs) == 487
    assert refs == set(json.loads((ROOT / 'content/extensions/references.json').read_bytes()))
    return questions


def main():
    parser = ArgumentParser()
    parser.add_argument('package', type=Path)
    parser.add_argument('--all-cards', action='store_true',
                        help='Open every activity and follow every local prerequisite offline')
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
    web, = directory.glob('*-web.zip')
    courses, = directory.glob('*-courses.zip')
    with TemporaryDirectory() as temp, ZipFile(web) as app, ZipFile(courses) as packs:
        assert app.testzip() is None and packs.testzip() is None
        questions = verify_courses(packs, app, lessons)
        for name in ['Coverage.csv','Textbook-review.csv','Textbook-guide.md','SHANGHAI_SCHOOL_BOOKS.md']:
            assert app.read(name) == packs.read(name) == (directory / name).read_bytes()
        assert b'](Textbook-guide.md)' in app.read('SHANGHAI_SCHOOL_BOOKS.md')
        assert b'](SHANGHAI_SCHOOL_BOOKS.md)' in app.read('Textbook-guide.md')
        for name in ['Notices/Taxonomy.json','Notices/CC-BY-NC-4.0.txt']:
            assert app.read(name) == packs.read(name)
        assert app.read('web/assets/assets/licenses/CC-BY-NC-4.0.txt') == packs.read('Notices/CC-BY-NC-4.0.txt')
        assert app.read('web/assets/assets/licenses/VOICE.txt') == app.read('Notices/VOICE.txt')
        expected = {f'web/assets/assets/voice/{part.name}': part
                    for part in (ROOT / 'app/assets/voice').glob('*.bin')}
        assert len(expected) == 257
        assert set(expected) == {n for n in app.namelist() if n.startswith('web/assets/assets/voice/')}
        for name, source in expected.items():
            assert app.read(name) == source.read_bytes(), name
        for path in ('', 'chromium/', 'webparagraph/'):
            assert app.read(f'web/canvaskit/{path}canvaskit.wasm').startswith(b'\x00asm')
        assert app.read('Courses.html') == packs.read('Courses.html') == (directory / 'Courses.html').read_bytes()
        assert app.read('web/Courses.html') == app.read('Courses.html')
        assert app.read('Samples/sh-2026-g1s1-cinema.sbp') == packs.read('Web/sh-2026-g1s1-cinema.sbp')
        assert len([entry for entry in packs.namelist() if entry.endswith('.sbp')]) == 7
        assert app.read('start_web.py') == (ROOT / 'scripts/release/start_web.py').read_bytes()
        app.extractall(temp)
        with packaged_web(temp) as url:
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
                details = catalog(browser, url, out, lessons, questions, every_card=args.all_cards)
                family = Family(browser, url, out)
                family.start()
                family.page.reload()
                family.ready('微课剧场')
                family.check('04-cold-start')
                assert not family.failures, family.failures
                result = dict(browser=browser.version, checks=family.checks, errors=family.failures,
                              lessons=len(lessons), questions=questions, source='extracted Web package')
                if details is not None:
                    result['offline_catalog'] = details
                    print('PASS offline catalog', details)
                (out / 'results.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
                browser.close()
    print('PASS delivery files, offline catalog, local launcher, onboarding and restart')


if __name__ == '__main__':
    main()
