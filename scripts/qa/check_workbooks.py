"""Verify workbook layout, questions, in-document links, bookmarks and attribution."""
from argparse import ArgumentParser
from collections import Counter
from hashlib import sha256
from pathlib import Path
import re
import sys
import unicodedata

import pymupdf

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'release'))
from assemble import PREFIX
from build_catalog import ROOT, SUBJECT, load_courses


def normalized(text):
    return re.sub(r'\s+', '', unicodedata.normalize('NFKC', text))


def check(file, items):
    ordered = [item for subject in SUBJECT for item in items if item['subject_id'] == subject]
    starts = {subject: i for i, subject in enumerate(SUBJECT, 1)}
    counts = Counter(row['subject_id'] for row in ordered)
    pages = len(items) + 5
    with pymupdf.open(file) as doc:
        assert len(doc) == pages and not doc.is_encrypted and doc.embfile_count() == 0, file
        toc = doc.get_toc()
        assert len(toc) == len(items) + 9
        assert [r[1:] for r in toc[5:] if r[0] == 2] == [
            [item['title'], i] for i, item in enumerate(ordered, 6)]
        for index, page in enumerate(doc):
            assert abs(page.rect.width - 595) < 2 and abs(page.rect.height - 842) < 2
            assert not list(page.widgets() or [])
            links = page.get_links()
            for link in links:
                assert link['kind'] in (pymupdf.LINK_GOTO, pymupdf.LINK_NAMED), (file, index, link)
                assert 0 <= link.get('page', -1) < pages, (file, index, link)
                if link['kind'] == pymupdf.LINK_NAMED:
                    assert re.fullmatch(r'cover|toc-[a-z]+|lesson-[0-9]+', link['nameddest']), link
                    assert doc.xref_get_key(link['xref'], 'Dest')[1] == '/' + link['nameddest']
            targets = {link['page'] for link in links}
            text = normalized(page.get_text())
            assert '\ufffd' not in text, (file, index)
            if index == 0:
                assert targets == set(starts.values())
                for attribution in ['肖杨', 'cn-math-taxonomy', '64a1614', 'CC BY-NC 4.0', items[0]['school']]:
                    assert normalized(attribution) in text, (file, attribution)
            elif index <= 4:
                section = list(SUBJECT)[index - 1]
                lessons = [(n, item) for n, item in enumerate(ordered, 5) if item['subject_id'] == section]
                assert targets == {0} | {n for n, _ in lessons}, (file, section, targets)
                assert len(lessons) == counts[section] > 0
                for n, item in lessons:
                    assert normalized(item['title']) in text and normalized(item['goal']) in text, (file, n)
            else:
                row = ordered[index - 5]
                key = row['unit_id']
                assert targets == {starts[row['subject_id']]}, (key, targets)
                assert normalized(row['title']) in text and normalized(row['goal']) in text, key
                for heading, content, _ in row['paper']['cards']:
                    assert normalized(heading) in text and normalized(content) in text, (key, content)
                for exercise in row['paper']['exercises']:
                    fields = [exercise['text'], exercise['pinyin'], exercise.get('template', ''), exercise.get('read', '')]
                    for field in ('groups', 'left', 'right', 'items'):
                        fields.extend(exercise.get(field, []))
                    for question, choices in exercise.get('steps', []):
                        fields.extend([question, *choices])
                    for field in fields:
                        assert normalized(field) in text, (key, field)
    print(f'PASS {file.name} · {pages} pages · {len(items)} lessons', flush=True)


def check_family_guide(lessons):
    """Match the family handout to the actual lesson order verified in each PDF."""
    guide = (ROOT / 'docs/FAMILY_PRACTICE.md').read_text(encoding='utf-8')
    books = {}
    choices = {}
    for row in (line for line in guide.splitlines() if line.startswith('| [')):
        link, *cells = (part.strip() for part in row.strip('|').split('|'))
        name, url = re.fullmatch(r'\[([一二三四五]年级[上下]册)\]\(([^)]+)\)', link).groups()
        grade = '一二三四五'.index(name[0]) + 1
        term = 1 if '上册' in name else 2
        assert url.endswith(f'/{PREFIX}-g{grade}s{term}.pdf') and name not in books, name
        ordered = [r for subject in SUBJECT for r in lessons if r['subject_id'] == subject
                   and r['grade'] == grade and r['semester'] == f's{term}']
        books[name] = dict(enumerate(ordered, 6))
        for subject, cell in zip(SUBJECT, cells, strict=True):
            title, number = re.fullmatch(r'(.+)（(\d+)）', cell).groups()
            course = books[name][int(number)]
            assert (course['subject_id'], course['title']) == (subject, title), (name, cell)
            choices[name, number] = course
    assert len(books) == 10 and len(choices) == 40
    for name, section in re.findall(r'^## (三年级[上下]册)(.*?)(?=^## |\Z)', guide, re.M | re.S):
        for number, title in re.findall(r'第 (\d+) 页「([^」]+)」', section):
            course = books[name][int(number)]
            assert course['title'] == title, (name, number, title)
            choices[name, number] = course
    assert len(choices) == 44
    assert all(r['added'] == '是' and r['count'] == 5 for r in choices.values())
    print('PASS family guide · 10 semesters · 44 new lessons · 220 questions')


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--book', choices=[f'g{g}s{t}' for g in range(1, 6) for t in (1, 2)])
    args = parser.parse_args()
    lessons = list(load_courses())
    files = []
    for grade in range(1, 6):
        for term in (1, 2):
            key = f'g{grade}s{term}'
            if args.book and args.book != key:
                continue
            batch = [row for row in lessons if row['grade'] == grade and row['semester'] == f's{term}']
            path = args.directory / f'{PREFIX}-{key}.pdf'
            check(path, batch)
            files.append(sha256(path.read_bytes()).hexdigest() + '  ' + path.name)
    if not args.book:
        assert len(lessons) == 732 and sum(row['count'] for row in lessons) == 3349
        assert (args.directory / 'SHA256SUMS.txt').read_text(encoding='utf-8').splitlines() == files
        check_family_guide(lessons)
        print('PASS 10 semester workbooks · 782 pages · 732 lessons · 3349 questions')


if __name__ == '__main__':
    main()
