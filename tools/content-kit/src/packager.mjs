import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { unzipSync, zipSync } from 'fflate';
import {
  isIgnoredFile,
  makeDiagnostic,
  normalizeSafeRelativePath,
  resolveInsideRoot,
  sha256Prefixed,
} from './utils.mjs';
import { validatePack } from './validate-pack.mjs';

export const SBP_VERSION = '1.0';
export const CHECKSUMS_FILE = 'sbp.checksums.json';

function collectPackFiles(packRootReal, currentDir, relPrefix, outFiles, errors) {
  const entries = fs.readdirSync(currentDir, { withFileTypes: true });
  entries.sort((a, b) => (a.name < b.name ? -1 : a.name > b ? 1 : 0));

  for (const entry of entries) {
    if (isIgnoredFile(entry.name)) continue;
    const abs = path.join(currentDir, entry.name);
    const rel = relPrefix ? `${relPrefix}/${entry.name}` : entry.name;
    if (rel === CHECKSUMS_FILE) continue;

    const lstat = fs.lstatSync(abs);
    if (lstat.isSymbolicLink()) {
      let realTarget;
      try {
        realTarget = fs.realpathSync(abs);
      } catch {
        errors.push(
          makeDiagnostic('SYMLINK_ESCAPE', `Broken or unsafe symbolic link rejected: ${rel}`, {
            file: rel,
          }),
        );
        continue;
      }
      if (realTarget !== packRootReal && !realTarget.startsWith(packRootReal + path.sep)) {
        errors.push(
          makeDiagnostic(
            'SYMLINK_ESCAPE',
            `Symbolic link escapes content pack root and is forbidden: ${rel}`,
            { file: rel },
          ),
        );
        continue;
      }
    }

    const stat = fs.statSync(abs);
    if (stat.isDirectory()) {
      collectPackFiles(packRootReal, abs, rel, outFiles, errors);
    } else if (stat.isFile()) {
      const safe = normalizeSafeRelativePath(rel);
      if (!safe.ok) {
        errors.push(
          makeDiagnostic('PATH_TRAVERSAL', `Unsafe relative path in pack: ${rel}`, { file: rel }),
        );
        continue;
      }
      outFiles.push({ rel: safe.normalized, abs });
    }
  }
}

/**
 * Validate a content pack and bundle it into a deterministic `.sbp` (ZIP) archive
 * containing `sbp.checksums.json`. On any validation or security error, no output file is written.
 */
export function packagePack(packDir, outFilePath, options = {}) {
  const resolvedPackDir = path.resolve(packDir);
  const resolvedOut = path.resolve(outFilePath);

  const validation = validatePack(resolvedPackDir, options);
  if (!validation.valid) {
    return Object.freeze({
      ok: false,
      outFile: resolvedOut,
      pack_id: validation.pack_id,
      version: validation.version,
      stats: validation.stats,
      errors: validation.errors,
      warnings: validation.warnings,
    });
  }

  const packRootReal = fs.realpathSync(resolvedPackDir);
  const collected = [];
  const errors = [];
  collectPackFiles(packRootReal, packRootReal, '', collected, errors);

  if (errors.length > 0) {
    return Object.freeze({
      ok: false,
      outFile: resolvedOut,
      pack_id: validation.pack_id,
      version: validation.version,
      stats: validation.stats,
      errors: Object.freeze(errors),
      warnings: validation.warnings,
    });
  }

  // Deterministic ASCII sort
  collected.sort((a, b) => (a.rel < b.rel ? -1 : a.rel > b.rel ? 1 : 0));

  const zipInput = {};
  const fileChecksums = {};

  for (const item of collected) {
    const bytes = new Uint8Array(fs.readFileSync(item.abs));
    zipInput[item.rel] = bytes;
    fileChecksums[item.rel] = sha256Prefixed(bytes);
  }

  const checksumsManifest = {
    sbp_version: SBP_VERSION,
    pack_id: validation.pack_id,
    pack_version: validation.version,
    generated_at: options.generatedAt || new Date().toISOString(),
    files: fileChecksums,
  };
  const checksumsBytes = new Uint8Array(
    Buffer.from(JSON.stringify(checksumsManifest, null, 2) + '\n', 'utf8'),
  );
  zipInput[CHECKSUMS_FILE] = checksumsBytes;

  const archiveBytes = zipSync(zipInput, { level: 6 });

  const outDir = path.dirname(resolvedOut);
  fs.mkdirSync(outDir, { recursive: true });
  const tmpOut = `${resolvedOut}.${process.pid}.${Date.now()}.tmp`;
  try {
    fs.writeFileSync(tmpOut, archiveBytes);
    fs.renameSync(tmpOut, resolvedOut);
  } catch (err) {
    if (fs.existsSync(tmpOut)) fs.rmSync(tmpOut, { force: true });
    return Object.freeze({
      ok: false,
      outFile: resolvedOut,
      pack_id: validation.pack_id,
      version: validation.version,
      stats: validation.stats,
      errors: Object.freeze([
        makeDiagnostic('WRITE_ERROR', `Failed to write .sbp archive: ${err.message}`),
      ]),
      warnings: validation.warnings,
    });
  }

  return Object.freeze({
    ok: true,
    outFile: resolvedOut,
    pack_id: validation.pack_id,
    version: validation.version,
    fileCount: collected.length,
    sizeBytes: archiveBytes.byteLength,
    checksums: checksumsManifest,
    stats: validation.stats,
    errors: Object.freeze([]),
    warnings: validation.warnings,
  });
}

