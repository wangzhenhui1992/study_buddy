#!/usr/bin/env node
/**
 * Study Buddy Content Kit CLI
 *
 * Commands:
 *   validate <pack-dir> [--json] [--packs-root <dir>]
 *   package <pack-dir> --out <file.sbp> [--json] [--packs-root <dir>]
 *   verify-sbp <file.sbp> [--json] [--packs-root <dir>]
 */
import { packagePack, verifySbp } from '../src/packager.mjs';
import { validatePack } from '../src/validate-pack.mjs';

function printHelp() {
  const text = [
    'Study Buddy Content Kit CLI (v1.0)',
    '',
    'Usage:',
    '  content-kit validate <pack-dir> [--json] [--packs-root <dir>]',
    '  content-kit package <pack-dir> --out <file.sbp> [--json] [--packs-root <dir>]',
    '  content-kit verify-sbp <file.sbp> [--json] [--packs-root <dir>]',
    '  content-kit --help',
  ].join('\n');
  process.stdout.write(text + '\n');
}

function parseArgs(argv) {
  const positional = [];
  const flags = {
    json: false,
    help: false,
    out: null,
    packsRoot: null,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--help' || arg === '-h') {
      flags.help = true;
    } else if (arg === '--json') {
      flags.json = true;
    } else if (arg === '--out' || arg === '-o') {
      flags.out = argv[i + 1] || null;
      i += 1;
    } else if (arg === '--packs-root') {
      flags.packsRoot = argv[i + 1] || null;
      i += 1;
    } else if (arg.startsWith('-')) {
      return { error: `Unknown flag: ${arg}` };
    } else {
      positional.push(arg);
    }
  }

  return { command: positional[0] || null, target: positional[1] || null, flags };
}

function formatDiagnostics(items, prefix) {
  return items
    .map((d) => {
      const loc = [d.file, d.jsonPointer, d.entityId].filter(Boolean).join(' | ');
      return `  ${prefix} [${d.code}]${loc ? ` (${loc})` : ''} ${d.message}`;
    })
    .join('\n');
}

function formatStats(stats) {
  if (!stats) return '';
  return [
    `units=${stats.units}`,
    `kps=${stats.kps}`,
    `materials=${stats.materials}`,
    `questions=${stats.questions}`,
    `dungeons=${stats.dungeons}`,
    `videos=${stats.videos}`,
    `stories=${stats.stories ?? 0}`,
    `forgeRecipes=${stats.forgeRecipes ?? 0}`,
    `shopItems=${stats.shopItems ?? 0}`,
    `rewards=${stats.rewards}`,
    `companions=${stats.companions}`,
  ].join(', ');
}

function main() {
  const parsed = parseArgs(process.argv.slice(2));
  if (parsed.error) {
    process.stderr.write(`Error: ${parsed.error}\n`);
    printHelp();
    process.exit(2);
  }

  if (parsed.flags.help || !parsed.command) {
    printHelp();
    process.exit(parsed.flags.help ? 0 : 2);
  }

  const { command, target, flags } = parsed;
  const options = {};
  if (flags.packsRoot) options.packsRoot = flags.packsRoot;

  if (command === 'validate') {
    if (!target) {
      process.stderr.write('Error: validate requires <pack-dir>\n');
      process.exit(2);
    }
    const res = validatePack(target, options);
    if (flags.json) {
      process.stdout.write(JSON.stringify(res, null, 2) + '\n');
    } else if (res.valid) {
      process.stdout.write(
        `[PASS] Pack "${res.pack_id}" (v${res.version}) passed all checks (${formatStats(res.stats)}).\n`,
      );
      if (res.warnings.length > 0) {
        process.stdout.write(`Warnings (${res.warnings.length}):\n${formatDiagnostics(res.warnings, 'WARN')}\n`);
      }
    } else {
      process.stderr.write(
        `[FAIL] Pack validation failed with ${res.errors.length} error(s):\n${formatDiagnostics(res.errors, 'ERR')}\n`,
      );
    }
    process.exit(res.valid ? 0 : 1);
  }

  if (command === 'package') {
    if (!target || !flags.out) {
      process.stderr.write('Error: package requires <pack-dir> and --out <file.sbp>\n');
      process.exit(2);
    }
    const res = packagePack(target, flags.out, options);
    if (flags.json) {
      process.stdout.write(JSON.stringify(res, null, 2) + '\n');
    } else if (res.ok) {
      process.stdout.write(
        `[OK] Packaged "${res.pack_id}" (v${res.version}) -> ${res.outFile} (${res.fileCount} files, ${res.sizeBytes} bytes).\n`,
      );
    } else {
      process.stderr.write(
        `[FAIL] Packaging aborted with ${res.errors.length} error(s):\n${formatDiagnostics(res.errors, 'ERR')}\n`,
      );
    }
    process.exit(res.ok ? 0 : 1);
  }

  if (command === 'verify-sbp') {
    if (!target) {
      process.stderr.write('Error: verify-sbp requires <file.sbp>\n');
      process.exit(2);
    }
    const res = verifySbp(target, options);
    if (flags.json) {
      process.stdout.write(JSON.stringify(res, null, 2) + '\n');
    } else if (res.ok) {
      process.stdout.write(
        `[PASS] Archive "${res.sbpFile}" verified: pack="${res.pack_id}" (v${res.version}), ${res.fileCount} files (${formatStats(res.stats)}).\n`,
      );
    } else {
      process.stderr.write(
        `[FAIL] Archive verification failed with ${res.errors.length} error(s):\n${formatDiagnostics(res.errors, 'ERR')}\n`,
      );
    }
    process.exit(res.ok ? 0 : 1);
  }

  process.stderr.write(`Error: Unknown command "${command}"\n`);
  printHelp();
  process.exit(2);
}

main();
