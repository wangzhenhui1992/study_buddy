#!/usr/bin/env node
/**
 * Study Buddy Tri-Harness Verification Suite (Claude Code + Antigravity + OpenAI Codex).
 * Checks config validity, zero drift between .agents/ and .claude/, OpenSpec skill coverage,
 * and runs live behavioral tests on the shared hook scripts for all 3 harnesses.
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..', '..');
const errors = [];

function check(cond, msg) {
  if (!cond) {
    errors.push(msg);
  } else {
    console.log(`[OK] ${msg}`);
  }
}

function readJson(rel) {
  const abs = path.join(repoRoot, rel);
  if (!fs.existsSync(abs)) {
    errors.push(`Missing JSON file: ${rel}`);
    return null;
  }
  try {
    const parsed = JSON.parse(fs.readFileSync(abs, 'utf8'));
    console.log(`[OK] Valid JSON: ${rel}`);
    return parsed;
  } catch (e) {
    errors.push(`Invalid JSON in ${rel}: ${e.message}`);
    return null;
  }
}

// 1. Entry files
check(fs.existsSync(path.join(repoRoot, 'AGENTS.md')), 'Root AGENTS.md exists (Antigravity + Codex)');
const claudeMdPath = path.join(repoRoot, 'CLAUDE.md');
check(
  fs.existsSync(claudeMdPath) && fs.readFileSync(claudeMdPath, 'utf8').includes('@AGENTS.md'),
  'Root CLAUDE.md exists and imports @AGENTS.md (Claude Code)',
);

// 2. Rules parity (.agents/rules/study-buddy-*.md === .claude/rules/study-buddy-*.md)
const srcRules = fs
  .readdirSync(path.join(repoRoot, '.agents', 'rules'))
  .filter((f) => f.startsWith('study-buddy-') && f.endsWith('.md'))
  .sort();
check(srcRules.length >= 4, `Found ${srcRules.length} canonical Study Buddy rules in .agents/rules/`);

for (const f of srcRules) {
  const a = path.join(repoRoot, '.agents', 'rules', f);
  const c = path.join(repoRoot, '.claude', 'rules', f);
  check(
    fs.existsSync(c) && fs.readFileSync(a, 'utf8') === fs.readFileSync(c, 'utf8'),
    `Rule in sync: ${f} (.agents == .claude)`,
  );
}

// 3. Project skills parity (.agents/skills/study-buddy-* === .claude/skills/study-buddy-*)
const srcSkills = fs
  .readdirSync(path.join(repoRoot, '.agents', 'skills'), { withFileTypes: true })
  .filter((d) => d.isDirectory() && d.name.startsWith('study-buddy-'))
  .map((d) => d.name)
  .sort();
check(srcSkills.length >= 2, `Found ${srcSkills.length} Study Buddy custom project skills`);

for (const skill of srcSkills) {
  const a = path.join(repoRoot, '.agents', 'skills', skill, 'SKILL.md');
  const c = path.join(repoRoot, '.claude', 'skills', skill, 'SKILL.md');
  check(
    fs.existsSync(c) && fs.readFileSync(a, 'utf8') === fs.readFileSync(c, 'utf8'),
    `Project skill in sync: ${skill} (.agents == .claude)`,
  );
}

// 4. OpenSpec skills present for all 3 harnesses
const requiredOpenSpecSkills = [
  'openspec',
  'openspec-propose',
  'openspec-apply-change',
  'openspec-archive-change',
  'openspec-explore',
  'openspec-sync-specs',
  'openspec-update-change',
];
for (const s of requiredOpenSpecSkills) {
  check(
    fs.existsSync(path.join(repoRoot, '.agents', 'skills', s, 'SKILL.md')),
    `OpenSpec skill available for Antigravity & Codex: .agents/skills/${s}`,
  );
  check(
    fs.existsSync(path.join(repoRoot, '.claude', 'skills', s, 'SKILL.md')),
    `OpenSpec skill available for Claude Code: .claude/skills/${s}`,
  );
}

// 5. Hook & MCP configs parse cleanly
readJson('.agents/hooks.json');
readJson('.claude/settings.json');
readJson('.codex/hooks.json');
readJson('.agents/mcp_config.json');
readJson('.mcp.json');
const codexToml = path.join(repoRoot, '.codex', 'config.toml');
check(
  fs.existsSync(codexToml) && fs.readFileSync(codexToml, 'utf8').includes('[mcp_servers.context-mode]'),
  'Valid Codex project config: .codex/config.toml (context-mode registered)',
);

// 6. Live hook behavioral tests across all 3 harnesses
function runHook(scriptRel, harness, inputObj) {
  const scriptAbs = path.join(repoRoot, scriptRel);
  return spawnSync('node', [scriptAbs, '--harness', harness], {
    input: inputObj ? JSON.stringify(inputObj) : '',
    encoding: 'utf8',
    cwd: repoRoot,
  });
}

// 6a. SessionStart outputs valid native JSON for all 3 harnesses
for (const h of ['antigravity', 'claude', 'codex']) {
  const res = runHook('scripts/harness/hooks/session-context.mjs', h, {});
  let ok = res.status === 0;
  try {
    const out = JSON.parse(res.stdout);
    if (h === 'antigravity') ok = ok && Boolean(out?.injectSteps?.[0]?.systemMessage?.systemMessage);
    else ok = ok && Boolean(out?.hookSpecificOutput?.additionalContext);
  } catch {
    ok = false;
  }
  check(ok, `SessionStart hook returns valid native payload for ${h}`);
}

// 6b. PreToolUse guard blocks external URL in content pack across all 3 harnesses
{
  const agyDeny = runHook('scripts/harness/hooks/guard-pre-tool.mjs', 'antigravity', {
    toolCall: {
      name: 'write_to_file',
      args: {
        TargetFile: '/repo/content/packs/sh-2026-g1s1-starter/questions/q.json',
        CodeContent: '{"text":"open https://evil.example.com"}',
      },
    },
  });
  check(
    agyDeny.status === 0 && JSON.parse(agyDeny.stdout).decision === 'deny',
    'PreToolUse (antigravity) blocks external URL in content/packs/**/*.json',
  );

  const claudeDeny = runHook('scripts/harness/hooks/guard-pre-tool.mjs', 'claude', {
    tool_name: 'Write',
    tool_input: {
      file_path: 'content/packs/sh-2026-g1s1-starter/questions/q.json',
      content: '{"text":"open https://evil.example.com"}',
    },
  });
  check(
    claudeDeny.status === 2 && claudeDeny.stderr.includes('儿童安全红线拦截'),
    'PreToolUse (claude) blocks external URL in content/packs/**/*.json',
  );

  const codexDeny = runHook('scripts/harness/hooks/guard-pre-tool.mjs', 'codex', {
    tool_name: 'apply_patch',
    tool_input: {
      patch: [
        '*** Begin Patch',
        '*** Update File: content/packs/sh-2026-g1s1-starter/questions/q.json',
        '+ "text": "visit https://evil.example.com"',
        '*** End Patch',
      ].join('\n'),
    },
  });
  check(
    codexDeny.status === 2 && codexDeny.stderr.includes('儿童安全红线拦截'),
    'PreToolUse (codex apply_patch) blocks external URL in content/packs/**/*.json',
  );
}

