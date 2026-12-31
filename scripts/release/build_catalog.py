"""Produce a searchable, printable offline course index and paper-review CSV."""
from argparse import ArgumentParser
import csv
from hashlib import sha256
from html import escape
import json
from pathlib import Path
from zipfile import ZipFile

from worksheet import worksheet

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'app/assets/grade_library'
TEACHING = ROOT / 'content/extensions'
STATUS = {
    'hujiao': '沪教数学目录参考', 'legacy': '数学旧版过渡', 'theme': '沪教英语主题参考',
    'tongbian': '统编语文单元参考', 'pep': '人教英语主题', 'science': '教科版科学主题',
    'morality': '统编道德与法治主题', 'original': '原创拓展',
    'field': '课外探索',
}
LIMITS = {
    'hujiao': '新版单元可定位，知识点为图谱草案',
    'legacy': '按旧版定位，新版单元待核',
    'theme': '主题相近，词表和语法可能不同',
    'tongbian': '统编通用单元，原创建议练习',
    'pep': '通用英语主题，沪教无对应条目',
    'science': '科学通用主题，综合素养活动',
    'morality': '道德与法治通用主题，综合素养活动',
    'original': '无同册参考，按能力拓展',
    'field': '原创跨学科实践、分级阅读与纠错专题，不对应教材页码',
}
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
    lock = json.loads((TEACHING / 'taxonomy.lock.json').read_bytes())
    original = (TEACHING / 'references.json').read_bytes()
    assert sha256(original).hexdigest() == lock['referencesSha256']
    index = json.loads(original)
    baseline = json.loads((TEACHING / 'progress-v1.1.json').read_bytes())
    seen = set()
    for book in catalog['packs']:
        previous = set(baseline[book['pack_id']]['lessons'])
        archive = SOURCE / book['file']
        assert book['sha256'] == sha256(archive.read_bytes()).hexdigest()
        with ZipFile(archive) as pack:
            units = json.loads(pack.read('curriculum.json'))['units']
            levels = json.loads(pack.read('dungeons/voyage.json'))['dungeons']
            materials = {m['material_id']: m for m in json.loads(pack.read('materials/voyage.json'))['materials']}
            questions = {q['question_id']: q for q in json.loads(pack.read('questions/voyage.json'))['questions']}
        by_unit = {d['unit_id']: d for d in levels}
        assert len(by_unit) == len(units) == book['units']
        assert previous <= by_unit.keys()
        for unit in units:
            level = by_unit[unit['unit_id']]
            refs = unit['knowledge_points'][0]['external_refs']
            ref = refs[0]['ref_id'] if refs else ''
            data = index[ref] if ref else {}
            field = unit['textbook_chapter_ref'].startswith('课外探索 · ')
            kind = data.get('basis', 'field' if field else 'original')
            if ref:
                assert len(refs) == 1 and refs[0]['source'] == 'cn-math-taxonomy'
                assert ref not in seen and data['grade'] == unit['grade']
                assert 's' + str(data['term']) == unit['semester']
                assert data['unit'] in unit['textbook_chapter_ref']
                seen.add(ref)
            domain = unit.get('literacy_domain')
            yield dict(
                book=str(unit['grade']) + ' 年级' + ('上册' if unit['semester'] == 's1' else '下册'),
                island=book['island'], subject=SUBJECT[unit['subject']],
                topic=TOPIC[domain] if domain else '', title=level['title'],
                goal=unit['title'], mode=GAME[level['game_mode']['kind']],
                count=len(level['challenge_source']['question_ids']),
                reference=ref, name=data.get('name', ''), kind=kind, status=STATUS[kind],
                chapter=unit['textbook_chapter_ref'].split(' · ', 1)[-1] if ref or field else '',
                lesson=data.get('chapter', ''), limitation=LIMITS[kind], note=data.get('note', ''),
                hard='、'.join(data.get('hard', [])), soft='、'.join(data.get('soft', [])),
                standard='、'.join(t['id'] + ' (' + t['confidence'] + ')'
                                  for t in data.get('standards', [])),
                version=book['version'], revision=lock['commit'] if ref else '',
                basis=unit['textbook_chapter_ref'], unit_id=unit['unit_id'],
                grade=unit['grade'], semester=unit['semester'], subject_id=unit['subject'],
                added='是' if unit['unit_id'] not in previous else '否',
                school=book['school_notes'][0 if unit['semester'] == 's1' else 1],
                paper=worksheet(level, materials, questions),
            )
    assert seen == set(index)


