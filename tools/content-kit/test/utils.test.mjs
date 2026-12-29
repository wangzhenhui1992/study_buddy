import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import {
  DEFAULT_SCHEMAS_DIR,
  isIgnoredFile,
  normalizeSafeRelativePath,
  readJsonFile,
  resolveInsideRoot,
  sha256Prefixed,
} from '../src/utils.mjs';

test('normalizeSafeRelativePath accepts clean POSIX and backslash relative paths', () => {
  assert.deepEqual(normalizeSafeRelativePath('materials/g1.json'), {
    ok: true,
    normalized: 'materials/g1.json',
  });
  assert.deepEqual(normalizeSafeRelativePath('assets\\images\\a.webp'), {
    ok: true,
    normalized: 'assets/images/a.webp',
  });
});

test('normalizeSafeRelativePath rejects traversal, absolute, drive, empty, and NUL paths', () => {
  for (const bad of [
    '',
    '/etc/passwd',
    'C:\\windows\\win.ini',
    '../secret.json',
    'assets/../secret.webp',
    './curriculum.json',
    'materials//a.json',
    'bad\0name.json',
  ]) {
    const res = normalizeSafeRelativePath(bad);
    assert.equal(res.ok, false, `Expected rejection for: ${bad}`);
  }
});

test('resolveInsideRoot resolves strictly within rootDir', () => {
  const root = '/tmp/example-pack';
  const ok = resolveInsideRoot(root, 'questions/q1.json');
  assert.equal(ok.ok, true);
  assert.equal(ok.absPath, path.resolve(root, 'questions/q1.json'));
  assert.equal(resolveInsideRoot(root, '../../etc/passwd').ok, false);
});

test('sha256Prefixed returns deterministic sha256:<64-hex> digest', () => {
  const digest = sha256Prefixed('study-buddy');
  assert.match(digest, /^sha256:[a-f0-9]{64}$/);
  assert.equal(digest, sha256Prefixed(Buffer.from('study-buddy', 'utf8')));
});

test('readJsonFile parses valid JSON and reports syntax/missing errors cleanly', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-utils-'));
  try {
    const goodPath = path.join(tmpDir, 'good.json');
    fs.writeFileSync(goodPath, '{"ok":true}', 'utf8');
    const good = readJsonFile(goodPath);
    assert.equal(good.ok, true);
    assert.deepEqual(good.data, { ok: true });

    const badPath = path.join(tmpDir, 'bad.json');
    fs.writeFileSync(badPath, '{broken', 'utf8');
    assert.equal(readJsonFile(badPath).ok, false);
    assert.equal(readJsonFile(path.join(tmpDir, 'missing.json')).ok, false);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('DEFAULT_SCHEMAS_DIR points to repository content-spec/schemas and isIgnoredFile works', () => {
  assert.equal(fs.existsSync(path.join(DEFAULT_SCHEMAS_DIR, 'common.schema.json')), true);
  assert.equal(isIgnoredFile('.DS_Store'), true);
  assert.equal(isIgnoredFile('curriculum.json'), false);
});
