#!/usr/bin/env node
// Run from any directory. Builds are offline; verification does not modify app assets.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, renameSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { packagePack, verifySbp } from '../tools/content-kit/src/packager.mjs';
import { validatePack } from '../tools/content-kit/src/validate-pack.mjs';
import { compileGrade, revision } from './curriculum/lessons.mjs';
import { lockedReferences } from './curriculum/taxonomy.mjs';
import { checkHistory } from './curriculum/progress.mjs';
import { islands, subjects } from '../content/extensions/world.mjs';

const base = fileURLToPath(new URL('../', import.meta.url));
const source = join(base, 'content/extensions');
const assets = join(base, 'app/assets/grade_library');
const build = join(base, 'app/build/grade-packs');
const readJson = file => JSON.parse(readFileSync(file, 'utf8'));
const encode = data => JSON.stringify(data, null, 2) + '\n';
const { zipSync, unzipSync } = createRequire(join(base, 'tools/content-kit/package.json'))('fflate');
const references = lockedReferences();
const grades = [1, 2, 3, 4, 5];
const options = { packsRoot: join(base, 'content/packs'), generatedAt: revision + 'T00:00:00.000Z' };
const flag = process.argv[2];
assert.ok([undefined, '--check', '--refresh-pinyin'].includes(flag) && process.argv.length <= 3,
  'Use node scripts/build-grade-packs.mjs [--check | --refresh-pinyin]');
const rows = [];
for (const subject of Object.keys(subjects)) {
  const { default: courses } = await import('../content/extensions/courses/' + subject + '.mjs');
  assert.ok(courses.every(c => grades.includes(c.grade) && [1, 2].includes(c.term)), subject);
  rows.push(...courses.map(c => ({ ...c, subject })));
}
const domains = new Set(rows.map(r => r.domain).filter(Boolean));
assert.equal(domains.size, 7, '需覆盖全部七类综合素养');
for (const grade of grades) {
  for (const term of [1, 2]) {
    const termRows = rows.filter(r => r.grade === grade && r.term === term);
    for (const subject of Object.keys(subjects)) {
      assert.ok(termRows.filter(r => r.subject === subject).length >= 2,
        '分册缺课 ' + [grade, term, subject].join('/'));
    }
    assert.ok(termRows.some(r => r.mode === 'boss_beam_battle'), '缺少守护者关卡');
  }
}
assert.equal(new Set(rows.map(r => r.ref).filter(Boolean)).size, Object.keys(references).length,
  '引用目录与真实使用的条目不符');
assert.equal(rows.filter(r => r.ref).length, Object.keys(references).length, '同一主题重复计数');
assert.equal(new Set(rows.flatMap(r => r.questions.map(q => q[0]))).size, 11);
const readingsFile = join(source, 'pinyin.json');
const needed = new Set();
for (const grade of [1, 2]) {
  compileGrade(grade, rows, references, text => { needed.add(text); return undefined; });
}
if (flag === '--refresh-pinyin') {
  mkdirSync(build, { recursive: true });
  const work = mkdtempSync(join(build, 'pinyin-'));
  const input = join(work, 'phrases.json');
  const output = join(work, 'readings.json');
  writeFileSync(input, encode([...needed].sort()));
  execFileSync('python3', ['-B', join(base, 'scripts/curriculum/pinyin.py'), input, output],
    { stdio: 'inherit' });
  const readings = readJson(output);
  assert.deepEqual(Object.keys(readings).sort(), [...needed].sort());
  writeFileSync(readingsFile, encode(readings));
  console.log('Generated ' + needed.size + ' readings. Review before building.');
  process.exit(0);
}
const readings = readJson(readingsFile);
assert.deepEqual(Object.keys(readings).sort(), [...needed].sort(), '更新教案后请重新核对拼音字典');
const pinyinFor = text => {
  assert.ok(readings[text]?.trim(), '未注音 ' + text);
  return readings[text];
};

function check(result, op) {
  if (!(result.ok ?? result.valid) || result.warnings.length) {
    throw new Error(op + ': ' + JSON.stringify([...result.errors, ...result.warnings].slice(0, 8)));
  }
}

// Each clean tree is isolated. Leftover JSON must never enter another edition.
mkdirSync(build, { recursive: true });
const work = mkdtempSync(join(build, 'source-'));
const output = new Map();
const packs = [];
for (const grade of grades) {
  const { manifest, documents } = compileGrade(grade, rows, references, pinyinFor);
  checkHistory({ manifest, documents });
  const { pack_id, title, version, description } = manifest;
  const packDir = join(work, pack_id);
  for (const [file, document] of Object.entries(documents)) {
    const path = join(packDir, file);
    mkdirSync(join(path, '..'), { recursive: true });
    writeFileSync(path, JSON.stringify(document) + '\n');
  }
  check(validatePack(packDir, options), 'validate ' + pack_id);
  const filename = pack_id + '.sbp';
  const archivePath = join(work, filename);
  const result = packagePack(packDir, archivePath, options);
  check(result, 'package ' + pack_id);
  // Normalize only the timestamp in the ZIP container. The actual content
  // and integrity manifest come entirely from content-kit.
  const files = unzipSync(readFileSync(archivePath));
  const bytes = Buffer.from(zipSync(files, { level: 6, mtime: new Date(2026, 11, 31, 0, 0, 0) }));
  writeFileSync(archivePath, bytes);
  check(verifySbp(archivePath, options), 'verify-sbp ' + pack_id);
  const { units, kps, questions, dungeons, videos, materials } = result.stats;
  for (const count of [kps, dungeons, videos, materials]) assert.equal(count, units, pack_id);
  assert.ok(questions >= units * 4);
  const sha256 = createHash('sha256').update(bytes).digest('hex');
  packs.push({ pack_id, title, version, grade, island: islands[grade - 1].name,
    description, units, questions, file: filename, size_bytes: bytes.length, sha256 });
  output.set(filename, bytes);
  console.log('PASS', pack_id, units + ' lessons', questions + ' questions', bytes.length + ' bytes', sha256);
}
output.set('catalog.json', Buffer.from(encode({ schema_version: 1, packs })));
if (flag === '--check') {
  assert.deepEqual(readdirSync(assets).sort(), [...output.keys()].sort(), '资源清单不一致');
  for (const [file, expected] of output) {
    const path = join(assets, file);
    assert.ok(readFileSync(path).equals(expected), '内容漂移 ' + file);
    if (file.endsWith('.sbp')) check(verifySbp(path, options), 'asset ' + file);
  }
} else {
  mkdirSync(assets, { recursive: true });
  for (const [file, data] of output) {
    const path = join(assets, file);
    const temp = join(work, 'export-' + file);
    writeFileSync(temp, data);
    renameSync(temp, path);
  }
}
console.log('PASS', rows.length + ' units / 10 semesters / 7 literacy domains / 11 question types');
console.log('Review sources:', work);
