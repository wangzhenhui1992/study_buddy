import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { REPO_ROOT } from '../src/utils.mjs';
import { validatePack } from '../src/validate-pack.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

function copyDir(src, dst) {
  fs.cpSync(src, dst, { recursive: true });
}

test('validates golden starter pack end-to-end with valid=true and exact stats', () => {
  const res = validatePack(STARTER_PACK);
  assert.equal(res.valid, true, JSON.stringify(res.errors, null, 2));
  assert.equal(res.pack_id, 'sh-2026-g1s1-starter');
  assert.equal(res.version, '1.0.0');
  assert.deepEqual(res.errors, []);
  assert.deepEqual(res.warnings, []);
  assert.equal(res.stats.units, 4);
  assert.equal(res.stats.kps, 5);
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

test('fails cleanly when a manifest-declared file is missing or pack_id mismatches', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-val-'));
  try {
    const packCopy = path.join(tmpDir, 'bad-pack');
    copyDir(STARTER_PACK, packCopy);

    // Delete declared material file
    fs.rmSync(path.join(packCopy, 'materials', 'g1s1-starter-materials.json'));

    // Tamper pack_id in curriculum.json
    const curPath = path.join(packCopy, 'curriculum.json');
    const cur = JSON.parse(fs.readFileSync(curPath, 'utf8'));
    cur.pack_id = 'sh-2026-other-pack';
    fs.writeFileSync(curPath, JSON.stringify(cur, null, 2), 'utf8');

    const res = validatePack(packCopy);
    assert.equal(res.valid, false);
    assert.ok(res.errors.some((e) => e.code === 'MISSING_DECLARED_FILE'));
    assert.ok(res.errors.some((e) => e.code === 'PACK_ID_MISMATCH'));
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('fails when pack directory or manifest is missing', () => {
  const resMissing = validatePack('/tmp/definitely-does-not-exist-sb-pack');
  assert.equal(resMissing.valid, false);
  assert.ok(resMissing.errors.some((e) => e.code === 'PACK_DIR_NOT_FOUND'));

  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-nomanifest-'));
  try {
    const resNoManifest = validatePack(tmpDir);
    assert.equal(resNoManifest.valid, false);
    assert.ok(resNoManifest.errors.some((e) => e.code === 'MISSING_MANIFEST'));
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
