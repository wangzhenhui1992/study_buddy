#!/usr/bin/env node
/**
 * Study Buddy cross-harness PostToolUse validator for content/packs JSON edits.
 * Performs fast (<30ms) JSON syntax + child-safety URL verification immediately after edits.
 *
 * Usage: node post-content-edit.mjs --harness <antigravity|claude|codex>
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

function parseHarness(argv) {
  const idx = argv.indexOf('--harness');
  const val = idx >= 0 ? argv[idx + 1] : 'claude';
  return ['antigravity', 'claude', 'codex'].includes(val) ? val : 'claude';
}

function readStdin() {
  try {
    return fs.readFileSync(0, 'utf8');
  } catch {
    return '';
  }
}

function emitOk(harness) {
  if (harness === 'antigravity') {
    process.stdout.write('{}\n');
  }
  process.exit(0);
}

function emitWarning(harness, message) {
  if (harness === 'antigravity') {
    process.stdout.write(JSON.stringify({ overwriteResult: message }) + '\n');
    process.exit(0);
  }
  process.stdout.write(
    JSON.stringify({
      hookSpecificOutput: {
        hookEventName: 'PostToolUse',
        additionalContext: message,
      },
    }) + '\n',
  );
  process.exit(0);
}

const harness = parseHarness(process.argv);
const raw = readStdin().trim();
if (!raw) emitOk(harness);

let payload;
try {
  payload = JSON.parse(raw);
} catch {
  emitOk(harness);
}

const tc = payload?.toolCall;
const args = tc?.args || payload?.tool_input || {};
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..', '..', '..');

const candidates = [];
for (const key of ['TargetFile', 'file_path', 'path']) {
  if (typeof args[key] === 'string' && args[key]) candidates.push(args[key]);
}
if (typeof args?.patch === 'string' || typeof args?.input === 'string') {
  const patchText = String(args.patch || args.input || '');
  for (const m of patchText.matchAll(/^\*\*\* (?:Add|Update) File:\s*(.+)$/gm)) {
    candidates.push(m[1].trim());
  }
}

const problems = [];
for (const rawPath of candidates) {
  const normalized = rawPath.replace(/\\/g, '/');
  if (!/(^|\/)content\/packs\/.+\.json$/.test(normalized)) continue;
  const absPath = path.isAbsolute(rawPath) ? rawPath : path.resolve(repoRoot, rawPath);
  if (!fs.existsSync(absPath)) continue;
  const content = fs.readFileSync(absPath, 'utf8');
  try {
    JSON.parse(content);
  } catch (err) {
    problems.push(`JSON 语法错误 (${normalized}): ${err.message}`);
    continue;
  }
  if (/https?:\/\/|www\./i.test(content)) {
    problems.push(`儿童安全违规 (${normalized}): 检测到外部链接 http(s):// 或 www.，请立即移除。`);
  }
}

if (problems.length > 0) {
  emitWarning(harness, `[Study Buddy Content Post-Check FAILED]\n- ${problems.join('\n- ')}`);
}

emitOk(harness);
