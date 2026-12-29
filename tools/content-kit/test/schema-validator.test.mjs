import assert from 'node:assert/strict';
import path from 'node:path';
import test from 'node:test';
import { createSchemaValidator, REQUIRED_SCHEMA_FILES } from '../src/schema-validator.mjs';
import { readJsonFile, REPO_ROOT } from '../src/utils.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

test('loads and compiles all 10 canonical Draft 2020-12 schemas from content-spec/schemas', () => {
  const validator = createSchemaValidator();
  assert.equal(validator.schemaNames.length, 10);
  assert.deepEqual(validator.schemaNames, REQUIRED_SCHEMA_FILES);
});

test('validates all 9 golden starter pack JSON documents with zero errors', () => {
  const validator = createSchemaValidator();
  const cases = [
    ['pack.manifest.json', 'pack-manifest.schema.json'],
    ['curriculum.json', 'curriculum-tree.schema.json'],
    ['materials/g1s1-starter-materials.json', 'learning-material.schema.json'],
    ['questions/g1s1-starter-questions.json', 'question-item.schema.json'],
    ['dungeons/g1s1-starter-dungeons.json', 'dungeon.schema.json'],
    ['videos/g1s1-math-u1-add10-video.json', 'video-lesson.schema.json'],
    ['gamification/starter-catalog.json', 'gamification-catalog.schema.json'],
    ['stories/g1s1-starter-stories.json', 'story-chapter.schema.json'],
    ['shop_forge/g1s1-starter-shop-forge.json', 'shop-forge.schema.json'],
  ];

  for (const [relPath, schemaName] of cases) {
    const loaded = readJsonFile(path.join(STARTER_PACK, relPath));
    assert.equal(loaded.ok, true, `Failed to read ${relPath}: ${loaded.error}`);
    const errs = validator.validateDocument(schemaName, loaded.data, relPath);
    assert.deepEqual(errs, [], `Unexpected schema errors in ${relPath}: ${JSON.stringify(errs)}`);
  }
});

test('rejects missing required fields, invalid enum, and external URL with exact jsonPointer', () => {
  const validator = createSchemaValidator();
  const loaded = readJsonFile(path.join(STARTER_PACK, 'questions/g1s1-starter-questions.json'));
  assert.equal(loaded.ok, true);

  // 1. Missing required field
  const missingField = structuredClone(loaded.data);
  delete missingField.questions[0].hint_ladder;
  const e1 = validator.validateDocument('question-item.schema.json', missingField, 'questions/test.json');
  assert.ok(e1.length > 0);
  assert.equal(e1[0].code, 'SCHEMA_VALIDATION_ERROR');
  assert.equal(e1[0].file, 'questions/test.json');

  // 2. Invalid gameplay_type enum
  const badEnum = structuredClone(loaded.data);
  badEnum.questions[0].gameplay_type = 'essay_free_text';
  const e2 = validator.validateDocument('question-item.schema.json', badEnum, 'questions/test.json');
  assert.ok(e2.some((e) => e.jsonPointer.includes('/questions/0/gameplay_type')));

  // 3. External URL in SafeText
  const badUrl = structuredClone(loaded.data);
  badUrl.questions[0].prompt.text = '打开 https://example.com 看视频';
  const e3 = validator.validateDocument('question-item.schema.json', badUrl, 'questions/test.json');
  assert.ok(e3.some((e) => e.jsonPointer.includes('/questions/0/prompt/text')));
});
