"""Build offline A4 workbooks from the same verified lessons as Courses.html.

Requires Python 3.11+, Playwright, Chromium, PyMuPDF and a CJK font.
"""
from argparse import ArgumentParser
from collections import defaultdict
from hashlib import sha256
from html import escape
from pathlib import Path
from tempfile import TemporaryDirectory
import shutil

from playwright.sync_api import sync_playwright
import pymupdf

from assemble import PREFIX
from build_catalog import ROOT, SUBJECT, build, load_courses

STYLE = Path(__file__).with_name('workbook.css').read_text(encoding='utf-8')
LOGO = (ROOT / 'app/branding/starlight.svg').read_text(encoding='utf-8')


def folio(page, label, dest='cover', back='回到封面'):
    return (f'<div class="folio"><a href="#{dest}">{back}</a>'
            f'<span>{escape(label)}</span><b>{page:02d}</b></div>')


def counts(items):
    return f'{len(items)} 课　·　{sum(c["count"] for c in items)} 题'


def book_pages(items, practice):
    first = items[0]
    letter = '一二三四五'[first['grade'] - 1]
    name = f'{letter}年级' + ('上册' if first['semester'] == 's1' else '下册')
    title = f'学伴冒险 · {name}四科练习册'
    island, school = escape(first['island']), escape(first['school'])
    grouped = defaultdict(list)
    for course in items:
        grouped[course['subject_id']].append(course)
    assert set(grouped) == set(SUBJECT)
    sections, contents, lessons = [], [], []
    bookmarks = [[1, title, 1]]
    lesson_bookmarks = []
    for toc_no, (subject, label) in enumerate(SUBJECT.items(), 2):
        section = grouped[subject]
        link = 'toc-' + subject
        bookmarks.append([2, label + '目录', toc_no])
        sections.append(
            f'<a class="{subject}" href="#{link}"><b>{label}</b><span>{counts(section)}</span>'
            f'<em>第 {toc_no} 页</em></a>')
        entries = []
        for index, course in enumerate(section):
            n = 2 + len(SUBJECT) + len(lessons)
            if not index:
                lesson_bookmarks.append([1, label, n])
            lesson_bookmarks.append([2, course['title'], n])
            entries.append(
                f'<a href="#lesson-{n}"><div><b>{escape(course["title"])}</b><span>{n:02d}</span></div>'
                f'<small>{escape(course["goal"])}</small></a>')
            footer = folio(n, name + '　/　' + course['status'], link, '回到' + label + '目录')
            lessons.append(
                f'<article id="lesson-{n}" class="leaf practice {subject}">'
                + practice[course['unit_id']] + footer + '</article>')
        single = len(entries) <= 17
        layout = ' single' if single else ' dense' if len(entries) >= 31 else ''
        middle = len(entries) if single else (len(entries) + 1) // 2
        contents.append(f"""
            <section class="leaf toc {subject}" id="{link}">
            <div class="toc-title">
            <div><b>{name}　/　{island}</b><a href="#cover">回到封面</a></div>
            <div><h2>{label}目录</h2><b>{counts(section)}</b></div>
            <p>点课名进入练习。页码印在每课右下角，可按页选印。</p></div>
            <div class="toc-list{layout}"><div>{''.join(entries[:middle])}</div><div>{''.join(entries[middle:])}</div></div>
            {folio(toc_no, name + '　/　' + label)}
            </section>""")
    cover = f"""
    <section id="cover" class="leaf cover">
    <div class="brandline"><span>学伴冒险　/　星光群岛</span><span>家庭练习册　·　{island}</span></div>
    <div class="intro"><div><b>{name}</b><h1>四科练习册</h1><p>{counts(items)}　·　每课一页</p></div>{LOGO}</div>
    <h2>从这里选课<small>点学科看目录</small></h2><div class="subjects">{''.join(sections)}</div>
    <h2>先读四张卡，再用笔试一试</h2>
    <p>选择题圈出选项，分类题在横线上写字母。碰到朗读题，可以和家人一起读。
    做完后，在岛屿地图点「按单元找课」，搜同名课，进入挑战核对思路。</p>
    <div class="guide"><h2>对照自己手里的课本</h2><p>{school}</p></div>
    <div class="source">
    <strong>编写依据与许可</strong>
    <p>目录参考肖杨（xiaoyang111222）的 cn-math-taxonomy，版本 64a1614。
    按册整理教材主题，另编情境、练习和跨学科活动。册内引用的古诗文归原作者。
    用书名称参考上海市教委公开目录，知识点仍需对照学校实际进度。</p>
    <p>CC BY-NC 4.0　·　署名—非商业性使用 4.0 国际。仅供家庭学习和非商业教学。
    详细出处、改编说明和许可全文见同版课程资料包。</p></div>
    {folio(1, '应用 ' + PREFIX.removeprefix('StudyBuddy-') + '　/　课程 ' + first['version'], 'toc-math', '数学目录')}
    </section>"""
    return title, cover + ''.join(contents) + '<div id="paper">' + ''.join(lessons) + '</div>', bookmarks + lesson_bookmarks


