import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { unzipSync, zipSync } from 'fflate';
import { CHECKSUMS_FILE, packagePack, verifySbp } from '../src/packager.mjs';
import { REPO_ROOT } from '../src/utils.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

test('packages starter pack into deterministic .sbp and verifies cleanly while cleaning temp dir', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-pkg-ok-'));
  try {
    const outFile = path.join(tmpDir, 'starter.sbp');
    const pkg = packagePack(STARTER_PACK, outFile);
    assert.equal(pkg.ok, true, JSON.stringify(pkg.errors));
    assert.equal(fs.existsSync(outFile), true);
    assert.equal(pkg.pack_id, 'sh-2026-g1s1-starter');
    assert.equal(pkg.fileCount, 7);

    // Check checksums file keys are sorted lexicographically
    const keys = Object.keys(pkg.checksums.files);
    assert.deepEqual(keys, [...keys].sort());

    let observedTmpDir = null;
    const verified = verifySbp(outFile, {
      onTempDir: (d) => {
        observedTmpDir = d;
      },
    });
    assert.equal(verified.ok, true, JSON.stringify(verified.errors));
    assert.equal(verified.pack_id, 'sh-2026-g1s1-starter');
    assert.equal(verified.version, '1.0.0');
    assert.ok(observedTmpDir, 'Expected verifySbp to create a temporary directory');
    assert.equal(fs.existsSync(observedTmpDir), false, 'Temp directory must be cleaned after verifySbp');
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('refuses to package invalid pack and leaves no partial .sbp output file', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-pkg-bad-'));
  try {
    const badPackDir = path.join(tmpDir, 'bad-pack');
    fs.cpSync(STARTER_PACK, badPackDir, { recursive: true });
    // Inject external URL into curriculum.json
    const curPath = path.join(badPackDir, 'curriculum.json');
    const cur = JSON.parse(fs.readFileSync(curPath, 'utf8'));
    cur.units[0].theme_story = '访问 https://bad.example.com';
    fs.writeFileSync(curPath, JSON.stringify(cur, null, 2), 'utf8');

    const outFile = path.join(tmpDir, 'should-not-exist.sbp');
    const res = packagePack(badPackDir, outFile);
    assert.equal(res.ok, false);
    assert.equal(fs.existsSync(outFile), false, 'Must not leave partial .sbp on failure');
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('ignores .DS_Store and rejects symlink escaping pack root', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-pkg-sec-'));
  try {
    const packCopy = path.join(tmpDir, 'pack-copy');
    fs.cpSync(STARTER_PACK, packCopy, { recursive: true });
    fs.writeFileSync(path.join(packCopy, '.DS_Store'), 'junk', 'utf8');

    const outClean = path.join(tmpDir, 'clean.sbp');
    const resClean = packagePack(packCopy, outClean);
    assert.equal(resClean.ok, true);
    assert.equal('.DS_Store' in resClean.checksums.files, false);

    // Add escaping symlink
    const outsideSecret = path.join(tmpDir, 'outside.txt');
    fs.writeFileSync(outsideSecret, 'secret', 'utf8');
    fs.symlinkSync(outsideSecret, path.join(packCopy, 'escape-link.txt'));

    const outBlocked = path.join(tmpDir, 'blocked.sbp');
    const resBlocked = packagePack(packCopy, outBlocked);
    assert.equal(resBlocked.ok, false);
    assert.ok(resBlocked.errors.some((e) => e.code === 'SYMLINK_ESCAPE'));
    assert.equal(fs.existsSync(outBlocked), false);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('verifySbp rejects 1-byte tampered archive, missing checksums, and Zip-Slip entry', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-sbp-neg-'));
  try {
    const validSbp = path.join(tmpDir, 'valid.sbp');
    assert.equal(packagePack(STARTER_PACK, validSbp).ok, true);
    const baseEntries = unzipSync(new Uint8Array(fs.readFileSync(validSbp)));

    // 1. 1-byte tamper on curriculum.json
    const tamperedEntries = { ...baseEntries };
    const curBytes = new Uint8Array(baseEntries['curriculum.json']);
    curBytes[curBytes.length - 1] = curBytes[curBytes.length - 1] === 0x20 ? 0x0a : 0x20;
    tamperedEntries['curriculum.json'] = curBytes;
    const tamperedSbp = path.join(tmpDir, 'tampered.sbp');
    fs.writeFileSync(tamperedSbp, zipSync(tamperedEntries));
    const rTamper = verifySbp(tamperedSbp);
    assert.equal(rTamper.ok, false);
    assert.ok(rTamper.errors.some((e) => e.code === 'CHECKSUM_MISMATCH' && e.file === 'curriculum.json'));

    // 2. Missing sbp.checksums.json
    const noChecksumsEntries = { ...baseEntries };
    delete noChecksumsEntries[CHECKSUMS_FILE];
    const noChecksumsSbp = path.join(tmpDir, 'no-checksums.sbp');
    fs.writeFileSync(noChecksumsSbp, zipSync(noChecksumsEntries));
    const rMissing = verifySbp(noChecksumsSbp);
    assert.equal(rMissing.ok, false);
    assert.ok(rMissing.errors.some((e) => e.code === 'MISSING_CHECKSUMS'));

    // 3. Zip-Slip path traversal entry
    const zipSlipEntries = {
      ...baseEntries,
      '../evil-escape.txt': new Uint8Array(Buffer.from('pwned', 'utf8')),
    };
    const zipSlipSbp = path.join(tmpDir, 'zipslip.sbp');
    fs.writeFileSync(zipSlipSbp, zipSync(zipSlipEntries));
    const rSlip = verifySbp(zipSlipSbp);
    assert.equal(rSlip.ok, false);
    assert.ok(rSlip.errors.some((e) => e.code === 'ZIP_SLIP_DETECTED'));
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