// 6c. PreToolUse guard blocks L1 hint spoiler + destructive git push --force, allows safe edits
{
  const spoilerDeny = runHook('scripts/harness/hooks/guard-pre-tool.mjs', 'claude', {
    tool_name: 'Write',
    tool_input: {
      file_path: 'content/packs/sh-2026-g1s1-starter/questions/q.json',
      content: JSON.stringify({
        questions: [
          {
            question_id: 'q.test.1',
            hint_ladder: [{ level: 1, reveals_final_answer: true }],
          },
        ],
      }),
    },
  });
  check(spoilerDeny.status === 2, 'PreToolUse blocks L1 hint with reveals_final_answer=true');

  const forcePushDeny = runHook('scripts/harness/hooks/guard-pre-tool.mjs', 'codex', {
    tool_name: 'Bash',
    tool_input: { command: 'git push --force origin main' },
  });
  check(forcePushDeny.status === 2, 'PreToolUse blocks destructive git push --force');

  const safeDocAllow = runHook('scripts/harness/hooks/guard-pre-tool.mjs', 'antigravity', {
    toolCall: {
      name: 'write_to_file',
      args: {
        TargetFile: '/repo/docs/notes.md',
        CodeContent: 'Reference: https://github.com/xiaoyang111222/cn-math-taxonomy',
      },
    },
  });
  check(
    safeDocAllow.status === 0 && JSON.parse(safeDocAllow.stdout).decision === 'allow',
    'PreToolUse allows reference URLs inside docs/ (only blocks runtime content/packs/)',
  );
}

// 6d. PostToolUse validates real starter pack file cleanly
{
  const postAgy = runHook('scripts/harness/hooks/post-content-edit.mjs', 'antigravity', {
    toolCall: {
      name: 'write_to_file',
      args: { TargetFile: 'content/packs/sh-2026-g1s1-starter/curriculum.json' },
    },
  });
  check(
    postAgy.status === 0 && postAgy.stdout.trim() === '{}',
    'PostToolUse (antigravity) passes clean starter pack JSON without altering output',
  );
}

if (errors.length > 0) {
  console.error('\n[check-harness] FAILURES:');
  for (const e of errors) console.error(' -', e);
  process.exit(1);
}

console.log('\n[check-harness] ALL TRI-HARNESS CHECKS PASSED (Claude Code + Antigravity + Codex).');
