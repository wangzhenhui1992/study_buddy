#!/usr/bin/env node
/**
 * Study Buddy cross-harness SessionStart context hook.
 * Injects a concise, live OpenSpec + hard-constraints brief at session startup / compaction.
 *
 * Usage: node session-context.mjs --harness <antigravity|claude|codex>
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

function parseHarness(argv) {
  const idx = argv.indexOf('--harness');
  const val = idx >= 0 ? argv[idx + 1] : 'claude';
  return ['antigravity', 'claude', 'codex'].includes(val) ? val : 'claude';
}

const harness = parseHarness(process.argv);
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..', '..', '..');

let activeChanges = [];
try {
  const changesDir = path.join(repoRoot, 'openspec', 'changes');
  if (fs.existsSync(changesDir)) {
    activeChanges = fs
      .readdirSync(changesDir, { withFileTypes: true })
      .filter((d) => d.isDirectory() && d.name !== 'archive' && !d.name.startsWith('.'))
      .map((d) => d.name)
      .sort();
  }
} catch {
  // Ignore filesystem read errors on startup
}

const changesSummary = activeChanges.length > 0 ? activeChanges.join(', ') : 'none';
const brief = [
  'Study Buddy（学伴冒险）项目上下文已加载（遵循 AGENTS.md + OpenSpec 工作流）：',
  `- 当前进行中的 OpenSpec 变更：${changesSummary}`,
  '- 不可违背红线：纯本地离线优先；严禁账号/社交/广告/内购/外部链接；内容（content/）与引擎严格分离；作业提示前两级严禁剧透答案。',
  '- 多人/多端协同：修改规则或自定义 Skill 请仅改 .agents/ 源头后执行 `node scripts/harness/sync-harness.mjs` 与 `node scripts/harness/check-harness.mjs`。',
].join('\n');

if (harness === 'antigravity') {
  process.stdout.write(
    JSON.stringify({
      injectSteps: [{ systemMessage: { systemMessage: brief } }],
    }) + '\n',
  );
} else {
  process.stdout.write(
    JSON.stringify({
      hookSpecificOutput: {
        hookEventName: 'SessionStart',
        additionalContext: brief,
      },
    }) + '\n',
  );
}
