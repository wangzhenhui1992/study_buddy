import assert from 'node:assert/strict';
import { islands, subjects, stages } from '../../content/extensions/world.mjs';
import { makeQuestions } from './questions.mjs';
import { chapterLabel, editionNote, readingOrder, sourceFor } from './chapters.mjs';

export const starter = 'sh-2026-g1s1-starter';
export const revision = '2026-12-31';
const seq = n => String(n).padStart(2, '0');
const photo = (key, alt_text) => ({ path: 'assets/images/' + key + '.webp', alt_text, status: 'planned' });
const hasHan = text => /\p{Script=Han}/u.test(text);
const keyOf = ({ grade, term, subject, number }) => 'g' + grade + 's' + term + '.' + subject + '.u' + seq(number);
const unitOf = row => 'sh54.' + keyOf(row).replace('s' + row.term + '.', '.s' + row.term + '.');
const variant = (subject, grade, term) => subject === 'math' && grade >= 3 && term === 2
  ? 'hujiao_legacy' : subjects[subject][2];

function islandData(world, grade, island_id) {
  return {
    island_id, grade, title: world.name, subtitle: world.setting, theme_color: world.color,
    background_visual: photo(world.key, world.setting),
    districts: Object.keys(subjects).map((subject, i) => ({
      district_id: world.key + '_' + subject, subject, name: world.districts[i],
      description: world.districts[i] + '，在' + world.name + '探索' + subjects[subject][0] + '。',
    })),
  };
}

