import assert from 'node:assert/strict';
import path from 'node:path';
import test from 'node:test';
import { createSchemaValidator } from '../src/schema-validator.mjs';
import { checkStories } from '../src/story-checker.mjs';
import { readJsonFile, REPO_ROOT } from '../src/utils.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

function makeVoice(text) {
  return { text, locale: 'zh-CN', speed: 'slow', audio_status: 'tts_only' };
}

function makeNode(nodeId, extra = {}) {
  return {
    node_id: nodeId,
    speaker_type: 'companion',
    speaker_id: 'cmp.mili_fox',
    speaker_name: '小狐狸米粒',
    expression: 'happy',
    text: `台词 ${nodeId}`,
    voice_script: makeVoice(`台词 ${nodeId}`),
    ...extra,
  };
}

function makeBundle(stories) {
  return {
    stories: [
      {
        file: 'stories/test-stories.json',
        data: {
          schema_version: '1.0',
          pack_id: 'sh-2026-test',
          islands: [],
          stories,
        },
      },
    ],
  };
}

test('starter pack stories pass DAG integrity with zero errors and zero warnings', () => {
  const loaded = readJsonFile(path.join(STARTER_PACK, 'stories', 'g1s1-starter-stories.json'));
  assert.equal(loaded.ok, true);
  const res = checkStories({
    stories: [{ file: 'stories/g1s1-starter-stories.json', data: loaded.data }],
  });
  assert.deepEqual(res.errors, []);
  assert.deepEqual(res.warnings, []);
});

test('accepts diamond reconverging branching story DAG without false cycle errors', () => {
  const bundle = makeBundle([
    {
      story_id: 'sty.g1s1.diamond_ok',
      island_id: 'isl.g1.acorn_forest',
      title: '菱形汇聚剧情',
      trigger_type: 'unit_intro',
      entry_node_id: 'n1',
      nodes: [
        makeNode('n1', {
          choices: [
            { choice_id: 'c1', label: '左边路', next_node_id: 'n2', bond_delta: 5 },
            { choice_id: 'c2', label: '右边路', next_node_id: 'n3', bond_delta: 10 },
          ],
        }),
        makeNode('n2', { next_node_id: 'n4' }),
        makeNode('n3', { next_node_id: 'n4' }),
        makeNode('n4', { is_ending: true }),
      ],
    },
  ]);

  const res = checkStories(bundle);
  assert.deepEqual(res.errors, []);
  assert.deepEqual(res.warnings, []);
});

test('detects missing entry_node_id, duplicate node_id, and dangling next_node_id targets', () => {
  const bundle = makeBundle([
    {
      story_id: 'sty.g1s1.missing_entry',
      island_id: 'isl.g1.acorn_forest',
      title: '缺入口',
      trigger_type: 'unit_intro',
      entry_node_id: 'n_missing',
      nodes: [makeNode('n1', { is_ending: true })],
    },
    {
      story_id: 'sty.g1s1.dup_and_dangling',
      island_id: 'isl.g1.acorn_forest',
      title: '重名与悬空',
      trigger_type: 'dungeon_pre',
      entry_node_id: 'n1',
      nodes: [
        makeNode('n1', {
          choices: [
            { choice_id: 'c1', label: 'A', next_node_id: 'n_ghost' },
            { choice_id: 'c1', label: 'B', next_node_id: 'n2' },
          ],
        }),
        makeNode('n2', { next_node_id: 'n_missing_next' }),
        makeNode('n2', { is_ending: true }),
      ],
    },
  ]);

  const res = checkStories(bundle);
  assert.ok(res.errors.some((e) => e.code === 'MISSING_STORY_ENTRY' && e.entityId === 'sty.g1s1.missing_entry'));
  assert.ok(res.errors.some((e) => e.code === 'DUPLICATE_STORY_NODE' && e.nodeId === 'n2'));
  assert.ok(res.errors.some((e) => e.code === 'DUPLICATE_STORY_CHOICE' && e.choiceId === 'c1'));
  assert.ok(res.errors.some((e) => e.code === 'DANGLING_STORY_NODE' && e.targetNodeId === 'n_ghost'));
  assert.ok(res.errors.some((e) => e.code === 'DANGLING_STORY_NODE' && e.targetNodeId === 'n_missing_next'));
});

