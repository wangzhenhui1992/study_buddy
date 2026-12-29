import fs from 'node:fs';
import path from 'node:path';
import Ajv2020 from 'ajv/dist/2020.js';
import { DEFAULT_SCHEMAS_DIR, makeDiagnostic, readJsonFile } from './utils.mjs';

export const REQUIRED_SCHEMA_FILES = Object.freeze([
  'common.schema.json',
  'pack-manifest.schema.json',
  'curriculum-tree.schema.json',
  'learning-material.schema.json',
  'question-item.schema.json',
  'dungeon.schema.json',
  'video-lesson.schema.json',
  'gamification-catalog.schema.json',
  'story-chapter.schema.json',
  'shop-forge.schema.json',
]);

/**
 * Load all Draft 2020-12 JSON Schemas directly from `content-spec/schemas/`
 * (single source of truth, zero duplication) and compile validators.
 */
export function createSchemaValidator(schemasDir = DEFAULT_SCHEMAS_DIR) {
  const ajv = new Ajv2020({
    allErrors: true,
    strict: false,
  });

  const schemaMap = new Map();
  for (const fileName of REQUIRED_SCHEMA_FILES) {
    const absPath = path.join(schemasDir, fileName);
    if (!fs.existsSync(absPath)) {
      throw new Error(`Required schema missing: ${absPath}`);
    }
    const loaded = readJsonFile(absPath);
    if (!loaded.ok) {
      throw new Error(`Failed to parse schema ${fileName}: ${loaded.error}`);
    }
    ajv.addSchema(loaded.data, loaded.data.$id || fileName);
    schemaMap.set(fileName, loaded.data);
  }

  const compiled = new Map();
  for (const [fileName, schemaObj] of schemaMap.entries()) {
    if (fileName === 'common.schema.json') continue;
    const key = schemaObj.$id || fileName;
    const fn = ajv.getSchema(key);
    if (!fn) {
      throw new Error(`Failed to compile schema: ${fileName}`);
    }
    compiled.set(fileName, fn);
  }

  function validateDocument(schemaFileName, data, relFilePath) {
    const validateFn = compiled.get(schemaFileName);
    if (!validateFn) {
      return [
        makeDiagnostic('UNKNOWN_SCHEMA', `Unknown schema: ${schemaFileName}`, {
          file: relFilePath,
        }),
      ];
    }
    const ok = validateFn(data);
    if (ok) return [];
    return (validateFn.errors || []).map((err) =>
      makeDiagnostic(
        'SCHEMA_VALIDATION_ERROR',
        `${err.instancePath || '/'} ${err.message || 'failed schema constraint'}`.trim(),
        {
          file: relFilePath,
          schema: schemaFileName,
          jsonPointer: err.instancePath || '/',
          keyword: err.keyword,
        },
      ),
    );
  }

  return Object.freeze({
    schemaNames: Object.freeze([...schemaMap.keys()]),
    validateDocument,
  });
}
