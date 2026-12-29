import assert from 'node:assert/strict';
import path from 'node:path';
import test from 'node:test';
import { checkReferences, loadDependencyIndices } from '../src/ref-checker.mjs';
import { readJsonFile, REPO_ROOT } from '../src/utils.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

function loadStarterBundle() {
  const load = (rel) => ({ file: rel, data: readJsonFile(path.join(STARTER_PACK, rel)).data });
  return {
    curriculum: load('curriculum.json'),
    materials: [load('materials/g1s1-starter-materials.json')],
    questions: [load('questions/g1s1-starter-questions.json')],
    dungeons: [load('dungeons/g1s1-starter-dungeons.json')],
    videos: [load('videos/g1s1-math-u1-add10-video.json')],
    gamification: [load('gamification/starter-catalog.json')],
    stories: [load('stories/g1s1-starter-stories.json')],
    shopForge: [load('shop_forge/g1s1-starter-shop-forge.json')],
  };
}

test('passes golden starter pack with zero dangling refs and accurate entity stats', () => {
  const res = checkReferences(loadStarterBundle());
  assert.deepEqual(res.errors, []);
  assert.equal(res.stats.units, 4);
  assert.equal(res.stats.kps, 5);
  assert.equal(res.stats.materials, 2);
  assert.equal(res.stats.questions, 8);
  assert.equal(res.stats.dungeons, 4);
  assert.equal(res.stats.videos, 1);
  assert.equal(res.stats.islands, 1);
  assert.equal(res.stats.stories, 4);
  assert.equal(res.stats.forgeRecipes, 5);
  assert.equal(res.stats.shopItems, 9);
  assert.equal(res.stats.rewards, 19);
  assert.equal(res.stats.companions, 3);
});

test('detects dangling kp_id, question_id, and reward_id references', () => {
  const bundle = loadStarterBundle();
  bundle.questions[0].data.questions[0].kp_ids.push('sh54.g1.s1.math.u99.kp99');
  bundle.dungeons[0].data.dungeons[0].challenge_source.question_ids.push('q.g1s1.math.missing_999');
  bundle.dungeons[0].data.dungeons[0].rewards.guaranteed_drops.push('rew.badge.nonexistent');

  const res = checkReferences(bundle);
  const targets = res.errors.filter((e) => e.code === 'DANGLING_REFERENCE').map((e) => e.targetId);
  assert.ok(targets.includes('sh54.g1.s1.math.u99.kp99'));
  assert.ok(targets.includes('q.g1s1.math.missing_999'));
  assert.ok(targets.includes('rew.badge.nonexistent'));
});

test('detects duplicate entity IDs within the same pack', () => {
  const bundle = loadStarterBundle();
  const dup = structuredClone(bundle.questions[0].data.questions[0]);
  bundle.questions[0].data.questions.push(dup);

  const res = checkReferences(bundle);
  assert.ok(res.errors.some((e) => e.code === 'DUPLICATE_ENTITY_ID' && e.entityId === dup.question_id));
});

test('detects answer mismatches across single_choice, sorting_buckets, multi_choice, ordering, and spot_and_tap', () => {
  const bundle = loadStarterBundle();
  // Break single_choice_visual
  bundle.questions[0].data.questions[1].answer.value = 'Z';
  // Break sorting_buckets
  bundle.questions[0].data.questions[7].answer.value.it_banana = 'unknown_bucket';
  // Add malformed multi_choice_visual, ordering_sequence, and spot_and_tap
  bundle.questions[0].data.questions.push(
    {
      question_id: 'q.g1s1.math.bad_multi',
      kp_ids: ['sh54.g1.s1.math.u01.kp01'],
      gameplay_type: 'multi_choice_visual',
      interaction: { options: [{ id: 'A', label: '1' }, { id: 'B', label: '2' }] },
      answer: { value: ['A', 'X'] },
      error_diagnosis: [],
    },
    {
      question_id: 'q.g1s1.math.bad_order',
      kp_ids: ['sh54.g1.s1.math.u01.kp01'],
      gameplay_type: 'ordering_sequence',
      interaction: { sequence_items: [{ item_id: 's1', label: '1' }, { item_id: 's2', label: '2' }] },
      answer: { value: ['s1', 's1'] },
      error_diagnosis: [],
    },
    {
      question_id: 'q.g1s1.math.bad_spot',
      kp_ids: ['sh54.g1.s1.math.u01.kp01'],
      gameplay_type: 'spot_and_tap',
      interaction: { hotspots: [{ hotspot_id: 'h1', label: 'a', x_pct: 10, y_pct: 10, radius_pct: 5 }] },
      answer: { value: ['h_missing'] },
      error_diagnosis: [],
    },
  );

  const res = checkReferences(bundle);
  const mismatchedIds = new Set(res.errors.filter((e) => e.code === 'ANSWER_MISMATCH').map((e) => e.entityId));
  assert.ok(mismatchedIds.has('q.g1s1.math.u01_kp02_001'));
  assert.ok(mismatchedIds.has('q.g1s1.literacy.u01_kp01_001'));
  assert.ok(mismatchedIds.has('q.g1s1.math.bad_multi'));
  assert.ok(mismatchedIds.has('q.g1s1.math.bad_order'));
  assert.ok(mismatchedIds.has('q.g1s1.math.bad_spot'));
});

test('supports declared dependency pack index resolution under packsRoot', () => {
  const packsRoot = path.join(REPO_ROOT, 'content', 'packs');
  const depRes = loadDependencyIndices(['sh-2026-g1s1-starter'], packsRoot);
  assert.deepEqual(depRes.errors, []);

  // An extension pack referencing starter pack reward & companion IDs
  const extBundle = {
    curriculum: {
      file: 'curriculum.json',
      data: {
        units: [
          {
            unit_id: 'sh54.g1.s1.math.u02',
            knowledge_points: [
              { kp_id: 'sh54.g1.s1.math.u02.kp01', prerequisites: ['sh54.g1.s1.math.u01.kp01'] },
            ],
          },
        ],
      },
    },
    materials: [],
    questions: [],
    dungeons: [
      {
        file: 'dungeons/d.json',
        data: {
          dungeons: [
            {
              dungeon_id: 'dng.g1s1.math.u02_stage',
              unit_id: 'sh54.g1.s1.math.u02',
              kp_ids: ['sh54.g1.s1.math.u02.kp01'],
              unlock_rule: { mode: 'always_open' },
              challenge_source: { mode: 'dynamic_mistakes' },
              rewards: { guaranteed_drops: ['rew.pet_snack.honey_pinecone'] },
            },
          ],
        },
      },
    ],
    videos: [],
    gamification: [],
  };

  // Without externalIndex it fails; with externalIndex it passes
  assert.ok(checkReferences(extBundle, null).errors.some((e) => e.code === 'DANGLING_REFERENCE'));
  assert.deepEqual(checkReferences(extBundle, depRes.index).errors, []);
});
