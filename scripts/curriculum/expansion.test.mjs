import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { loadCourses } from './courses.mjs';
import { kinds } from './questions.mjs';
import { lockedReferences } from './taxonomy.mjs';

const previous = JSON.parse(readFileSync(
  new URL('../../content/extensions/progress-v1.1.json', import.meta.url)));
const history = new Set(Object.values(previous).flatMap(pack => Object.keys(pack.lessons)));
const unit = row => ['sh54', 'g' + row.grade, 's' + row.term, row.subject, 'u' + row.number].join('.');
const courses = await loadCourses();
const additions = courses.filter(row => !history.has(unit(row)));

test('all ten books add both subject workshops and field notes, with extra third-grade math', () => {
  const size = rows => new Set(rows.map(r => [r.grade, r.term, r.subject].join('/'))).size;
  const field = additions.filter(r => r.collection);
  assert.equal(size(additions.filter(r => !r.collection)), 40);
  assert.equal(size(field), 40);
  assert.ok(field.length >= 120 && field.every(r => !r.ref));
  assert.ok(additions.length >= 240);
  assert.ok(additions.filter(r => r.grade === 3 && r.term === 2 && r.subject === 'math').length >= 20);
  assert.equal(new Set(additions.map(r => r.domain).filter(Boolean)).size, 7);
  assert.deepEqual(new Set(additions.flatMap(r => r.questions.map(q => q[0]))), new Set(Object.keys(kinds)));
  const refs = lockedReferences();
  const newlyMapped = additions.filter(r => r.ref).map(r => refs[r.ref]);
  assert.ok(newlyMapped.length >= 70);
  assert.equal(new Set(newlyMapped).size, newlyMapped.length);
  assert.equal(new Set(newlyMapped.filter(r => r.basis === 'pep').map(r => r.grade + '/' + r.term)).size, 6);
});

test('added lessons give distinct, short prompts and previews for small screens', () => {
  const seen = new Set();
  for (const row of [...courses.filter(r => history.has(unit(r))), ...additions]) {
    const id = unit(row);
    const added = !history.has(id);
    for (const text of [row.title, ...row.questions.map(q => q[1])]) {
      const key = row.grade + '/' + text.replaceAll(/\s/gu, '');
      if (added) assert.ok(!seen.has(key), id + ' 重复 ' + text);
      seen.add(key);
    }
    if (!added) continue;
    const early = row.grade <= 2;
    assert.ok([...row.title].length <= 10, id);
    assert.equal(row.cards.length, 4, id);
    for (const [heading, text] of row.cards) {
      assert.ok([...heading].length <= 10, id + ' ' + heading);
      assert.ok([...text].length <= (early ? 35 : 55), id + ' ' + text);
    }
    assert.ok(row.questions.length >= 5, id);
    for (const [, text] of row.questions) {
      assert.ok([...text].length <= (early ? 25 : 60), id + ' ' + text);
    }
  }
});
