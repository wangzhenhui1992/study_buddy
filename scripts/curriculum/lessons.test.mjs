import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { packagePack, verifySbp } from '../../tools/content-kit/src/packager.mjs';
import { validatePack } from '../../tools/content-kit/src/validate-pack.mjs';
import rows from '../../content/extensions/courses/math/one-1.mjs';
import { compileGrade } from './lessons.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const options = { packsRoot: join(root, 'content/packs') };
const references = JSON.parse(readFileSync(join(root, 'content/extensions/references.json')));
const { zipSync, unzipSync } = createRequire(join(root, 'tools/content-kit/package.json'))('fflate');
const compile = (rows, index = references) =>
  compileGrade(1, rows.map(row => ({ ...row, subject: 'math' })), index, () => undefined);

test('every preview, pause, challenge and explanation resolves to this lesson', () => {
  const { documents } = compile(rows);
  const questions = documents['questions/voyage.json'].questions;
  for (const dungeon of documents['dungeons/voyage.json'].dungeons) {
    const ids = questions.filter(q => q.kp_ids[0] === dungeon.kp_ids[0]).map(q => q.question_id);
    const material = documents['materials/voyage.json'].materials
      .find(m => m.material_id === dungeon.preview_material_ids[0]);
    const video = documents['videos/voyage.json'].videos
      .find(v => v.video_id === material.related_video_id);
    assert.deepEqual(dungeon.challenge_source.question_ids, ids);
    assert.deepEqual(material.quick_check_question_ids, ids.slice(0, 2));
    assert.equal(video.scenes.find(sc => sc.beat_type === 'pause_check').pause_question_id, ids[0]);
    assert.equal(video.scenes.reduce((sum, sc) => sum + sc.duration_sec, 0), video.target_duration_sec);
    assert.ok(questions.filter(q => ids.includes(q.question_id))
      .every(q => q.error_diagnosis[0].recommended_material_id === material.material_id));
  }
});

test('rejects duplicate stable IDs, misaligned references, repeated answers and repeated hints', () => {
  const [first] = rows;
  assert.throws(() => compile([first, first]), /重复/);
  assert.throws(() => compile([{ ...first, ref: 'cnm_p175' }]), /册次/);
  const repeated = structuredClone(first);
  repeated.questions[0][2][1] = repeated.questions[0][2][0];
  assert.throws(() => compile([repeated]), /重复/);
  const spoiler = structuredClone(first);
  spoiler.questions[0][3] = spoiler.questions[0][4];
  assert.throws(() => compile([spoiler]), /重复/);
});

test('real validator, archive round trip, content tampering and hint leakage', t => {
  const dir = mkdtempSync(join(tmpdir(), 'voyage-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const pack = join(dir, 'source');
  const sbp = join(dir, 'voyage.sbp');
  const { documents } = compile(rows);
  for (const [key, value] of Object.entries(documents)) {
    const dest = join(pack, key);
    mkdirSync(dirname(dest), { recursive: true });
    writeFileSync(dest, JSON.stringify(value));
  }
  const valid = validatePack(pack, options);
  assert.ok(valid.valid, JSON.stringify(valid.errors.slice(0, 3)));
  assert.ok(packagePack(pack, sbp, options).ok);
  assert.ok(verifySbp(sbp, options).ok);
  const unzip = unzipSync(readFileSync(sbp));
  const key = 'questions/voyage.json';
  unzip[key][10] ^= 1;
  writeFileSync(sbp, zipSync(unzip));
  assert.equal(verifySbp(sbp, options).ok, false);
  documents[key].questions[0].hint_ladder[0].text = '答案是 A';
  writeFileSync(join(pack, key), JSON.stringify(documents[key]));
  assert.ok(validatePack(pack, options).errors.some(e => e.code === 'HINT_SPOILER_TEXT'));
  assert.equal(packagePack(pack, sbp, options).ok, false);
});

test('all ten terms introduce every subject and fork at the guardian', () => {
  const seen = new Set();
  for (let grade = 1; grade <= 5; grade++) {
    const files = unzipSync(readFileSync(join(root, 'app/assets/grade_library',
      'sh-2026-g' + grade + '-voyage.sbp')));
    const section = name => JSON.parse(new TextDecoder().decode(files[name + '/voyage.json']))[name];
    const dungeons = section('dungeons');
    const stories = section('stories');
    const byId = new Map(stories.map(s => [s.story_id, s]));
    const before = dungeon => {
      const story = byId.get(dungeon.story_triggers?.before_story_id);
      assert.equal(story?.trigger_target_id, dungeon.dungeon_id);
      assert.equal(story.island_id, dungeon.map_node.island_id);
      assert.equal(seen.has(story.story_id), false);
      seen.add(story.story_id);
      return story;
    };
    for (const term of ['s1', 's2']) {
      const group = dungeons.filter(d => d.semester === term);
      for (const subject of ['math', 'chinese', 'english', 'literacy']) {
        before(group.find(d => d.subject === subject));
      }
      const boss = before(group.find(d => d.game_mode.kind === 'boss_beam_battle'));
      const node = id => boss.nodes.find(n => n.node_id === id);
      const routes = node(boss.entry_node_id).choices.map(c => c.next_node_id);
      assert.equal(new Set(routes).size, 2);
      for (const id of routes) assert.equal(node(node(id).next_node_id).is_ending, true);
    }
    assert.ok(stories.every(s => seen.has(s.story_id)));
  }
  assert.equal(seen.size, 50);
});

test('reviewed readings distinguish polyphones in early-grade phrases', () => {
  const readings = JSON.parse(readFileSync(join(root, 'content/extensions/pinyin.json')));
  for (const [part, pinyin] of [
    ['往大数', 'wǎng dà shǔ'], ['平静地', 'píng jìng de'], ['扎一捆', 'zā yī kǔn'],
    ['树干', 'shù gàn'], ['一整行', 'yī zhěng háng'], ['长得像', 'zhǎng de xiàng'],
    ['数中间', 'shǔ zhōng jiān'], ['转过半圈', 'zhuàn guò bàn quān'],
    ['从小到大数', 'cóng xiǎo dào dà shǔ'], ['扎几束', 'zā jǐ shù'],
    ['只要', 'zhǐ yào'], ['商量起床', 'shāng liang qǐ chuáng'],
    ['相邻', 'xiāng lín'], ['相近', 'xiāng jìn'], ['切开', 'qiē kāi'],
    ['擦干', 'cā gān'], ['吹落', 'chuī luò'], ['量教室的长', 'liáng jiào shì de cháng'],
    ['字宝宝', 'zì bǎo bao'], ['点点头', 'diǎn dian tóu'], ['没关系', 'méi guān xi'],
    ['往前数', 'wǎng qián shǔ'], ['调平', 'tiáo píng'], ['长多少', 'cháng duō shǎo'],
    ['哪种树', 'nǎ zhǒng shù'], ['水杯倒了', 'shuǐ bēi dǎo le'], ['系了丝带', 'jì le sī dài'],
    ['排得松', 'pái de sōng'], ['先量', 'xiān liáng'], ['数作', 'shǔ zuò'],
    ['依山尽', 'yī shān jìn'], ['蘑菇', 'mó gu'],
    ['看中间', 'kàn zhōng jiān'], ['指路卡', 'zhǐ lù kǎ'],
    ['点明了', 'diǎn míng le'], ['我的衣服', 'wǒ de yī fu'],
  ]) {
    const matches = Object.keys(readings).filter(key => key.includes(part));
    assert.ok(matches.length > 0, part);
    for (const key of matches) assert.ok(readings[key].includes(pinyin), key);
  }
});