function lesson(row, world, gradeRows, readingRows, references, pinyinFor) {
  const { grade, term, subject, title, number, topic, mode, cards, domain, ref } = row;
  const stem = keyOf(row);
  assert.ok(Number.isInteger(number) && number >= 10 && number < 80, stem);
  assert.ok(title && topic && cards.length === 4 && cards.every(([heading, body]) =>
    heading && Array.from(heading).length <= 12 && body?.trim()), stem + ' 导学缺项或标题过长');
  assert.ok((subject === 'literacy') === Boolean(domain), stem);
  const semester = 's' + term;
  const unit_id = unitOf(row);
  const kp_id = unit_id + '.kp01';
  const material_id = 'mat.' + stem + '_preview';
  const video_id = 'vid.' + stem + '_lesson';
  const dungeon_id = 'dng.' + stem + '_voyage';
  const island_id = 'isl.g' + grade + '.' + world.key;
  const shared = { grade, semester, subject, literacy_domain: domain };
  const tags = [topic, world.name];
  const lessonFields = { ...shared, kp_ids: [kp_id] };
  const scenarios = ['preview', 'consolidation', 'homework_hint', 'mistake_review'];
  if (domain) scenarios.push('literacy_explore');
  const voice = text => ({
    text, locale: hasHan(text) ? (/[a-z]{2,}/i.test(text) ? 'zh-en' : 'zh-CN') : 'en-US',
    speed: grade < 3 ? 'slow' : 'normal', audio_status: 'tts_only',
  });
  const pinyin = text => grade <= 2 && hasHan(text) ? pinyinFor(text) : undefined;
  const questions = makeQuestions(row, { stem, shared: lessonFields, material: material_id, voice, pinyin });
  const ids = questions.map(q => q.question_id);
  const source = sourceFor(row, references);
  const position = readingRows.indexOf(row);
  // Cross-grade and later prerequisites remain in the teaching index only.
  const earlier = readingRows.slice(0, position);
  const prerequisites = type => earlier.filter(t => t.ref && source?.[type].includes(t.ref))
    .map(t => unitOf(t) + '.kp01');
  const unit = {
    ...shared, unit_id, order: position + 1, title: topic, subtitle: title,
    textbook_variant: variant(subject, grade, term),
    textbook_chapter_ref: chapterLabel(source, row.collection),
    theme_story: cards[0][1], estimated_minutes: 12,
    knowledge_points: [{
      kp_id, order: 1, title: topic, kid_friendly_title: title, summary: cards[3][1],
      learning_objectives: ['能运用本课的方法完成“' + topic + '”的练习。', cards[1][1]],
      prerequisites: prerequisites('hard'), soft_prerequisites: prerequisites('soft'),
      external_refs: ref ? [{ source: 'cn-math-taxonomy', ref_id: ref,
        note: source.name + ' · ' + chapterLabel(source) }] : [],
      target_scenarios: scenarios,
      mastery_criteria: { min_accuracy: 0.8, min_attempts: 4, recommended_review_days: [1, 3, 7, 14, 30] },
      tags,
    }],
  };
  const artKey = world.key + '_' + subject + '_s' + term + '_u' + number;
  const material = {
    material_id, ...lessonFields, material_type: 'preview_guide', scenarios,
    title, estimated_minutes: 3, companion_intro: voice('来' + world.name + '，一起探索“' + title + '”！'),
    slides: cards.map(([heading, body_text], i) => ({
      slide_id: 's' + seq(i + 1), heading, body_text, pinyin_text: pinyin(body_text),
      voice_script: voice(body_text), visual: photo(artKey + '_' + i, heading + '。' + body_text),
      key_takeaway: heading,
    })),
    quick_check_question_ids: ids.slice(0, 2), related_video_id: video_id, tags,
  };
  const host = subjects[subject][3];
  const beats = ['hook', 'concept_demo', 'worked_example', 'pause_check', 'summary_chant'];
  const scenes = [...cards.slice(0, 3), ['停下来试一试', '轮到你了，读一读题目，试着找出线索。'], cards[3]];
  const times = [0, 13, 32, 52, 70, 85];
  const video = {
    video_id, ...lessonFields, title, scenarios, production_status: 'storyboard_ready',
    target_duration_sec: times.at(-1), aspect_ratio: '16:9',
    style_guide: { art_style: world.setting, host_companion_id: host,
      voice_persona: '温暖清晰，给小探险家留出思考时间。', max_on_screen_chars_per_scene: 12 },
    media_output: {
      video_path: 'assets/video/' + artKey + '.mp4',
      poster_path: 'assets/images/' + artKey + '_0.webp',
      subtitle_vtt_path: 'assets/subtitles/' + artKey + '.vtt',
      encoding_profile: { codec: 'h264', audio_codec: 'aac', resolution: '1280x720', fps: 30, max_size_mb: 12 },
    },
    fallback_slideshow_ready: true,
    scenes: scenes.map(([heading, text], i) => ({
      scene_id: 'sc' + seq(i + 1), beat_type: beats[i], start_sec: times[i],
      duration_sec: times[i + 1] - times[i], on_screen_text: heading,
      narration: voice(text), visual_direction: world.setting + heading + '。' + text,
      image_generation_prompt: '原创横屏插画，' + world.setting + '主景表现' + heading + '，' + text + '留出字幕区。',
      companion_expression: ['curious', 'thinking', 'happy', 'encourage', 'celebrate'][i],
      pause_question_id: i === 3 ? ids[0] : undefined,
    })),
  };
  const [arena_theme, invite, cheer] = stages[mode];
  const boss = mode === 'boss_beam_battle';
  const spotlight = gradeRows.find(t => t.term === term && t.mode === 'boss_beam_battle') === row;
  const order = gradeRows.filter(t => t.subject === subject && t.term === term).indexOf(row);
  const story_id = 'sty.' + stem + '_event';
  const firstStory = order === 0 || spotlight;
  const node = (node_id, text, expression, more) => ({
    node_id, speaker_type: 'narrator', speaker_name: '星光旁白', text, voice_script: voice(text),
    pinyin_text: pinyin(text), expression, ...more,
  });
  const story = {
    story_id, island_id, title, trigger_type: 'dungeon_pre', trigger_target_id: dungeon_id,
    entry_node_id: 'arrival', nodes: spotlight ? [
      node('arrival', world.challenge, 'curious', {
        choices: world.paths.map(([label], i) => ({
          choice_id: 'route' + i, label, next_node_id: 'route' + i, bond_delta: 1,
        })),
      }),
      ...world.paths.map(([, detail], i) => node('route' + i, detail, 'happy', { next_node_id: 'start' })),
      node('start', invite, 'encourage', { is_ending: true }),
    ] : [
      node('arrival', cards[0][1], 'curious', { next_node_id: 'start' }),
      node('start', invite, 'encourage', { is_ending: true }),
    ],
  };
  const reward = ['rew.mat.acorn_wood', 'rew.mat.star_ore', 'rew.mat.starlight_oak'][number % 3];
  const dungeon = {
    dungeon_id, ...lessonFields, unit_id, title, story_theme: cards[0][1],
    dungeon_type: boss ? 'boss_challenge' : domain ? 'literacy_adventure' : 'subject_stage',
    unlock_rule: { mode: 'always_open' }, recommended_minutes: 5,
    preview_material_ids: [material_id], video_ids: [video_id],
    challenge_source: { mode: 'fixed_questions', question_ids: ids },
    star_rules: { one_star_min_accuracy: 0.5, two_star_min_accuracy: 0.75, three_star_min_accuracy: 0.9,
      hint_l1_penalty: false },
    rewards: { first_clear_xp: boss ? 75 : 45, repeat_clear_xp: 12, stardust: boss ? 20 : 12,
      guaranteed_drops: [boss ? 'rew.pet_snack.star_jelly' : 'rew.pet_snack.berry_cookie'],
      material_drops: [{ reward_id: reward, min_qty: 1, max_qty: 2 }] },
    game_mode: { kind: mode, arena_theme },
    boss_config: boss ? { boss_name: world.boss, boss_visual: photo(world.key + '_boss', world.challenge),
      shield_points: 3, helper_skill_allowed: true } : undefined,
    map_node: { island_id, x_pct: 16 + (order % 4) * 22,
      y_pct: [30, 68, 39, 73][Object.keys(subjects).indexOf(subject)] },
    story_triggers: firstStory ? { before_story_id: story_id } : undefined,
    companion_dialogue: {
      intro: voice(invite), mid_cheer: voice('刚才的办法很有用，试着再找一条线索！'),
      victory: voice(spotlight ? world.prize : cheer), gentle_retry: voice('慢慢来，我们可以再看看提示。'),
    },
  };
  return { unit, material, questions, video, dungeon, story: firstStory ? story : null };
}