test('detects infinite cycles and reachable dead-end nodes without is_ending=true', () => {
  const bundle = makeBundle([
    {
      story_id: 'sty.g1s1.cycle_story',
      island_id: 'isl.g1.acorn_forest',
      title: '死循环剧情',
      trigger_type: 'dungeon_pre',
      entry_node_id: 'a',
      nodes: [
        makeNode('a', { next_node_id: 'b' }),
        makeNode('b', { next_node_id: 'a' }),
      ],
    },
    {
      story_id: 'sty.g1s1.dead_end_branch',
      island_id: 'isl.g1.acorn_forest',
      title: '死胡同分支',
      trigger_type: 'companion_bond',
      entry_node_id: 'start',
      nodes: [
        makeNode('start', {
          choices: [
            { choice_id: 'ok', label: '好结局', next_node_id: 'end_ok' },
            { choice_id: 'stuck', label: '卡死分支', next_node_id: 'dead_node' },
          ],
        }),
        makeNode('end_ok', { is_ending: true }),
        makeNode('dead_node'),
      ],
    },
  ]);

  const res = checkStories(bundle);
  assert.ok(res.errors.some((e) => e.code === 'STORY_CYCLE_DETECTED' && e.entityId === 'sty.g1s1.cycle_story'));
  assert.ok(
    res.errors.some((e) => e.code === 'STORY_NO_ENDING_PATH' && e.entityId === 'sty.g1s1.cycle_story'),
  );
  assert.ok(
    res.errors.some(
      (e) => e.code === 'STORY_NO_ENDING_PATH' && e.entityId === 'sty.g1s1.dead_end_branch' && e.nodeId === 'dead_node',
    ),
  );
});

test('emits UNREACHABLE_STORY_NODE warning for orphan nodes while keeping errors empty', () => {
  const bundle = makeBundle([
    {
      story_id: 'sty.g1s1.with_orphan',
      island_id: 'isl.g1.acorn_forest',
      title: '含孤立节点',
      trigger_type: 'unit_intro',
      entry_node_id: 'n1',
      nodes: [
        makeNode('n1', { next_node_id: 'n2' }),
        makeNode('n2', { is_ending: true }),
        makeNode('orphan_draft', { is_ending: true }),
      ],
    },
  ]);

  const res = checkStories(bundle);
  assert.deepEqual(res.errors, []);
  assert.equal(res.warnings.length, 1);
  assert.equal(res.warnings[0].code, 'UNREACHABLE_STORY_NODE');
  assert.equal(res.warnings[0].nodeId, 'orphan_draft');
});

test('rejects ending node (is_ending=true) that also defines next_node_id or choices', () => {
  const bundle = makeBundle([
    {
      story_id: 'sty.g1s1.bad_ending_outgoing',
      island_id: 'isl.g1.acorn_forest',
      title: '终态含外链',
      trigger_type: 'unit_intro',
      entry_node_id: 'n1',
      nodes: [
        makeNode('n1', { is_ending: true, next_node_id: 'n2' }),
        makeNode('n2', { is_ending: true }),
      ],
    },
  ]);

  const res = checkStories(bundle);
  assert.ok(
    res.errors.some(
      (e) =>
        e.code === 'STORY_ENDING_HAS_OUTGOING' &&
        e.entityId === 'sty.g1s1.bad_ending_outgoing' &&
        e.nodeId === 'n1',
    ),
  );
});

test('schema requires speaker_id when speaker_type is companion', () => {
  const validator = createSchemaValidator();
  const loaded = readJsonFile(path.join(STARTER_PACK, 'stories', 'g1s1-starter-stories.json'));
  assert.equal(loaded.ok, true);

  const missingSpeakerId = structuredClone(loaded.data);
  const compNode = missingSpeakerId.stories[0].nodes.find((n) => n.speaker_type === 'companion');
  assert.ok(compNode);
  delete compNode.speaker_id;

  const errs = validator.validateDocument('story-chapter.schema.json', missingSpeakerId, 'stories/bad.json');
  assert.ok(errs.some((e) => e.message.includes('speaker_id')));
});

test('all 13 starter pack story nodes have exact 1-to-1 Hanzi-to-pinyin syllable parity', () => {
  const loaded = readJsonFile(path.join(STARTER_PACK, 'stories', 'g1s1-starter-stories.json'));
  assert.equal(loaded.ok, true);

  let nodeCount = 0;
  for (const story of loaded.data.stories) {
    for (const node of story.nodes) {
      nodeCount += 1;
      const hanChars = node.text.match(/[\u4e00-\u9fff]/g) || [];
      const syllables = String(node.pinyin_text || '')
        .trim()
        .split(/\s+/)
        .filter(Boolean);
      assert.equal(
        syllables.length,
        hanChars.length,
        `Story "${story.story_id}" node "${node.node_id}" has ${hanChars.length} Hanzi but ${syllables.length} pinyin syllables`,
      );
    }
  }
  assert.equal(nodeCount, 13);
});