/**
 * Offline verification of an `.sbp` archive:
 * 1) Anti-Zip-Slip path guard on every ZIP entry before touching disk
 * 2) `sbp.checksums.json` presence, version, exact file-set match & SHA-256 verification
 * 3) Controlled temporary extraction (always cleaned in finally) + full `validatePack`
 */
export function verifySbp(sbpFilePath, options = {}) {
  const resolvedSbp = path.resolve(sbpFilePath);
  const errors = [];
  const warnings = [];

  if (!fs.existsSync(resolvedSbp)) {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: null,
      version: null,
      fileCount: 0,
      errors: Object.freeze([
        makeDiagnostic('SBP_NOT_FOUND', `Archive not found: ${resolvedSbp}`),
      ]),
      warnings: Object.freeze([]),
    });
  }

  let entries;
  try {
    const rawBytes = new Uint8Array(fs.readFileSync(resolvedSbp));
    entries = unzipSync(rawBytes);
  } catch (err) {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: null,
      version: null,
      fileCount: 0,
      errors: Object.freeze([
        makeDiagnostic('INVALID_ARCHIVE', `Failed to unzip .sbp archive: ${err.message}`),
      ]),
      warnings: Object.freeze([]),
    });
  }

  // 1. Zip-Slip guard on all entries before extraction
  const fileEntries = new Map();
  for (const [entryName, bytes] of Object.entries(entries)) {
    if (entryName.endsWith('/')) continue; // skip directory stubs
    const safe = normalizeSafeRelativePath(entryName);
    if (!safe.ok) {
      errors.push(
        makeDiagnostic('ZIP_SLIP_DETECTED', `Unsafe archive entry path rejected: "${entryName}"`, {
          file: entryName,
        }),
      );
      continue;
    }
    fileEntries.set(safe.normalized, bytes);
  }

  if (errors.length > 0) {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: null,
      version: null,
      fileCount: fileEntries.size,
      errors: Object.freeze(errors),
      warnings: Object.freeze(warnings),
    });
  }

  // 2. Checksums manifest validation
  const checksumsRaw = fileEntries.get(CHECKSUMS_FILE);
  if (!checksumsRaw) {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: null,
      version: null,
      fileCount: fileEntries.size,
      errors: Object.freeze([
        makeDiagnostic('MISSING_CHECKSUMS', `Missing required ${CHECKSUMS_FILE} in .sbp archive`, {
          file: CHECKSUMS_FILE,
        }),
      ]),
      warnings: Object.freeze(warnings),
    });
  }

  let checksums;
  try {
    checksums = JSON.parse(Buffer.from(checksumsRaw).toString('utf8'));
  } catch (err) {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: null,
      version: null,
      fileCount: fileEntries.size,
      errors: Object.freeze([
        makeDiagnostic('INVALID_CHECKSUMS', `Invalid JSON in ${CHECKSUMS_FILE}: ${err.message}`, {
          file: CHECKSUMS_FILE,
        }),
      ]),
      warnings: Object.freeze(warnings),
    });
  }

  if (checksums?.sbp_version !== SBP_VERSION || !checksums?.files || typeof checksums.files !== 'object') {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: checksums?.pack_id || null,
      version: checksums?.pack_version || null,
      fileCount: fileEntries.size,
      errors: Object.freeze([
        makeDiagnostic(
          'UNSUPPORTED_SBP_VERSION',
          `Unsupported or malformed ${CHECKSUMS_FILE} (expected sbp_version="${SBP_VERSION}")`,
          { file: CHECKSUMS_FILE },
        ),
      ]),
      warnings: Object.freeze(warnings),
    });
  }

  // 3. Exact file-set & SHA-256 verification
  const declaredFiles = checksums.files;
  for (const [relPath, expectedHash] of Object.entries(declaredFiles)) {
    const safe = normalizeSafeRelativePath(relPath);
    if (!safe.ok) {
      errors.push(
        makeDiagnostic('ZIP_SLIP_DETECTED', `Unsafe path in ${CHECKSUMS_FILE}: "${relPath}"`, {
          file: relPath,
        }),
      );
      continue;
    }
    const bytes = fileEntries.get(safe.normalized);
    if (!bytes) {
      errors.push(
        makeDiagnostic('MISSING_ARCHIVED_FILE', `File listed in ${CHECKSUMS_FILE} missing from archive: ${relPath}`, {
          file: relPath,
        }),
      );
      continue;
    }
    const actualHash = sha256Prefixed(bytes);
    if (actualHash !== expectedHash) {
      errors.push(
        makeDiagnostic(
          'CHECKSUM_MISMATCH',
          `SHA-256 mismatch for ${relPath}: expected ${expectedHash}, got ${actualHash}`,
          { file: relPath },
        ),
      );
    }
  }

  for (const relPath of fileEntries.keys()) {
    if (relPath === CHECKSUMS_FILE) continue;
    if (!(relPath in declaredFiles)) {
      errors.push(
        makeDiagnostic(
          'UNREGISTERED_ARCHIVED_FILE',
          `Archive contains file not listed in ${CHECKSUMS_FILE}: ${relPath}`,
          { file: relPath },
        ),
      );
    }
  }

  if (errors.length > 0) {
    return Object.freeze({
      ok: false,
      sbpFile: resolvedSbp,
      pack_id: checksums.pack_id || null,
      version: checksums.pack_version || null,
      fileCount: Object.keys(declaredFiles).length,
      errors: Object.freeze(errors),
      warnings: Object.freeze(warnings),
    });
  }

  // 4. Controlled temporary extraction + full content-pack validation + guaranteed cleanup
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'study-buddy-sbp-'));
  if (typeof options.onTempDir === 'function') {
    options.onTempDir(tmpDir);
  }

  try {
    for (const [relPath, bytes] of fileEntries.entries()) {
      if (relPath === CHECKSUMS_FILE) continue;
      const target = resolveInsideRoot(tmpDir, relPath);
      if (!target.ok) {
        errors.push(
          makeDiagnostic('ZIP_SLIP_DETECTED', `Failed root containment check: ${relPath}`, {
            file: relPath,
          }),
        );
        continue;
      }
      fs.mkdirSync(path.dirname(target.absPath), { recursive: true });
      fs.writeFileSync(target.absPath, bytes);
    }

    const validation = validatePack(tmpDir, options);
    errors.push(...validation.errors);
    warnings.push(...validation.warnings);

    if (validation.pack_id && checksums.pack_id && validation.pack_id !== checksums.pack_id) {
      errors.push(
        makeDiagnostic(
          'PACK_ID_MISMATCH',
          `${CHECKSUMS_FILE} pack_id "${checksums.pack_id}" != manifest pack_id "${validation.pack_id}"`,
          { file: CHECKSUMS_FILE },
        ),
      );
    }
    if (validation.version && checksums.pack_version && validation.version !== checksums.pack_version) {
      errors.push(
        makeDiagnostic(
          'VERSION_MISMATCH',
          `${CHECKSUMS_FILE} pack_version "${checksums.pack_version}" != manifest version "${validation.version}"`,
          { file: CHECKSUMS_FILE },
        ),
      );
    }

    return Object.freeze({
      ok: errors.length === 0,
      sbpFile: resolvedSbp,
      pack_id: validation.pack_id,
      version: validation.version,
      fileCount: Object.keys(declaredFiles).length,
      stats: validation.stats,
      errors: Object.freeze(errors),
      warnings: Object.freeze(warnings),
    });
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}
