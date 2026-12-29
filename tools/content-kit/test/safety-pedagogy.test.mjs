import assert from 'node:assert/strict';
import path from 'node:path';
import test from 'node:test';
import { checkSafetyAndPedagogy } from '../src/safety-pedagogy.mjs';
import { readJsonFile, REPO_ROOT } from '../src/utils.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

function loadStarterBundle() {
  const load = (rel) => ({ file: rel, data: readJsonFile(path.join(STARTER_PACK, rel)).data });
  return {
    manifest: load('pack.manifest.json'),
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

test('starter pack passes all safety, pedagogy, and video timeline checks with zero errors or warnings', () => {
  const res = checkSafetyAndPedagogy(loadStarterBundle(), STARTER_PACK);
  assert.deepEqual(res.errors, []);
  assert.deepEqual(res.warnings, []);
});

test('blocks external URL and path traversal in runtime content pack', () => {
  const bundle = loadStarterBundle();
  bundle.curriculum.data.units[0].knowledge_points[0].external_refs[0].note =
    '请访问 https://example.com 查看';
  bundle.questions[0].data.questions[1].prompt.media.path = 'assets/../secret.webp';

  const res = checkSafetyAndPedagogy(bundle);
  assert.ok(res.errors.some((e) => e.code === 'CHILD_SAFETY_URL'));
  assert.ok(res.errors.some((e) => e.code === 'PATH_TRAVERSAL'));
});

test('blocks L1/L2 spoiler flag and direct answer-revealing phrasing in hint_ladder', () => {
  const bundle = loadStarterBundle();
  bundle.questions[0].data.questions[0].hint_ladder[0].reveals_final_answer = true;
  bundle.questions[0].data.questions[1].hint_ladder[1].text = '不用算啦，正确答案是 7，直接选 B！';

  const res = checkSafetyAndPedagogy(bundle);
  assert.ok(res.errors.some((e) => e.code === 'HINT_SPOILER_FLAG' && e.hintLevel === 1));
  assert.ok(res.errors.some((e) => e.code === 'HINT_SPOILER_TEXT' && e.hintLevel === 2));
});

test('emits LOW_GRADE_READABILITY warning for long G1-G2 prompt without pinyin_text', () => {
  const bundle = loadStarterBundle();
  const q = bundle.questions[0].data.questions[0];
  q.grade = 1;
  delete q.prompt.pinyin_text;
  q.prompt.text =
    '小狐狸今天早上背着书包穿过长长的森林小路去小河边捡了许多亮晶晶的松果并且想请小朋友仔细地算一算一共捡了多少颗呢';

  const res = checkSafetyAndPedagogy(bundle);
  assert.deepEqual(res.errors, []);
  assert.ok(res.warnings.some((w) => w.code === 'LOW_GRADE_READABILITY'));
});

test('blocks video storyboard timeline gap and on_screen_text overflow', () => {
  const bundle = loadStarterBundle();
  const video = bundle.videos[0].data.videos[0];
  video.scenes[1].start_sec = 22; // gap from 18 -> 22
  video.scenes[0].on_screen_text = '这是一句远远超出十四字屏幕限制的超长字幕文案用来测试拦截';

  const res = checkSafetyAndPedagogy(bundle);
  assert.ok(res.errors.some((e) => e.code === 'VIDEO_TIMELINE_MISMATCH' && e.sceneId === 'sc02'));
  assert.ok(res.errors.some((e) => e.code === 'VIDEO_SCREEN_TEXT_OVERFLOW' && e.sceneId === 'sc01'));
});