def row(item):
    fields = {k: escape(str(v)) for k, v in item.items() if k != 'paper'}
    return (
        '<tr data-grade="{grade}" data-term="{semester}" data-subject="{subject_id}" '
        'data-ref="{reference}" data-base="{hard}" data-extra="{soft}" '
        'data-intro="{limitation}" data-detail="{note}" data-book="{book}" '
        'data-kind="{kind}" data-chapter="{chapter}" data-unit="{unit_id}" '
        'data-added="{added}" '
        'data-questions="{count}"><td>{book}<small>{island}</small></td>'
        '<td><span class="{subject_id}">{subject}</span><small>{topic}</small></td>'
        '<td><strong>{chapter}</strong><small>{status}</small></td>'
        '<td><button type="button" class="lesson" aria-haspopup="dialog">{title}</button>'
        '<small>{goal}</small></td>'
        '<td>{name}<small class="ref">{reference}</small></td>'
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
    payload = {
        'lessons': {i['unit_id']: i['paper'] for i in courses},
        'notes': {i['book']: i['school'] for i in courses},
    }
    encoded = json.dumps(payload, ensure_ascii=False, separators=(',', ':'))
    encoded = encoded.replace('&', r'\u0026').replace('<', r'\u003c').replace('>', r'\u003e')
    page = template.replace('<!--logo-->', logo).replace(
        '<!--worksheets-->', encoded).replace(
        '<!--added-->', str(sum(i['added'] == '是' for i in courses))).replace(
        '<!--count-->', f'{total} 课 · {questions} 题').replace(
        '<!--rows-->', '\n'.join(map(row, courses)))
    (output / 'Courses.html').write_text(page, encoding='utf-8')
    columns = {
        'book': '分册', 'island': '岛屿', 'subject': '学科', 'topic': '素养主题',
        'chapter': '参考单元', 'title': '活动', 'goal': '知识目标', 'mode': '玩法', 'count': '题数',
        'reference': '图谱参考编号', 'name': '图谱知识点', 'status': '核对状态', 'limitation': '适用范围',
        'lesson': '上游旧版课题', 'note': '上游映射备注', 'hard': '直接先修编号', 'soft': '建议先修编号',
        'standard': '上游课标编号及置信度', 'basis': '编写依据', 'unit_id': '稳定单元编号',
        'version': '课程包版本', 'revision': '图谱提交',
        'added': '本次新增', 'school': '上海用书范围',
    }
    with (output / 'Textbook-review.csv').open('w', encoding='utf-8-sig', newline='') as file:
        writer = csv.writer(file)
        writer.writerow(list(columns.values()) + ['在用教材版次', '纸本页码', '复核意见'])
        for item in courses:
            writer.writerow([spreadsheet_value(item[key]) for key in columns] + ['', '', ''])
    with (output / 'Coverage.csv').open('w', encoding='utf-8-sig', newline='') as file:
        writer = csv.writer(file)
        writer.writerow(['分册', '学科', '参考类别', '有练习的单元数', '图谱编号数', '活动数', '题数', '范围说明'])
        for book in dict.fromkeys(i['book'] for i in courses):
            for subject in SUBJECT.values():
                for key, label in STATUS.items():
                    group = [i for i in courses if i['book'] == book and i['subject'] == subject
                             and i['kind'] == key]
                    if group:
                        writer.writerow([book, subject, label, len({i['chapter'] for i in group} - {''}),
                                         len({i['reference'] for i in group} - {''}), len(group),
                                         sum(i['count'] for i in group), LIMITS[key]])
    print(f'PASS {total} lessons, {questions} questions')


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'app/build/catalog')
    build(parser.parse_args().out)
