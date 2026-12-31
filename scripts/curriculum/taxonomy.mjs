// Compare a local upstream checkout to the small, offline pack authoring index.
// Only topic metadata is selected. No web access or upstream code execution.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { loadCourses } from './courses.mjs';

const source = fileURLToPath(new URL('../../content/extensions/', import.meta.url));
const lockPath = join(source, 'taxonomy.lock.json');
const refPath = join(source, 'references.json');
const encode = data => JSON.stringify(data, null, 2) + '\n';
const lock = JSON.parse(readFileSync(lockPath));
const fileDigest = data => createHash('sha256').update(data).digest('hex');
const licenseFile = new URL('../../app/assets/licenses/CC-BY-NC-4.0.txt', import.meta.url);
const prefixes = { math: 'cnm', english: 'cne', chinese: 'cnc', science: 'cns', morality: 'cnd' };
const common = { chinese: 'tongbian', english: 'pep', science: 'science', morality: 'morality' };
export const basisLabels = {
  hujiao: '沪教目录参考', legacy: '过渡目录', theme: '沪教主题参考',
  tongbian: '统编语文参考', pep: '人教英语主题', science: '科学主题', morality: '道德与法治主题',
};

export function verifyBlob(file, bytes) {
  const id = createHash('sha1').update('blob ' + bytes.length + '\0').update(bytes).digest('hex');
  assert.equal(id, lock.blobs[file], file + ' 与固定的上游版本不符');
}

function entriesFrom(files, subject) {
  const mapping = files['data/mappings/hujiao-' + subject + '.json'];
  assert.ok(mapping.subject === subject && mapping.stage === 'primary' && mapping.status === 'draft',
    '映射版本变更，需重新教研 ' + subject);
  return mapping.entries;
}

export function readTaxonomy(dir) {
  const files = {};
  for (const file of Object.keys(lock.blobs)) {
    const bytes = readFileSync(join(dir, file));
    verifyBlob(file, bytes);
    if (file.endsWith('.json')) files[file] = JSON.parse(bytes);
  }
  const math = entriesFrom(files, 'math');
  const english = entriesFrom(files, 'english');
  const mappings = { ...math, ...english };
  const topicList = files['data/topics.json'];
  const topics = new Map(topicList.map(t => [t.id, t]));
  assert.equal(topics.size, topicList.length);
  const index = {};
  // Entry order is a tie breaker within a unit, never the order of the units.
  for (const id of new Set([...Object.keys(mappings), ...topics.keys()])) {
    const t = topics.get(id);
    const subject = t.subject ?? 'math';
    const entry = mappings[id];
    if (!entry && (!Object.hasOwn(common, subject) || t.grade > 5 || t.external)) continue;
    const grade = entry?.grade ?? t.grade;
    const term = entry?.term ?? { 上: 1, 下: 2 }[t.semester];
    assert.ok(id.startsWith(prefixes[subject] + '_p') && !t.external && grade >= 1 && grade <= 5 &&
      [1, 2].includes(term), '来源条目不完整 ' + id);
    const provisional = entry?.note?.startsWith('provisional') ?? false;
    assert.equal(provisional, subject === 'math' && grade >= 3 && term === 2, '过渡册标识异常 ' + id);
    const basis = !entry ? common[subject] : subject === 'english' ? 'theme' : provisional ? 'legacy' : 'hujiao';
    const unit = entry?.unit ?? t.chapter.replace(/^[一二三四五]年级[上下]册 /, '');
    assert.ok(unit && basis && t.name && !/https?:|www\./i.test(unit + t.name), id);
    index[id] = {
      subject, basis, grade, term, unit, name: t.name,
      ...(entry?.chapter ? { chapter: entry.chapter } : {}),
      ...(entry?.note ? { note: entry.note } : {}),
      // Course standards are a separate upstream judgment, not evidence of a local edition.
      standards: (t.standards ?? []).map(({ id, confidence }) => ({ id, confidence })),
      hard: [], soft: [],
    };
  }
  for (const { topicId, prerequisiteId, strength } of files['data/dependencies.json']) {
    if (!Object.hasOwn(index, topicId)) continue;
    assert.ok(['hard', 'soft'].includes(strength) && topics.has(prerequisiteId), topicId);
    index[topicId][strength].push(prerequisiteId);
  }
  return index;
}

