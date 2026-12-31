import assert from 'node:assert/strict';
import { basisLabels } from './taxonomy.mjs';

const areas = ['hujiao', 'legacy', 'theme', 'pep', 'tongbian', 'science', 'morality', 'original'];

export function sourceFor(row, references) {
  const { ref, grade, term, subject } = row;
  if (ref == null) return null;
  const src = Object.hasOwn(references, ref) && references[ref];
  assert.ok(src && src.grade === grade && src.term === term, '图谱册次不符 ' + ref);
  const area = ['science', 'morality'].includes(src.subject) ? 'literacy' : src.subject;
  assert.ok(subject === area, '图谱学科不符 ' + ref);
  if (subject === 'math') {
    assert.equal(src.basis, grade >= 3 && term === 2 ? 'legacy' : 'hujiao', '过渡册误标 ' + ref);
  }
  if (src.basis === 'theme') assert.ok([3, 4].includes(grade) && term === 1, '英语册次不符 ' + ref);
  assert.ok(Object.hasOwn(basisLabels, src.basis) && src.unit, '图谱单元缺失 ' + ref);
  return src;
}

export function chapterLabel(src) {
  if (!src) return '原创拓展';
  const chapter = src.basis === 'theme' ? 'Unit ' + src.unit : src.unit;
  return basisLabels[src.basis] + ' · ' + chapter;
}

export function editionNote(subject, grade) {
  const note = {
    math: grade >= 3 ? '上册参考沪教新版目录，下册仅按旧版过渡目录定位。' : '上下册参考沪教新版单元目录。',
    english: grade <= 2 ? '尚无本册沪教映射，提供原创启蒙活动。'
      : grade === 5 ? '图谱无五年级沪教落点，提供人教英语主题与原创拓展。'
      : '上册仅作沪教单元主题对照，词表和语法可能不同。下册为人教英语主题与原创拓展。',
    chinese: '参考统编语文通用单元与能力，使用原创例句和短文。',
    literacy: '参考教科版科学、统编道德与法治主题，另含原创探索活动。',
  };
  return note[subject] + '知识点映射供参考，学校用书待核。';
}

function unitNumber(unit) {
  if (!unit) return Infinity;
  const digits = /^第?(\d+)/.exec(unit);
  if (digits) return Number(digits[1]);
  return /^[一二三四五六七八九十]、/.test(unit) ? '〇一二三四五六七八九十'.indexOf(unit[0]) : Infinity;
}

// Preserve game progression separately. Unit order may differ from the immutable
// lesson number, the chapter order of the original topic or the JSON key order.
export function readingOrder(rows, references) {
  const positions = new Map(Object.keys(references).map((key, i) => [key, i]));
  const byChapter = new Map();
  for (const row of rows) {
    const src = sourceFor(row, references);
    const key = [row.term, row.subject, src?.basis, src?.unit].join('/');
    if (!byChapter.has(key)) {
      byChapter.set(key, {
        term: row.term, area: areas.indexOf(src?.basis ?? 'original'),
        number: unitNumber(src?.unit), lessons: [],
      });
    }
    byChapter.get(key).lessons.push(row);
  }
  const chapters = [...byChapter.values()].sort((a, b) =>
    a.term - b.term || a.area - b.area || a.number - b.number);
  const order = [];
  for (const chapter of chapters) {
    const pending = chapter.lessons.sort((a, b) => positions.get(a.ref) - positions.get(b.ref) ||
      a.number - b.number);
    while (pending.length) {
      const remaining = new Set(pending.map(r => r.ref));
      const ready = pending.findIndex(row => !references[row.ref]?.hard.some(id => remaining.has(id)));
      assert.notEqual(ready, -1, '单元内先修成环 ' + [...remaining].join(','));
      order.push(pending.splice(ready, 1)[0]);
    }
  }
  return order;
}
