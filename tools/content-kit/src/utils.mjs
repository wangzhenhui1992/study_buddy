import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

/** Absolute path to the repository root derived from tools/content-kit/src. */
export const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');

/** Canonical Draft 2020-12 JSON Schema directory (single source of truth). */
export const DEFAULT_SCHEMAS_DIR = path.join(REPO_ROOT, 'content-spec', 'schemas');

/** System junk basenames ignored when scanning/packaging a content pack. */
const IGNORED_BASENAMES = new Set(['.DS_Store', 'Thumbs.db', 'desktop.ini']);

export function isIgnoredFile(basename) {
  return IGNORED_BASENAMES.has(basename);
}

/**
 * Normalize a pack-relative path to POSIX forward slashes and verify it cannot
 * escape the root directory (no absolute path, no drive letter, no `..`, no NUL).
 */
export function normalizeSafeRelativePath(rawPath) {
  if (typeof rawPath !== 'string' || rawPath.length === 0) {
    return { ok: false, reason: 'Path must be a non-empty string' };
  }
  if (rawPath.includes('\0')) {
    return { ok: false, reason: 'Path contains NUL byte' };
  }
  const posix = rawPath.replace(/\\/g, '/');
  if (posix.startsWith('/') || /^[a-zA-Z]:/.test(posix)) {
    return { ok: false, reason: `Absolute path is not allowed: ${rawPath}` };
  }
  const segments = posix.split('/');
  if (segments.some((seg) => seg === '..' || seg === '' || seg === '.')) {
    return { ok: false, reason: `Unsafe path segment in: ${rawPath}` };
  }
  return { ok: true, normalized: segments.join('/') };
}

/**
 * Resolve a relative path under rootDir and assert that the resolved path
 * stays strictly inside rootDir.
 */
export function resolveInsideRoot(rootDir, rawRelPath) {
  const safe = normalizeSafeRelativePath(rawRelPath);
  if (!safe.ok) return { ok: false, reason: safe.reason };
  const resolvedRoot = path.resolve(rootDir);
  const target = path.resolve(resolvedRoot, safe.normalized);
  if (target !== resolvedRoot && !target.startsWith(resolvedRoot + path.sep)) {
    return { ok: false, reason: `Resolved path escapes root: ${rawRelPath}` };
  }
  return { ok: true, normalized: safe.normalized, absPath: target };
}

/** Read and parse a UTF-8 JSON file, returning { ok, data, raw, error }. */
export function readJsonFile(absPath) {
  try {
    const raw = fs.readFileSync(absPath, 'utf8');
    const data = JSON.parse(raw);
    return { ok: true, data, raw };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
}

/** Compute `sha256:<hex>` digest for a Buffer, Uint8Array, or UTF-8 string. */
export function sha256Prefixed(input) {
  const hash = crypto.createHash('sha256');
  hash.update(input);
  return `sha256:${hash.digest('hex')}`;
}

/** Create a structured diagnostic entry without mutating callers. */
export function makeDiagnostic(code, message, extra = {}) {
  return Object.freeze({
    code,
    message,
    ...extra,
  });
}