export function selectReferences(index, rows) {
  const used = new Set(rows.map(row => row.ref).filter(Boolean));
  for (const id of used) assert.ok(Object.hasOwn(index, id), '未知来源编号 ' + id);
  return Object.fromEntries(Object.entries(index).filter(([id]) => used.has(id)));
}

// Diagnostic prompts remain upstream. Compare locally after Unicode and
// punctuation normalization so minor formatting changes do not hide a copy.
export function checkOriginalPrompts(topics, rows) {
  const normalize = text => text.normalize('NFKC').replace(/[\s，。,！!？?]/gu, '').toLowerCase();
  const upstream = new Map(topics.map(t => [normalize(t.diagnostic_question?.question ?? ''), t.id]));
  let total = 0;
  for (const row of rows) {
    for (const [, prompt] of row.questions) {
      const match = upstream.get(normalize(prompt));
      assert.ok(!match, row.title + ' 题干与图谱诊断题相同 ' + match);
      total++;
    }
  }
  return total;
}

export function checkCoverage(index) {
  const totals = {};
  for (const [basis, count, units] of [
    ['hujiao', 171, 44], ['legacy', 24, 8], ['theme', 46, 13], ['pep', null, 35],
    ['tongbian', null, 80], ['science', null, 28], ['morality', null, 39],
  ]) {
    const entries = Object.values(index).filter(item => item.basis === basis);
    const chapters = new Set(entries.map(r => [r.grade, r.term, r.unit].join('/')));
    if (count !== null) assert.equal(entries.length, count, basis + ' 参考编号有遗漏');
    // Supplementary PEP topics cover a subset of the available chapters.
    if (basis === 'pep') assert.ok(chapters.size >= units, basis + ' 参考单元有遗漏');
    else assert.equal(chapters.size, units, basis + ' 参考单元有遗漏');
    totals[basis] = { references: entries.length, chapters: chapters.size };
  }
  return totals;
}

export function lockedReferences() {
  verifyBlob('LICENSE', readFileSync(licenseFile));
  const data = readFileSync(refPath);
  assert.equal(fileDigest(data), lock.referencesSha256, '教研索引漂移，需从锁定版本核对引用');
  const index = JSON.parse(data);
  checkCoverage(index);
  return index;
}

async function run() {
  const [, , action, dir] = process.argv;
  assert.ok(['--check', '--write'].includes(action) && dir && process.argv.length === 4,
    'Use node scripts/curriculum/taxonomy.mjs --check|--write <local cn-math-taxonomy checkout>');
  const index = readTaxonomy(dir);
  verifyBlob('LICENSE', readFileSync(licenseFile));
  const rows = await loadCourses();
  const refs = selectReferences(index, rows);
  const count = checkOriginalPrompts(JSON.parse(readFileSync(join(dir, 'data/topics.json'))), rows);
  console.log('PASS', count, 'original prompts compared to the upstream diagnostic prompts');
  const totals = checkCoverage(refs);
  const snapshot = encode(refs);
  if (action === '--write') {
    writeFileSync(refPath, snapshot);
    writeFileSync(lockPath, encode({ ...lock, referencesSha256: fileDigest(snapshot) }));
  } else {
    assert.equal(fileDigest(snapshot), fileDigest(readFileSync(refPath)), '本地教研索引与上游不符');
    lockedReferences();
  }
  console.log('PASS', lock.repository, lock.commit, Object.keys(refs).length, 'references', totals);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) await run();
