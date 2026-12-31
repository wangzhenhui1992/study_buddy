import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';

export const kinds = {
  single: 'single_choice_visual', multi: 'multi_choice_visual', tf: 'true_false_visual',
  match: 'matching_pairs', sort: 'sorting_buckets', order: 'ordering_sequence',
  fill: 'fill_blank_tiles', listen: 'audio_listen_pick', repeat: 'speak_repeat',
  steps: 'step_by_step_guided', spot: 'spot_and_tap',
};

export const modes = {
  bridge_builder: ['single', 'tf', 'fill', 'match', 'order'],
  magic_kitchen: ['single', 'multi', 'tf', 'fill', 'sort', 'steps'],
  bubble_sorting: ['sort', 'match', 'listen', 'repeat', 'tf'],
  treasure_hunt: ['spot', 'single', 'tf', 'match', 'listen'],
  boss_beam_battle: Object.keys(kinds),
};

const key = index => String.fromCharCode(65 + index);

function distinct(labels, id) {
  assert.ok(labels.length >= 2 && labels.every(x => typeof x === 'string' && x.trim()), id);
  assert.equal(new Set(labels.map(x => x.trim().toLowerCase())).size, labels.length,
    id + ' 有重复的可选内容 ' + labels.join(' / '));
}

// Stable per question, independent of file order or the number of other units.
function mix(items, id) {
  const bytes = createHash('sha256').update(id).digest();
  const out = [...items];
  for (let i = out.length - 1; i > 0; --i) {
    const j = bytes[i] % (i + 1);
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

function buildInteraction(kind, payload, id, voice, pinyin) {
  const selection = (labels, salt = '') => {
    distinct(labels, id);
    return mix(labels, id + salt).map((label, i) => ({
      id: key(i), label, pinyin: pinyin(label),
    }));
  };
  const selected = (options, label) => options.find(item => item.label === label).id;
  switch (kind) {
    case 'single':
    case 'listen': {
      const labels = kind === 'listen' ? payload.slice(1) : payload;
      const options = selection(labels);
      return [{ options }, selected(options, labels[0]),
        kind === 'listen' ? voice(payload[0]) : undefined];
    }
    case 'tf':
      assert.equal(typeof payload, 'boolean', id);
      return [{ options: [{ id: 'T', label: '对', pinyin: pinyin('对') },
        { id: 'F', label: '不对', pinyin: pinyin('不对') }] }, payload ? 'T' : 'F'];
    case 'fill': {
      const [template_text, ...tiles] = payload;
      assert.equal(template_text.split('___').length, 2, id);
      const tile_bank = selection(tiles);
      return [{ template_text, tile_bank }, [selected(tile_bank, tiles[0])]];
    }
    case 'multi': {
      const options = selection(payload.flat());
      return [{ options }, payload[0].map(x => selected(options, x))];
    }
    case 'match': {
      distinct(payload.map(row => row[0]), id);
      distinct(payload.map(row => row[1]), id);
      const pairs = payload.map(([left_label, right_label], i) => ({
        left_id: 'L' + i, left_label, right_id: 'R' + i, right_label,
      }));
      return [{ pairs }, Object.fromEntries(pairs.map(pair => [pair.left_id, pair.right_id]))];
    }
    case 'order': {
      distinct(payload, id);
      const sequence_items = selection(payload).map(({ id: item_id, label }) => ({ item_id, label }));
      if (sequence_items.every((s, i) => s.label === payload[i])) sequence_items.reverse();
      return [{ sequence_items }, payload.map(x => sequence_items.find(s => s.label === x).item_id)];
    }
    case 'sort': {
      distinct(payload.map(row => row[0]), id);
      distinct(payload.flatMap(row => row[1]), id);
      const buckets = payload.map(([label], i) => ({ bucket_id: 'B' + i, label }));
      const bucket_items = mix(payload.flatMap(([, labels], i) =>
        labels.map(label => ({ label, target_bucket_id: buckets[i].bucket_id }))), id)
        .map((item, i) => ({ ...item, item_id: 'I' + i }));
      return [{ buckets, bucket_items },
        Object.fromEntries(bucket_items.map(item => [item.item_id, item.target_bucket_id]))];
    }
    case 'steps': {
      const steps = payload.map(([prompt_text, labels, step_hint], i) => {
        const options = selection(labels, '#' + i);
        return { step_id: 'S' + i, prompt_text, options, step_hint,
          correct_option_id: selected(options, labels[0]) };
      });
      return [{ steps }, steps.map(step => step.correct_option_id)];
    }
    case 'repeat':
      return [{ target_utterance: voice(payload) }, payload];
    case 'spot': {
      const labels = payload.flat();
      distinct(labels, id);
      assert.ok(labels.length <= 6, id);
      const cols = Math.ceil(labels.length / 2);
      const hotspots = mix(labels, id).map((label, i) => ({
        hotspot_id: 'H' + i, label, x_pct: Math.round(100 * (0.5 + (i % cols)) / cols),
        y_pct: i < cols ? 26 : 74, radius_pct: 15,
      }));
      return [{ hotspots }, hotspots.filter(h => payload[0].includes(h.label)).map(h => h.hotspot_id)];
    }
    default:
      throw new Error('未知题型 ' + kind + ' in ' + id);
  }
}

export function makeQuestions(course, { stem, shared, material, voice, pinyin }) {
  const { questions, mode, topic } = course;
  assert.ok(questions.length >= 4 && new Set(questions.map(q => q[0])).size >= 3, stem);
  assert.equal(new Set(questions.map(q => q[1])).size, questions.length, stem + ' 课内重复题干');
  assert.ok(['tf', 'single', 'fill', 'listen'].includes(questions[0][0]), stem);
  return questions.map((q, i) => {
    const [kind, text, data, first, second, third, explanation, misconception, pronunciation] = q;
    const id = 'q.' + stem + '_kp01_' + String(i + 1).padStart(3, '0');
    assert.ok(modes[mode]?.includes(kind), id + ' ' + mode + ' 与 ' + kind + ' 不兼容');
    assert.ok([8, 9].includes(q.length), id);
    distinct([first, second, third], id);
    if (['single', 'fill', 'listen'].includes(kind)) {
      const label = data[kind === 'single' ? 0 : 1];
      if (label.length >= 2 || /^[0-9]$/.test(label)) {
        assert.ok(![first, second].some(hint => hint.includes(label)), id + ' 提示重复正确项');
      }
    }
    assert.ok([text, explanation, misconception].every(x => typeof x === 'string' && x.trim()), id);
    const [interaction, value, listen_audio] = buildInteraction(kind, data, id, voice, pinyin);
    const scenarios = ['consolidation', 'mistake_review', i < 2 ? 'preview' : 'homework_hint'];
    if (shared.literacy_domain) scenarios.push('literacy_explore');
    return {
      question_id: id, ...shared, scenarios, gameplay_type: kinds[kind],
      difficulty: i < 2 ? 1 : i < 4 ? 2 : 3,
      cognitive_level: i < 2 ? 'understand' : i < 4 ? 'apply' : 'transfer',
      estimated_seconds: ['steps', 'sort', 'match'].includes(kind) ? 60 : 35,
      prompt: { text, pinyin_text: pronunciation || pinyin(text), voice_script: voice(text), listen_audio },
      interaction, answer: { value, explanation_for_kid: explanation, explanation_voice: voice(explanation) },
      hint_ladder: [first, second, third].map((hint, j) => ({
        level: j + 1, kind: ['direction', 'method', 'worked_step'][j],
        text: hint, voice_script: voice(hint), reveals_final_answer: false,
      })),
      error_diagnosis: [{
        error_tag: shared.subject + '_' + stem.split('.').at(-1) + '_' + kind,
        misconception, kid_feedback: first, remediation_tip: second, recommended_material_id: material,
      }],
      rewards: { base_xp: 10, mastery_weight: i < 2 ? 0.8 : 1 }, tags: [topic],
    };
  });
}
