import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { REPO_ROOT } from '../src/utils.mjs';

const CLI_PATH = path.join(REPO_ROOT, 'tools', 'content-kit', 'bin', 'content-kit.mjs');
const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

function runCli(args) {
  return spawnSync(process.execPath, [CLI_PATH, ...args], {
    encoding: 'utf8',
    cwd: REPO_ROOT,
  });
}

test('CLI validate returns exit 0 on starter pack and emits structured --json output', () => {
  const human = runCli(['validate', STARTER_PACK]);
  assert.equal(human.status, 0, human.stderr);
  assert.match(human.stdout, /\[PASS\].*sh-2026-g1s1-starter/);
  assert.match(human.stdout, /stories=4, forgeRecipes=5, shopItems=9/);

  const jsonRun = runCli(['validate', STARTER_PACK, '--json']);
  assert.equal(jsonRun.status, 0, jsonRun.stderr);
  const parsed = JSON.parse(jsonRun.stdout);
  assert.equal(parsed.valid, true);
  assert.equal(parsed.pack_id, 'sh-2026-g1s1-starter');
  assert.equal(parsed.stats.questions, 8);
  assert.equal(parsed.stats.stories, 4);
  assert.equal(parsed.stats.forgeRecipes, 5);
  assert.equal(parsed.stats.shopItems, 9);
  assert.deepEqual(parsed.errors, []);
});

test('CLI package + verify-sbp full roundtrip succeeds and --json reports ok=true', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-cli-'));
  try {
    const outSbp = path.join(tmpDir, 'starter.sbp');
    const pkg = runCli(['package', STARTER_PACK, '--out', outSbp]);
    assert.equal(pkg.status, 0, pkg.stderr);
    assert.equal(fs.existsSync(outSbp), true);

    const verify = runCli(['verify-sbp', outSbp, '--json']);
    assert.equal(verify.status, 0, verify.stderr);
    const parsed = JSON.parse(verify.stdout);
    assert.equal(parsed.ok, true);
    assert.equal(parsed.pack_id, 'sh-2026-g1s1-starter');
    assert.equal(parsed.fileCount, 9);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('CLI exits non-zero on invalid args, unknown command, and invalid pack', () => {
  assert.equal(runCli(['--help']).status, 0);
  assert.equal(runCli(['unknown-cmd']).status, 2);
  assert.equal(runCli(['validate']).status, 2);
  assert.equal(runCli(['package', STARTER_PACK]).status, 2);

  const badRun = runCli(['validate', '/tmp/nonexistent-sb-pack-dir', '--json']);
  assert.equal(badRun.status, 1);
  const parsed = JSON.parse(badRun.stdout);
  assert.equal(parsed.valid, false);
  assert.ok(parsed.errors.length > 0);
});
