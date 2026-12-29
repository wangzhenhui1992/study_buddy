#!/usr/bin/env node
/**
 * Study Buddy cross-harness PreToolUse guard.
 * Shared by Antigravity (.agents/hooks.json), Claude Code (.claude/settings.json),
 * and OpenAI Codex (.codex/hooks.json).
 *
 * Usage: node guard-pre-tool.mjs --harness <antigravity|claude|codex>
 */
import fs from 'node:fs';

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

function emitAllow(harness) {
  if (harness === 'antigravity') {
    process.stdout.write(JSON.stringify({ decision: 'allow' }) + '\n');
  }
  process.exit(0);
}

function emitDeny(harness, reason) {
  const msg = `[Study Buddy Guard] ${reason}`;
  if (harness === 'antigravity') {
    process.stdout.write(JSON.stringify({ decision: 'deny', reason: msg }) + '\n');
    process.exit(0);
  }
  process.stderr.write(msg + '\n');
  process.exit(2);
}

function normalizePath(p) {
  return String(p || '').replace(/\\/g, '/');
}

function extractApplyPatchEntries(patchText) {
  const entries = [];
  if (typeof patchText !== 'string' || !patchText) return entries;
  let currentFile = null;
  let addedLines = [];
  for (const line of patchText.split(/\r?\n/)) {
    const m = line.match(/^\*\*\* (?:Add|Update) File:\s*(.+)$/);
    if (m) {
      if (currentFile) entries.push({ path: normalizePath(currentFile), text: addedLines.join('\n') });
      currentFile = m[1].trim();
      addedLines = [];
      continue;
    }
    if (currentFile && line.startsWith('+') && !line.startsWith('+++')) {
      addedLines.push(line.slice(1));
    }
  }
  if (currentFile) entries.push({ path: normalizePath(currentFile), text: addedLines.join('\n') });
  return entries;
}

function extractInvocation(payload) {
  const fileWrites = [];
  let shellCommand = '';

  // Antigravity shape: { toolCall: { name, args } }
  const tc = payload?.toolCall;
  const toolName = String(tc?.name || payload?.tool_name || '').trim();
  const args = tc?.args || payload?.tool_input || {};

  if (['run_command', 'Bash', 'bash', 'shell', 'exec_command'].includes(toolName)) {
    shellCommand = String(args.CommandLine || args.command || args.cmd || '');
  }

  // Antigravity file tools
  if (toolName === 'write_to_file') {
    fileWrites.push({ path: normalizePath(args.TargetFile), text: String(args.CodeContent || '') });
  } else if (toolName === 'replace_file_content') {
    fileWrites.push({ path: normalizePath(args.TargetFile), text: String(args.ReplacementContent || '') });
  } else if (toolName === 'multi_replace_file_content') {
    const chunks = Array.isArray(args.ReplacementChunks) ? args.ReplacementChunks : [];
    fileWrites.push({
      path: normalizePath(args.TargetFile),
      text: chunks.map((c) => String(c?.ReplacementContent || '')).join('\n'),
    });
  }

  // Claude Code / Codex file tools
  if (toolName === 'Write') {
    fileWrites.push({ path: normalizePath(args.file_path || args.path), text: String(args.content || '') });
  } else if (toolName === 'Edit') {
    fileWrites.push({ path: normalizePath(args.file_path || args.path), text: String(args.new_string || '') });
  } else if (toolName === 'MultiEdit') {
    const edits = Array.isArray(args.edits) ? args.edits : [];
    fileWrites.push({
      path: normalizePath(args.file_path || args.path),
      text: edits.map((e) => String(e?.new_string || '')).join('\n'),
    });
  } else if (toolName === 'apply_patch') {
    const patchText = typeof args === 'string' ? args : String(args.patch || args.input || '');
    fileWrites.push(...extractApplyPatchEntries(patchText));
  }

  return { toolName, shellCommand, fileWrites };
}