def render(browser, target, items, styles, fragments):
    title, body, toc = book_pages(items, fragments)
    page = browser.new_page(viewport={'width': 794, 'height': 1123}, locale='zh-CN')
    page.context.set_offline(True)
    page.emulate_media(media='print')
    try:
        page.set_content(
            '<!doctype html><html lang="zh-CN"><meta charset="utf-8">'
            '<meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'unsafe-inline\'">'
            f'<title>{escape(title)}</title><style>{styles}\n{STYLE}</style><body>{body}</body></html>')
        page.evaluate('document.fonts.ready')
        # Pad short activities with writing space. A long task always has priority.
        page.evaluate("""() => {
            for (const page of document.querySelectorAll('.practice')) {
                const foot = page.querySelector('.folio');
                const room = foot.getBoundingClientRect().top - page.querySelector('.takeaway').getBoundingClientRect().bottom;
                if (room < 16) page.classList.add('long');
                if (room < 100) continue;
                const block = document.createElement('div');
                block.className = 'scratch';
                block.textContent = '我的草稿　·　可以画图、列式或写下想法';
                for (let i=0; i<Math.floor((room-55)/36); ++i) block.append(document.createElement('div'));
                page.insertBefore(block, foot);
            }
        }""")
        problems = page.evaluate("""() => Array.from(document.querySelectorAll('.leaf')).flatMap(leaf => {
            const foot = leaf.querySelector('.folio').getBoundingClientRect();
            const occupied = Array.from(leaf.children).filter(n => !n.classList.contains('folio'))
              .map(n => n.getBoundingClientRect().bottom);
            const room = foot.top - Math.max(...occupied);
            return room < 2 || leaf.scrollWidth > leaf.clientWidth ? [[leaf.id,room]] : [];
        })""")
        if problems:
            raise ValueError(f'{title} overflow: {problems}')
        raw = page.pdf(prefer_css_page_size=True, print_background=True, tagged=True)
    finally:
        page.close()
    with pymupdf.open(stream=raw, filetype='pdf') as pdf:
        assert len(pdf) == len(items) + 5, (title, len(pdf), len(items))
        pdf.set_toc(toc, collapse=1)
        pdf.set_metadata({'title': title, 'author': '学伴冒险', 'subject': '四科练习与学习卡 · 家庭非商业使用'})
        pdf.save(target, garbage=3, deflate=True, no_new_id=True)
    print(f'PASS {target.name} · {counts(items)} · {len(items) + 5} 页', flush=True)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--book', choices=[f'g{g}s{t}' for g in range(1, 6) for t in (1, 2)])
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    books = defaultdict(list)
    for item in load_courses():
        key = f'g{item["grade"]}{item["semester"]}'
        if not args.book or args.book == key:
            books[key].append(item)
    with TemporaryDirectory() as temp, sync_playwright() as runtime:
        build(Path(temp))
        catalog = (Path(temp) / 'Courses.html').read_text(encoding='utf-8')
        styles = catalog.split('<style>', 1)[1].split('</style>', 1)[0]
        browser = runtime.chromium.launch(executable_path=shutil.which('chromium'),
                                          args=['--disable-background-networking', '--disable-dev-shm-usage',
                                                '--host-resolver-rules=MAP * ~NOTFOUND'])
        source = browser.new_page()
        source.context.set_offline(True)
        source.set_content(catalog)
        fragments = source.evaluate("""() => Object.fromEntries(rows.map(row => {
            prepareLesson(row, row.querySelector('.lesson').textContent, row.cells[1].querySelector('span').textContent);
            return [row.dataset.unit, preview.innerHTML];
        }))""")
        source.close()
        digests = []
        for key, items in sorted(books.items()):
            target = args.out / f'{PREFIX}-{key}.pdf'
            render(browser, target, items, styles, fragments)
            digests.append(sha256(target.read_bytes()).hexdigest() + '  ' + target.name)
        browser.close()
    if not args.book:
        (args.out / 'SHA256SUMS.txt').write_text('\n'.join(digests) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
