#!/usr/bin/env node
/**
 * Graceful rtk hook adapter for Claude Code and OpenAI Codex.
 * If `rtk` is installed on the collaborator's machine, delegates stdin to `rtk hook <harness>`.
 * If `rtk` is not installed, exits cleanly without breaking tool calls.
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';

const idx = process.argv.indexOf('--harness');
const harness = idx >= 0 ? process.argv[idx + 1] : 'claude';
if (!['claude', 'codex', 'antigravity'].includes(harness)) {
  process.exit(0);
}

let stdin = '';
try {
  stdin = fs.readFileSync(0, 'utf8');
} catch {
  stdin = '';
}

const probe = spawnSync('rtk', ['--version'], { stdio: 'ignore' });
if (probe.error || probe.status !== 0) {
  if (harness === 'antigravity') {
    process.stdout.write('{}\n');
  }
  process.exit(0);
}

const res = spawnSync('rtk', ['hook', harness], {
  input: stdin,
  encoding: 'utf8',
});

if (res.stdout) process.stdout.write(res.stdout);
if (res.stderr) process.stderr.write(res.stderr);
process.exit(res.status ?? 0);
