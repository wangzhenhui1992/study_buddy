import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { chapterLabel, readingOrder, sourceFor, validateSchoolNotes } from './chapters.mjs';
import { checkCoverage, checkOriginalPrompts, lockedReferences, selectReferences, verifyBlob } from './taxonomy.mjs';
import { checkHistory, lessonIdentities } from './progress.mjs';
import { loadCourses } from './courses.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const { unzipSync } = createRequire(join(root, 'tools/content-kit/package.json'))('fflate');
const assets = join(root, 'app/assets/grade_library');

test('the school list has two offline notes per grade without markup or links', () => {
  const notes = Object.fromEntries([1, 2, 3, 4, 5].map(i => [i, ['上册', '下册']]));
  validateSchoolNotes(notes);
  assert.throws(() => validateSchoolNotes({ ...notes, 3: ['只写上册'] }), /上下册/);
  for (const text of ['', 'https://example.invalid', 'WWW.EXAMPLE.ORG', 'example.org', '<img>']) {
    assert.throws(() => validateSchoolNotes({ ...notes, 4: ['上册', text] }), /纯文本/);
  }
  delete notes[5];
  assert.throws(() => validateSchoolNotes(notes), /五个年级/);
});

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
  assert.equal(chapterLabel(null, '江边观察'), '课外探索 · 江边观察');
  assert.throws(() => chapterLabel(src, '江边观察'), /来源冲突/);
  assert.throws(() => chapterLabel(null, '  '), /为空/);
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

test('v1.0 and v1.1 identities, 492 stages and 2149 answers are retained', () => {
  const records = [1, 2, 3, 4, 5].flatMap(g => Object.values(checkHistory(unpack(g))));
  assert.equal(records.length, 492);
  assert.equal(records.reduce((n, [count]) => n + count, 0), 2149);
  const { documents } = unpack(1);
  const frozen = lessonIdentities(documents);
  documents['questions/voyage.json'].questions[0].answer.value = 'unrelated';
  assert.throws(() => lessonIdentities(documents, frozen), /稳定编号/);
  const book = unpack(3);
  const point = book.documents['curriculum.json'].units[0].knowledge_points[0];
  point.prerequisites.push('new_gate');
  assert.throws(() => checkHistory(book), /稳定编号/);
  point.prerequisites.pop();
  point.external_refs[0].ref_id = 'different_topic';
  assert.throws(() => checkHistory(book), /稳定编号/);
});

test('an independently installed pack has a valid reading order and all reference IDs are reachable', async () => {
  const refs = lockedReferences();
  const rows = await loadCourses();
  const sourceRows = new Map(rows.map(row =>
    [['sh54', 'g' + row.grade, 's' + row.term, row.subject, 'u' + row.number].join('.'), row]));
  const guide = JSON.parse(readFileSync(join(root, 'content/extensions/edition-guide.json')));
  const { packs } = JSON.parse(readFileSync(join(assets, 'catalog.json')));
  validateSchoolNotes(guide);
  const seen = new Set();
  const stats = checkCoverage(refs);
  assert.equal(stats.hujiao.references + stats.legacy.references, 195);
  assert.equal(stats.theme.references, 46);
  assert.ok(stats.pep.references >= 54);
  assert.ok(stats.pep.chapters >= 35);
  for (const grade of [1,2,3,4,5]) {
    const { documents, manifest } = unpack(grade);
    assert.equal(manifest.version, '1.2.0');
    assert.equal(Object.hasOwn(manifest, 'school_notes'), false);
    assert.deepEqual(packs.find(p => p.grade === grade)?.school_notes, guide[grade]);
    assert.ok(manifest.authors.some(a => a.includes('肖杨') && a.includes('CC BY-NC 4.0')));
    const units = documents['curriculum.json'].units;
    const completed = new Map();
    for (const [i, u] of units.entries()) {
      assert.equal(u.order, i+1);
      assert.equal(u.grade, grade);
      const kp = u.knowledge_points[0];
      const ref = kp.external_refs[0]?.ref_id;
      const src = sourceFor({ subject: u.subject, grade, term: Number(u.semester[1]), ref }, refs);
      const row = sourceRows.get(u.unit_id);
      assert.equal(row.ref, ref);
      assert.equal(u.textbook_chapter_ref, chapterLabel(src, row.collection));
      // The edition field describes the grade/term. An original exercise in
      // the same book has no mapped chapter and no textbook reference.
      const transition = u.subject === 'math' && grade >= 3 && u.semester === 's2';
      assert.equal(u.textbook_variant === 'hujiao_legacy', transition);
      if (src) assert.equal(src.basis === 'legacy', transition);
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
  const withoutReaders = Object.fromEntries(Object.entries(refs).filter(([, r]) => r.basis !== 'pep'));
  assert.throws(() => checkCoverage(withoutReaders), /pep 参考单元有遗漏/);
});
