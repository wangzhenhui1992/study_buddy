"""Select only printable prompts, reading aids and ungraded choices from a voyage pack."""
from hashlib import sha256

TITLES = {
    'single_choice_visual': '选一选', 'true_false_visual': '判断',
    'multi_choice_visual': '多选', 'spot_and_tap': '圈出来',
    'audio_listen_pick': '读一读，选一选', 'speak_repeat': '大声读',
    'sorting_buckets': '分类', 'ordering_sequence': '排顺序',
    'fill_blank_tiles': '选词填空', 'matching_pairs': '连一连',
    'step_by_step_guided': '分步完成',
}


def labels(items):
    return [item['label'] for item in items]


def exercise(question):
    """Convert each interaction explicitly. Never serialize an answer, hint or raw interaction."""
    kind = question['gameplay_type']
    prompt = question['prompt']
    data = question['interaction']
    result = dict(kind=kind, label=TITLES[kind], text=prompt['text'],
                  pinyin=prompt.get('pinyin_text', ''))
    if kind in ('single_choice_visual', 'multi_choice_visual', 'true_false_visual', 'audio_listen_pick'):
        result['items'] = labels(data['options'])
        if kind == 'audio_listen_pick':
            cue = prompt['listen_audio']['text']
            if cue.rstrip('。.!?！？') not in result['text']:
                result['read'] = cue
    elif kind == 'spot_and_tap':
        result['items'] = labels(data['hotspots'])
    elif kind == 'speak_repeat':
        result['read'] = data['target_utterance']['text']
    elif kind == 'sorting_buckets':
        result['items'] = labels(data['bucket_items'])
        result['groups'] = labels(data['buckets'])
    elif kind == 'ordering_sequence':
        seq = data['sequence_items']
        # The supplied bank is already shuffled in most packs.
        if [i['item_id'] for i in seq] == question['answer']['value']:
            seq = seq[1:] + seq[:1]
        result['items'] = labels(seq)
    elif kind == 'fill_blank_tiles':
        result['label'] = '填空'
        result['template'] = data['template_text']
        result['items'] = labels(data['tile_bank'])
    elif kind == 'matching_pairs':
        pairs = data['pairs']
        # Stable across rebuilds, with neither IDs nor the original pairs in the document.
        offset = 1 + sha256(question['question_id'].encode()).digest()[0] % (len(pairs) - 1)
        result['left'] = [pair['left_label'] for pair in pairs]
        result['right'] = [pair['right_label'] for pair in pairs[offset:] + pairs[:offset]]
    elif kind == 'step_by_step_guided':
        result['steps'] = [[step['prompt_text'], labels(step['options'])] for step in data['steps']]
    else:
        raise ValueError(f'Unrecognized paper exercise: {kind}')
    return result


def worksheet(level, materials, questions):
    material_id, = level['preview_material_ids']
    cards = materials[material_id]['slides']
    return {
        'cards': [[slide['heading'], slide['body_text'], slide.get('pinyin_text', '')] for slide in cards],
        'exercises': [exercise(questions[q]) for q in level['challenge_source']['question_ids']],
    }