export function compileGrade(grade, rows, references, pinyinFor) {
  const world = islands[grade - 1];
  const island_id = 'isl.g' + grade + '.' + world.key;
  const pack_id = 'sh-2026-g' + grade + '-voyage';
  const base = { schema_version: '1.0', pack_id };
  const curriculum = { ...base, curriculum_system: 'shanghai_54', edition_year: 2026 };
  const catalogue = Object.keys(subjects);
  const sorted = rows.filter(r => r.grade === grade).sort((a, b) =>
    a.term - b.term || catalogue.indexOf(a.subject) - catalogue.indexOf(b.subject) || a.number - b.number);
  assert.ok(sorted.length > 0 && new Set(sorted.map(keyOf)).size === sorted.length, pack_id + ' 缺课或 ID 重复');
  const readingRows = readingOrder(sorted, references);
  const lessons = sorted.map(row => lesson(row, world, sorted, readingRows, references, pinyinFor));
  const files = { curriculum: 'curriculum.json', gamification: [], shop_forge: [] };
  const documents = {
    'curriculum.json': { ...curriculum, units: lessons.map(l => l.unit).sort((a, b) => a.order - b.order) },
  };
  for (const [section, items] of Object.entries({
    materials: lessons.map(l => l.material), questions: lessons.flatMap(l => l.questions),
    videos: lessons.map(l => l.video), dungeons: lessons.map(l => l.dungeon),
    stories: lessons.map(l => l.story).filter(Boolean),
  })) {
    const path = section + '/voyage.json';
    files[section] = [path];
    documents[path] = { ...base, [section]: items };
    if (section === 'stories') documents[path].islands = grade === 1 ? [] : [islandData(world, grade, island_id)];
  }
  const label = '一二三四五'[grade - 1] + '年级';
  const manifest = {
    ...curriculum, title: label + ' · ' + world.name + '远航课', version: '1.2.0',
    description: label + '上下册 · ' + (grade < 3 ? '数学参考沪教目录，英语为原创启蒙。' :
      '数学上册参考沪教目录，下册用过渡目录。' + (grade === 5 ? '英语无沪教落点。' : '英语上册参考沪教主题。')) +
      '语文和素养参考通用目录，另含原创拓展与课外探索。',
    grades: [grade], semesters: ['s1', 's2'], subjects: catalogue,
    textbook_editions: catalogue.map(subject => ({
      subject, publisher: subjects[subject][1], textbook_variant: subjects[subject][2],
      edition_note: editionNote(subject, grade) + '图谱草案 64a1614。原创活动按学段编排，无教材条目对应。',
    })),
    files, dependencies: [starter],
    safety_declaration: { offline_only: true, no_external_urls: true, no_ads_or_iap: true,
      age_band: grade < 3 ? '6-8' : '8-11' },
    authors: ['Study Buddy', '知识索引改编自肖杨 cn-math-taxonomy，CC BY-NC 4.0'], updated_at: revision,
  };
  return { manifest, documents: { 'pack.manifest.json': manifest, ...documents } };
}
