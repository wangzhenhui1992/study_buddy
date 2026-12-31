"""Compare every ungraded worksheet with its release archive and test actual browser printing."""
import json
import re
from subprocess import check_output


def extract_sheets(html):
    payload = html.split(b'<script type="application/json" id="pages">')[1].split(b'</script>')[0]
    assert b'<' not in payload and b'>' not in payload
    return json.loads(payload)


def verify_paper(paper, stage, materials, questions):
    """Validate text, order, completeness and absence of private grading fields."""
    assert set(paper) == {'cards', 'exercises'}
    mid, = stage['preview_material_ids']
    slides = materials[mid]['slides']
    assert len(slides) == len(paper['cards']) == 4
    for card, slide in zip(paper['cards'], slides):
        assert card == [slide['heading'], slide['body_text'], slide.get('pinyin_text', '')]
    ids = stage['challenge_source']['question_ids']
    assert len(ids) == len(paper['exercises'])
    for qid, task in zip(ids, paper['exercises']):
        source = questions[qid]
        prompt = source['prompt']
        data = source['interaction']
        kind = task['kind']
        assert kind == source['gameplay_type'] and task['label']
        assert task['text'] == prompt['text'] and task['pinyin'] == prompt.get('pinyin_text', '')
        if source['grade'] <= 2 and re.search(r'[\u3400-\u9fff]', task['text']):
            assert task['pinyin'], qid
        allowed = {'kind', 'label', 'text', 'pinyin'}
        for bank in ['options', 'tile_bank', 'hotspots', 'bucket_items', 'sequence_items']:
            if bank in data:
                allowed.add('items')
                assert sorted(task['items']) == sorted(item['label'] for item in data[bank])
        if kind == 'ordering_sequence':
            labels = {item['item_id']: item['label'] for item in data['sequence_items']}
            assert task['items'] != [labels[key] for key in source['answer']['value']], qid
        if kind == 'matching_pairs':
            allowed.update(('left', 'right'))
            pairs = data['pairs']
            assert task['left'] == [p['left_label'] for p in pairs]
            assert sorted(task['right']) == sorted(p['right_label'] for p in pairs)
            assert all(r != p['right_label'] for r, p in zip(task['right'], pairs, strict=True))
        if kind == 'sorting_buckets':
            allowed.add('groups')
            assert task['groups'] == [b['label'] for b in data['buckets']]
        if kind == 'fill_blank_tiles':
            allowed.add('template')
            assert task['template'] == data['template_text']
        if kind == 'step_by_step_guided':
            allowed.add('steps')
            assert task['steps'] == [[s['prompt_text'], [o['label'] for o in s['options']]] for s in data['steps']]
        if kind == 'audio_listen_pick':
            cue = prompt['listen_audio']['text']
            if 'read' in task:
                allowed.add('read')
                assert task['read'] == cue
            else:
                assert cue.rstrip('。.!?！？') in task['text']
        if kind == 'speak_repeat':
            allowed.add('read')
            assert task['read'] == data['target_utterance']['text']
        assert set(task) == allowed, qid


def check_printing(page, out):
    """Use Chromium's real print engine with the network disabled, including a hidden preview."""
    page.context.set_offline(True)
    page.check('#added')
    assert page.inner_text('#count') == '240 课 · 1200 题'
    page.select_option('#grade', '3')
    assert page.inner_text('#count') == '70 课 · 350 题'
    page.select_option('#term', 's2')
    page.select_option('#subject', 'math')
    assert page.inner_text('#count') == '20 课 · 100 题'
    page.select_option('#kind', 'field')
    assert page.inner_text('#count') == '8 课 · 40 题'
    page.fill('#search', '展柜里的几分之一')
    page.locator('tbody tr:not([hidden]) .lesson').click()
    assert '下册' in page.inner_text('#edition')
    assert not page.is_visible('#preview')
    assert page.is_visible('#print-lesson')
    page.pdf(path=out / 'fractions.pdf', prefer_css_page_size=True)
    text = check_output(['pdftotext', '-layout', str(out / 'fractions.pdf'), '-']).decode()
    compact = ''.join(text.split())
    assert '展柜里的几分之一' in compact and '试一试' in compact
    assert '按单元找远航课' not in compact and '图谱知识点' not in compact
    assert page.locator('#paper').is_hidden() and page.is_visible('#info')
    for width in (1024, 390):
        page.set_viewport_size({'width': width, 'height': 710})
        page.click('#worksheet')
        assert page.locator('#preview .item').count() == 5 and page.is_visible('#preview')
        assert page.locator('#info').evaluate('e=>e.scrollWidth<=e.clientWidth')
        page.screenshot(path=out / f'paper-{width}.png')
        page.click('#worksheet')
    page.click('#done')
    assert page.is_checked('#added') and page.input_value('#search') == '展柜里的几分之一'
    page.click('#clear')
    assert not page.is_checked('#added')
