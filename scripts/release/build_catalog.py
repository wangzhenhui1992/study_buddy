"""Produce a searchable, printable offline course index and paper-review CSV."""
from argparse import ArgumentParser
import csv
from hashlib import sha256
from html import escape
import json
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'app/assets/grade_library'
SUBJECT = {'math': '数学', 'chinese': '语文', 'english': '英语', 'literacy': '综合素养'}
TOPIC = {
    'safety_health': '安全健康', 'science': '科学', 'daily_habits': '生活习惯',
    'logic_thinking': '逻辑思维', 'art_aesthetics': '艺术审美', 'reading': '阅读',
    'geography_history': '地理历史',
}
GAME = {
    'bridge_builder': '搭桥', 'magic_kitchen': '魔法厨房',
    'bubble_sorting': '泡泡分类', 'treasure_hunt': '寻宝', 'boss_beam_battle': '守护者对决',
}


def load_courses():
    catalog = json.loads((SOURCE / 'catalog.json').read_bytes())
    for book in catalog['packs']:
        archive = SOURCE / book['file']
        assert book['sha256'] == sha256(archive.read_bytes()).hexdigest()
        with ZipFile(archive) as pack:
            units = json.loads(pack.read('curriculum.json'))['units']
            levels = json.loads(pack.read('dungeons/voyage.json'))['dungeons']
        by_unit = {d['unit_id']: d for d in levels}
        assert len(by_unit) == len(units) == book['units']
        for unit in units:
            level = by_unit[unit['unit_id']]
            refs = unit['knowledge_points'][0]['external_refs']
            domain = unit.get('literacy_domain')
            yield dict(
                book=str(unit['grade']) + ' 年级' + ('上册' if unit['semester'] == 's1' else '下册'),
                island=book['island'], subject=SUBJECT[unit['subject']],
                topic=TOPIC[domain] if domain else '', title=level['title'],
                goal=unit['title'], mode=GAME[level['game_mode']['kind']],
                count=len(level['challenge_source']['question_ids']),
                reference=refs[0]['ref_id'] if refs else '',
                basis=unit['textbook_chapter_ref'], unit_id=unit['unit_id'],
                grade=unit['grade'], semester=unit['semester'], subject_id=unit['subject'],
            )


def row(item):
    fields = {k: escape(str(v)) for k, v in item.items()}
    return (
        '<tr data-grade="{grade}" data-term="{semester}" data-subject="{subject_id}" '
        'data-questions="{count}"><td>{book}<small>{island}</small></td>'
        '<td><span class="{subject_id}">{subject}</span><small>{topic}</small></td>'
        '<td><strong>{title}</strong></td><td>{goal}</td>'
        '<td>{mode}<small>{count} 题</small></td></tr>'
    ).format(**fields)


def spreadsheet_value(text):
    return "'" + text if isinstance(text, str) and text.lstrip().startswith(('=', '+', '-', '@')) else text


def build(output):
    output.mkdir(parents=True, exist_ok=True)
    courses = list(load_courses())
    total = len(courses)
    questions = sum(c['count'] for c in courses)
    assert len({c['unit_id'] for c in courses}) == total
    template = Path(__file__).with_name('catalog.html').read_text(encoding='utf-8')
    logo = (ROOT / 'app/branding/starlight.svg').read_text(encoding='utf-8')
    page = template.replace('<!--logo-->', logo).replace(
        '<!--count-->', f'{total} 课 · {questions} 题').replace(
        '<!--rows-->', '\n'.join(map(row, courses)))
    (output / 'Courses.html').write_text(page, encoding='utf-8')
    with (output / 'Textbook-review.csv').open('w', encoding='utf-8-sig', newline='') as file:
        writer = csv.writer(file)
        writer.writerow(['分册', '岛屿', '学科', '素养主题', '活动', '知识目标', '玩法', '题数',
                         '图谱参考编号', '编写依据', '稳定单元编号', '核对状态',
                         '在用教材版次', '纸本页码', '复核意见'])
        for item in courses:
            cols = ['book', 'island', 'subject', 'topic', 'title', 'goal', 'mode',
                    'count', 'reference', 'basis', 'unit_id']
            writer.writerow([spreadsheet_value(item[key]) for key in cols] + ['待复核', '', '', ''])
    print(f'PASS {total} lessons, {questions} questions')


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'app/build/catalog')
    build(parser.parse_args().out)
