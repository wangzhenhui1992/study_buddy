import fs from 'node:fs';
import path from 'node:path';
import { checkReferences, loadDependencyIndices } from './ref-checker.mjs';
import { checkSafetyAndPedagogy } from './safety-pedagogy.mjs';
import { createSchemaValidator } from './schema-validator.mjs';
import { checkStories } from './story-checker.mjs';
import { DEFAULT_SCHEMAS_DIR, makeDiagnostic, readJsonFile, resolveInsideRoot } from './utils.mjs';

const EMPTY_STATS = Object.freeze({
  units: 0,
  kps: 0,
  materials: 0,
  questions: 0,
  dungeons: 0,
  videos: 0,
  islands: 0,
  stories: 0,
  forgeRecipes: 0,
  shopItems: 0,
  rewards: 0,
  companions: 0,
  questTemplates: 0,
});

/**
 * Run full offline validation on a Study Buddy content pack directory.
 * Returns an immutable result object: { valid, pack_id, version, stats, errors, warnings }.
 */
export function validatePack(packDir, options = {}) {
  const resolvedPackDir = path.resolve(packDir);
  const schemasDir = options.schemasDir || DEFAULT_SCHEMAS_DIR;
  const packsRoot = options.packsRoot ? path.resolve(options.packsRoot) : path.dirname(resolvedPackDir);

  const errors = [];
  const warnings = [];

  if (!fs.existsSync(resolvedPackDir) || !fs.statSync(resolvedPackDir).isDirectory()) {
    errors.push(
      makeDiagnostic('PACK_DIR_NOT_FOUND', `Pack directory not found: ${resolvedPackDir}`),
    );
    return Object.freeze({
      valid: false,
      pack_id: null,
      version: null,
      stats: EMPTY_STATS,
      errors: Object.freeze(errors),
      warnings: Object.freeze(warnings),
    });
  }

  const manifestAbs = path.join(resolvedPackDir, 'pack.manifest.json');
  if (!fs.existsSync(manifestAbs)) {
    errors.push(
      makeDiagnostic('MISSING_MANIFEST', 'Missing pack.manifest.json at pack root', {
        file: 'pack.manifest.json',
      }),
    );
    return Object.freeze({
      valid: false,
      pack_id: null,
      version: null,
      stats: EMPTY_STATS,
      errors: Object.freeze(errors),
      warnings: Object.freeze(warnings),
    });
  }

  const manifestRead = readJsonFile(manifestAbs);
  if (!manifestRead.ok) {
    errors.push(
      makeDiagnostic('INVALID_JSON', `Failed to parse pack.manifest.json: ${manifestRead.error}`, {
        file: 'pack.manifest.json',
      }),
    );
    return Object.freeze({
      valid: false,
      pack_id: null,
      version: null,
      stats: EMPTY_STATS,
      errors: Object.freeze(errors),
      warnings: Object.freeze(warnings),
    });
  }

  const validator = options.schemaValidator || createSchemaValidator(schemasDir);
  const manifestData = manifestRead.data;
  const packId = typeof manifestData?.pack_id === 'string' ? manifestData.pack_id : null;
  const version = typeof manifestData?.version === 'string' ? manifestData.version : null;

  errors.push(...validator.validateDocument('pack-manifest.schema.json', manifestData, 'pack.manifest.json'));

  const files = manifestData?.files || {};
  const loadAndValidateFile = (relPath, schemaFile) => {
    const resolved = resolveInsideRoot(resolvedPackDir, relPath);
    if (!resolved.ok) {
      errors.push(
        makeDiagnostic('PATH_TRAVERSAL', `Unsafe file path in pack.manifest.json: ${relPath} (${resolved.reason})`, {
          file: 'pack.manifest.json',
        }),
      );
      return null;
    }
    if (!fs.existsSync(resolved.absPath)) {
      errors.push(
        makeDiagnostic('MISSING_DECLARED_FILE', `File declared in pack.manifest.json does not exist: ${relPath}`, {
          file: relPath,
        }),
      );
      return null;
    }
    const readRes = readJsonFile(resolved.absPath);
    if (!readRes.ok) {
      errors.push(
        makeDiagnostic('INVALID_JSON', `Failed to parse JSON in ${relPath}: ${readRes.error}`, {
          file: relPath,
        }),
      );
      return null;
    }
    if (packId && readRes.data?.pack_id && readRes.data.pack_id !== packId) {
      errors.push(
        makeDiagnostic(
          'PACK_ID_MISMATCH',
          `File ${relPath} declares pack_id "${readRes.data.pack_id}" which does not match manifest pack_id "${packId}"`,
          { file: relPath },
        ),
      );
    }
    errors.push(...validator.validateDocument(schemaFile, readRes.data, resolved.normalized));
    return { file: resolved.normalized, data: readRes.data };
  };

  const curriculum =
    typeof files.curriculum === 'string'
      ? loadAndValidateFile(files.curriculum, 'curriculum-tree.schema.json')
      : null;

  const loadList = (list, schemaFile) =>
    (Array.isArray(list) ? list : [])
      .map((rel) => loadAndValidateFile(rel, schemaFile))
      .filter(Boolean);

  const bundle = {
    manifest: { file: 'pack.manifest.json', data: manifestData },
    curriculum,
    materials: loadList(files.materials, 'learning-material.schema.json'),
    questions: loadList(files.questions, 'question-item.schema.json'),
    dungeons: loadList(files.dungeons, 'dungeon.schema.json'),
    videos: loadList(files.videos, 'video-lesson.schema.json'),
    gamification: loadList(files.gamification, 'gamification-catalog.schema.json'),
    stories: loadList(files.stories, 'story-chapter.schema.json'),
    shopForge: loadList(files.shop_forge, 'shop-forge.schema.json'),
  };

  const depRes = loadDependencyIndices(manifestData?.dependencies || [], packsRoot);
  errors.push(...depRes.errors);

  const refRes = checkReferences(bundle, depRes.index);
  errors.push(...refRes.errors);
  warnings.push(...refRes.warnings);

  const storyRes = checkStories(bundle);
  errors.push(...storyRes.errors);
  warnings.push(...storyRes.warnings);

  const safetyRes = checkSafetyAndPedagogy(bundle, resolvedPackDir);
  errors.push(...safetyRes.errors);
  warnings.push(...safetyRes.warnings);

  return Object.freeze({
    valid: errors.length === 0,
    pack_id: packId,
    version,
    stats: refRes.stats,
    errors: Object.freeze(errors),
    warnings: Object.freeze(warnings),
  });
}
