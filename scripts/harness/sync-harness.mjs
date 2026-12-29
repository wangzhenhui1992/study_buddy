#!/usr/bin/env node
/**
 * Sync Study Buddy's canonical harness rules & project skills from `.agents/`
 * to `.claude/` so Antigravity, OpenAI Codex, and Claude Code stay 100% aligned
 * across macOS, Linux, and Windows (avoiding fragile cross-OS symlinks).
 *
 * Canonical source of truth:
 *   - Rules:  .agents/rules/study-buddy-<name>.md    -> .claude/rules/study-buddy-<name>.md
 *   - Skills: .agents/skills/study-buddy-<name>/     -> .claude/skills/study-buddy-<name>/
 *
 * Note: OpenSpec's `openspec-*` skills are managed directly by `openspec init` / `openspec update`.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..', '..');

const srcRulesDir = path.join(repoRoot, '.agents', 'rules');
const dstRulesDir = path.join(repoRoot, '.claude', 'rules');
const srcSkillsDir = path.join(repoRoot, '.agents', 'skills');
const dstSkillsDir = path.join(repoRoot, '.claude', 'skills');

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function copyDirRecursive(src, dst) {
  ensureDir(dst);
  for (const entry of fs.readdirSync(src, { withFileTypes: true })) {
    const s = path.join(src, entry.name);
    const d = path.join(dst, entry.name);
    if (entry.isDirectory()) {
      copyDirRecursive(s, d);
    } else if (entry.isFile()) {
      fs.copyFileSync(s, d);
    }
  }
}

// 1. Sync study-buddy-*.md rules
ensureDir(dstRulesDir);
const canonicalRules = fs
  .readdirSync(srcRulesDir)
  .filter((f) => f.startsWith('study-buddy-') && f.endsWith('.md'))
  .sort();

for (const existing of fs.readdirSync(dstRulesDir)) {
  if (existing.startsWith('study-buddy-') && !canonicalRules.includes(existing)) {
    fs.rmSync(path.join(dstRulesDir, existing), { force: true });
  }
}
for (const file of canonicalRules) {
  fs.copyFileSync(path.join(srcRulesDir, file), path.join(dstRulesDir, file));
}

// 2. Sync study-buddy-* custom project skills
ensureDir(dstSkillsDir);
const canonicalSkills = fs
  .readdirSync(srcSkillsDir, { withFileTypes: true })
  .filter((d) => d.isDirectory() && d.name.startsWith('study-buddy-'))
  .map((d) => d.name)
  .sort();

for (const existing of fs.readdirSync(dstSkillsDir, { withFileTypes: true })) {
  if (existing.name.startsWith('study-buddy-') && !canonicalSkills.includes(existing.name)) {
    fs.rmSync(path.join(dstSkillsDir, existing.name), { recursive: true, force: true });
  }
}
for (const skill of canonicalSkills) {
  const dstSkillPath = path.join(dstSkillsDir, skill);
  fs.rmSync(dstSkillPath, { recursive: true, force: true });
  copyDirRecursive(path.join(srcSkillsDir, skill), dstSkillPath);
}

console.log(
  `[sync-harness] Synced ${canonicalRules.length} rules and ${canonicalSkills.length} project skills from .agents/ -> .claude/.`,
);