function checkShellCommand(cmd) {
  if (!cmd) return null;
  const rules = [
    {
      re: /\brm\s+-[a-zA-Z]*r[a-zA-Z]*f[a-zA-Z]*\s+(\/|\.\s*|\.git\b)/,
      reason: '禁止执行高危递归删除命令（rm -rf / 或 .git）。',
    },
    {
      re: /\bgit\s+push\b[^\n]*(?:--force(?!-with-lease)|-f\b)[^\n]*(?:\bmain\b|\bmaster\b)?/,
      reason: '多人协作仓库禁止使用 git push --force/-f 覆盖远端历史；如需变基请使用 --force-with-lease 并仅限个人特性分支。',
    },
    {
      re: /\bgit\s+reset\s+--hard\b/,
      reason: '禁止在自动化 Agent 会话中执行 git reset --hard，以免误丢弃协作者或未提交改动。',
    },
  ];
  for (const r of rules) {
    if (r.re.test(cmd)) return r.reason;
  }
  return null;
}

function checkFileWrite(filePath, text) {
  if (!filePath) return null;

  // 1. Block committing/writing raw .env files (allow .env.example)
  if (/(^|\/)\.env(\.[^/]+)?$/.test(filePath) && !filePath.endsWith('.env.example')) {
    return `禁止写入本地密钥环境文件 ${filePath}（仅允许 .env.example）。`;
  }

  // 2. Block obvious live secret tokens in any repo file
  const secretPatterns = [
    /-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----/,
    /\bghp_[A-Za-z0-9]{30,}\b/,
    /\bAIza[0-9A-Za-z_-]{35}\b/,
    /\bsk-(?:proj-)?[A-Za-z0-9_-]{24,}\b/,
  ];
  for (const sp of secretPatterns) {
    if (sp.test(text)) {
      return `检测到疑似真实密钥/私钥内容，禁止写入仓库文件 ${filePath}。`;
    }
  }

  // 3. Child-safety: content/packs/**/*.json MUST have zero external URLs and zero path traversal
  if (/(^|\/)content\/packs\/.+\.json$/.test(filePath)) {
    if (/https?:\/\/|www\./i.test(text)) {
      return `儿童安全红线拦截：运行时内容包文件 ${filePath} 严禁包含任何外部链接（http:// / https:// / www.）。外部参考链接仅允许写入 content-spec/ 教研文档。`;
    }
    if (/assets\/[^"'\s]*\.\./.test(text)) {
      return `安全红线拦截：内容包资源路径禁止包含路径穿越（..）：${filePath}。`;
    }
  }

  // 4. Pedagogy guard: L1/L2 hints in questions/*.json MUST NOT set reveals_final_answer: true
  if (/(^|\/)content\/packs\/.+\/questions\/.+\.json$/.test(filePath)) {
    try {
      const parsed = JSON.parse(text);
      const questions = Array.isArray(parsed?.questions) ? parsed.questions : [];
      for (const q of questions) {
        const hints = Array.isArray(q?.hint_ladder) ? q.hint_ladder : [];
        for (const h of hints) {
          if ((h?.level === 1 || h?.level === 2) && h?.reveals_final_answer === true) {
            return `教学红线拦截：题目 ${q.question_id || '(unknown)'} 的 Level ${h.level} 提示禁止设置 reveals_final_answer=true（前两级提示严禁直接泄露答案）。`;
          }
        }
      }
    } catch {
      // Partial edit/patch fallback check
      if (/"level"\s*:\s*[12]\b[\s\S]{0,400}"reveals_final_answer"\s*:\s*true/.test(text)) {
        return `教学红线拦截：${filePath} 中 Level 1/2 提示禁止设置 reveals_final_answer=true。`;
      }
    }
  }

  return null;
}

const harness = parseHarness(process.argv);
const raw = readStdin().trim();
if (!raw) emitAllow(harness);

let payload;
try {
  payload = JSON.parse(raw);
} catch {
  emitAllow(harness);
}

const { shellCommand, fileWrites } = extractInvocation(payload);

const shellViolation = checkShellCommand(shellCommand);
if (shellViolation) emitDeny(harness, shellViolation);

for (const fw of fileWrites) {
  const fileViolation = checkFileWrite(fw.path, fw.text);
  if (fileViolation) emitDeny(harness, fileViolation);
}

emitAllow(harness);
