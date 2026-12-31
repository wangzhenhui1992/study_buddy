import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { chapterLabel, readingOrder, sourceFor } from './chapters.mjs';
import { checkCoverage, checkOriginalPrompts, lockedReferences, selectReferences, verifyBlob } from './taxonomy.mjs';
import { checkHistory, lessonIdentities } from './progress.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const { unzipSync } = createRequire(join(root, 'tools/content-kit/package.json'))('fflate');
const assets = join(root, 'app/assets/grade_library');

test('diagnostic prompts stay outside the children’s activities', () => {
  const sample = [{ id: 'sample', diagnostic_question: { question: '猜猜这是什么？' } }];
  const read = prompt => checkOriginalPrompts(sample, [{ title:'sample', questions:[['single', prompt]] }]);
  assert.throws(() => read(' 猜猜，这是什么? '), /诊断题相同/);
  assert.equal(read('哪一件物品能帮助米粒？'), 1);
});

test('unverified blobs, missing IDs and invalid subjects or terms cannot be published', () => {
  assert.throws(() => verifyBlob('data/topics.json', Buffer.from('[]')), /固定/);
  assert.throws(() => selectReferences({}, [{ ref: 'cnm_missing' }]), /未知/);
  const row = { grade: 3, term: 2, subject: 'math', ref: 'cnm_p090' };
  const src = { grade: 3, term: 2, subject: 'math', unit: '一、复习与提高', basis: 'legacy' };
  const index = { [row.ref]: src };
  assert.equal(sourceFor(row, index), src);
  assert.equal(chapterLabel(src), '过渡目录 · 一、复习与提高');
  assert.equal(chapterLabel(sourceFor({ subject: 'english' }, index)), '原创拓展');
  assert.throws(() => sourceFor({ ...row, grade: 4 }, index), /册次/);
  assert.throws(() => sourceFor({ ...row, subject: 'literacy' }, index), /学科/);
  assert.throws(() => sourceFor(row, { [row.ref]: { ...src, basis: 'hujiao' } }), /过渡/);
});

test('authoring numbers are stable even if a Unit or a hard prerequisite is reordered', () => {
  const row = { subject: 'english', grade: 3, term: 1 };
  const lessons = ['a','b','c'].map((ref, i) => ({ ...row, number: i + 10, ref }));
  const source = { ...row, basis: 'theme', unit: '2 Example', hard: [] };
  const index = {
    a: { ...source, unit: '10 Another' }, b: { ...source, hard: ['c'] }, c: source,
  };
  assert.deepEqual(readingOrder(lessons, index).map(r => r.number), [12,11,10]);
  assert.deepEqual(lessons.map(r => r.number), [10,11,12]);
  assert.throws(() => readingOrder(lessons, { ...index, c: { ...source, hard: ['b'] } }), /成环/);
});

function unpack(grade) {
  const files = unzipSync(readFileSync(join(assets, 'sh-2026-g' + grade + '-voyage.sbp')));
  const documents = Object.fromEntries(['pack.manifest.json', 'curriculum.json',
    'questions/voyage.json', 'dungeons/voyage.json'].map(name =>
    [name, JSON.parse(new TextDecoder().decode(files[name]))]));
  return { manifest: documents['pack.manifest.json'], documents };
}

test('all previously released identities, 154 stages and 720 answers are retained', () => {
  const records = [1, 2, 3, 4, 5].flatMap(g => Object.values(checkHistory(unpack(g))));
  assert.equal(records.length, 154);
  assert.equal(records.reduce((n, [count]) => n + count, 0), 720);
  const { documents } = unpack(1);
  const frozen = lessonIdentities(documents);
  documents['questions/voyage.json'].questions[0].answer.value = 'unrelated';
  assert.throws(() => lessonIdentities(documents, frozen), /稳定编号/);
});

test('an independently installed pack has a valid reading order and all reference IDs are reachable', () => {
  const refs = lockedReferences();
  const seen = new Set();
  const stats = checkCoverage(refs);
  assert.equal(stats.hujiao.references + stats.legacy.references, 195);
  assert.equal(stats.theme.references, 46);
  for (const grade of [1,2,3,4,5]) {
    const { documents, manifest } = unpack(grade);
    assert.equal(manifest.version, '1.1.0');
    assert.ok(manifest.authors.some(a => a.includes('肖杨') && a.includes('CC BY-NC 4.0')));
    const units = documents['curriculum.json'].units;
    const completed = new Map();
    for (const [i, u] of units.entries()) {
      assert.equal(u.order, i+1);
      assert.equal(u.grade, grade);
      const kp = u.knowledge_points[0];
      const ref = kp.external_refs[0]?.ref_id;
      const src = sourceFor({ subject: u.subject, grade, term: Number(u.semester[1]), ref }, refs);
      assert.equal(u.textbook_chapter_ref, chapterLabel(src));
      assert.equal(u.textbook_variant === 'hujiao_legacy', src?.basis === 'legacy');
      assert.equal(kp.external_refs.length, src ? 1 : 0);
      for (const [kind, ids] of [['hard', kp.prerequisites], ['soft', kp.soft_prerequisites]]) {
        const prior = (src?.[kind] ?? []).filter(id => completed.has(id)).map(id => completed.get(id));
        assert.deepEqual(ids.toSorted(), prior.toSorted());
      }
      if (ref) {
        assert.equal(kp.external_refs[0].source, 'cn-math-taxonomy');
        assert.ok(!seen.has(ref), ref);
        seen.add(ref);
        completed.set(ref, kp.kp_id);
      }
    }
  }
  assert.deepEqual(seen, new Set(Object.keys(refs)));
  const partial = { ...refs };
  delete partial.cnm_p090;
  assert.throws(() => checkCoverage(partial), /遗漏/);
});
