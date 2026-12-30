#!/usr/bin/env node
// Study Buddy deterministic starter pack synchronization and drift checker.
// Source of truth: content/packs/sh-2026-g1s1-starter
// Mirror target:   app/assets/packs/sh-2026-g1s1-starter
// Usage:
//   node scripts/sync-starter-pack.mjs          Validate source pack and mirror into app/assets
//   node scripts/sync-starter-pack.mjs --check  Validate source pack and verify byte-level SHA-256 match

import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const repoRoot = path.resolve(__dirname, '..');

const PACK_ID = 'sh-2026-g1s1-starter';
const sourceDir = path.join(repoRoot, 'content', 'packs', PACK_ID);
const targetDir = path.join(repoRoot, 'app', 'assets', 'packs', PACK_ID);
const contentKitCli = path.join(
  repoRoot,
  'tools',
  'content-kit',
  'bin',
  'content-kit.mjs',
);

function parseArgs(argv) {
  let checkOnly = false;
  for (const arg of argv) {
    if (arg === '--check') {
      checkOnly = true;
    } else if (arg === '--help' || arg === '-h') {
      process.stdout.write(
        [
          'Usage:',
          '  node scripts/sync-starter-pack.mjs          Validate and sync starter pack to app/assets',
          '  node scripts/sync-starter-pack.mjs --check  Validate source pack and verify zero drift',
        ].join('\n') + '\n',
      );
      process.exit(0);
    } else {
      process.stderr.write(`Unknown argument: ${arg}\n`);
      process.exit(2);
    }
  }
  return { checkOnly };
}

function validateSourcePack() {
  if (!fs.existsSync(sourceDir)) {
    process.stderr.write(`[FAIL] Source pack directory not found: ${sourceDir}\n`);
    process.exit(1);
  }
  if (!fs.existsSync(contentKitCli)) {
    process.stderr.write(`[FAIL] content-kit CLI not found: ${contentKitCli}\n`);
    process.exit(1);
  }

  const result = spawnSync(
    process.execPath,
    [contentKitCli, 'validate', sourceDir],
    {
      cwd: repoRoot,
      stdio: 'inherit',
    },
  );

  if (result.status !== 0) {
    process.stderr.write(
      `[FAIL] Source pack validation failed (exit=${result.status ?? 'signal'}). Aborting.\n`,
    );
    process.exit(result.status ?? 1);
  }
}

function collectFilesRecursive(rootDir) {
  const results = [];
  if (!fs.existsSync(rootDir)) {
    return results;
  }

  function walk(currentDir) {
    const entries = fs
      .readdirSync(currentDir, { withFileTypes: true })
      .sort((a, b) => a.name.localeCompare(b.name, 'en'));

    for (const entry of entries) {
      if (entry.name.startsWith('.')) {
        continue;
      }
      const fullPath = path.join(currentDir, entry.name);
      if (entry.isDirectory()) {
        walk(fullPath);
      } else if (entry.isFile()) {
        const relPath = path.relative(rootDir, fullPath).split(path.sep).join('/');
        results.push(relPath);
      }
    }
  }

  walk(rootDir);
  results.sort((a, b) => a.localeCompare(b, 'en'));
  return results;
}

function sha256File(filePath) {
  const hash = createHash('sha256');
  hash.update(fs.readFileSync(filePath));
  return hash.digest('hex');
}

function syncPack() {
  const sourceFiles = collectFilesRecursive(sourceDir);
  if (sourceFiles.length === 0) {
    process.stderr.write(`[FAIL] No files found under ${sourceDir}\n`);
    process.exit(1);
  }

  fs.rmSync(targetDir, { recursive: true, force: true });
  fs.mkdirSync(targetDir, { recursive: true });

  const combinedHash = createHash('sha256');
  for (const relPath of sourceFiles) {
    const srcPath = path.join(sourceDir, relPath);
    const dstPath = path.join(targetDir, relPath);
    fs.mkdirSync(path.dirname(dstPath), { recursive: true });
    fs.copyFileSync(srcPath, dstPath);

    const fileDigest = sha256File(dstPath);
    combinedHash.update(`${relPath}:${fileDigest}\n`);
  }

  process.stdout.write(
    `[OK] Synced ${sourceFiles.length} file(s) from content/packs/${PACK_ID} -> app/assets/packs/${PACK_ID} (sha256:${combinedHash.digest('hex').slice(0, 16)}).\n`,
  );
}

function checkDrift() {
  const sourceFiles = collectFilesRecursive(sourceDir);
  if (!fs.existsSync(targetDir)) {
    process.stderr.write(
      `[DRIFT] Target asset directory does not exist: ${path.relative(repoRoot, targetDir)}\n` +
        'Run: node scripts/sync-starter-pack.mjs\n',
    );
    process.exit(1);
  }

  const targetFiles = collectFilesRecursive(targetDir);
  const sourceSet = new Set(sourceFiles);
  const targetSet = new Set(targetFiles);
  const drifts = [];

  for (const relPath of sourceFiles) {
    if (!targetSet.has(relPath)) {
      drifts.push(`MISSING in app/assets: ${relPath}`);
      continue;
    }
    const srcDigest = sha256File(path.join(sourceDir, relPath));
    const dstDigest = sha256File(path.join(targetDir, relPath));
    if (srcDigest !== dstDigest) {
      drifts.push(
        `MODIFIED: ${relPath} (source=${srcDigest.slice(0, 12)}, target=${dstDigest.slice(0, 12)})`,
      );
    }
  }

  for (const relPath of targetFiles) {
    if (!sourceSet.has(relPath)) {
      drifts.push(`EXTRA in app/assets: ${relPath}`);
    }
  }

  if (drifts.length > 0) {
    process.stderr.write(
      `[DRIFT] Starter pack drift detected (${drifts.length} issue(s)):\n` +
        drifts.map((line) => `  - ${line}`).join('\n') +
        '\nRun: node scripts/sync-starter-pack.mjs\n',
    );
    process.exit(1);
  }

  process.stdout.write(
    `[PASS] Starter pack zero-drift check passed (${sourceFiles.length} file(s) match SHA-256).\n`,
  );
}

function main() {
  const { checkOnly } = parseArgs(process.argv.slice(2));
  validateSourcePack();
  if (checkOnly) {
    checkDrift();
  } else {
    syncPack();
  }
}

main();
