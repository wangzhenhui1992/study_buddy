import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { GAME_MODE_COMPAT_MATRIX, isGameplayCompatibleWithMode } from '../src/game-mode-compat.mjs';
import { checkReferences } from '../src/ref-checker.mjs';
import { checkSafetyAndPedagogy } from '../src/safety-pedagogy.mjs';
import { createSchemaValidator } from '../src/schema-validator.mjs';
import { readJsonFile, REPO_ROOT } from '../src/utils.mjs';
import { validatePack } from '../src/validate-pack.mjs';

const STARTER_PACK = path.join(REPO_ROOT, 'content', 'packs', 'sh-2026-g1s1-starter');

function loadFullStarterBundle() {
  const load = (rel) => ({ file: rel, data: readJsonFile(path.join(STARTER_PACK, rel)).data });
  return {
    manifest: load('pack.manifest.json'),
    curriculum: load('curriculum.json'),
    materials: [load('materials/g1s1-starter-materials.json')],
    questions: [load('questions/g1s1-starter-questions.json')],
    dungeons: [load('dungeons/g1s1-starter-dungeons.json')],
    videos: [load('videos/g1s1-math-u1-add10-video.json')],
    gamification: [load('gamification/starter-catalog.json')],
    stories: [load('stories/g1s1-starter-stories.json')],
    shopForge: [load('shop_forge/g1s1-starter-shop-forge.json')],
  };
}

test('game-mode compatibility matrix enforces all 5 modes accurately', () => {
  assert.equal(Object.keys(GAME_MODE_COMPAT_MATRIX).length, 5);
  assert.equal(isGameplayCompatibleWithMode('bridge_builder', 'fill_blank_tiles'), true);
  assert.equal(isGameplayCompatibleWithMode('bridge_builder', 'step_by_step_guided'), false);
  assert.equal(isGameplayCompatibleWithMode('magic_kitchen', 'true_false_visual'), true);
  assert.equal(isGameplayCompatibleWithMode('bubble_sorting', 'sorting_buckets'), true);
  assert.equal(isGameplayCompatibleWithMode('bubble_sorting', 'step_by_step_guided'), false);
  assert.equal(isGameplayCompatibleWithMode('boss_beam_battle', 'step_by_step_guided'), true);
  assert.equal(isGameplayCompatibleWithMode('boss_beam_battle', 'spot_and_tap'), true);
  assert.equal(isGameplayCompatibleWithMode('treasure_hunt', 'spot_and_tap'), true);
  assert.equal(isGameplayCompatibleWithMode('treasure_hunt', 'sorting_buckets'), false);
});

test('blocks incompatible game_mode <-> gameplay_type and non-craft_material drops', () => {
  const bundle = loadFullStarterBundle();
  // Assign bubble_sorting to a dungeon referencing step_by_step_guided (q.g1s1.math.u01_kp02_002)
  bundle.dungeons[0].data.dungeons[3].game_mode.kind = 'bubble_sorting';
  bundle.dungeons[0].data.dungeons[3].challenge_source.question_ids.push('q.g1s1.math.u01_kp02_002');
  // Put a pet_snack into material_drops and invalid min_qty > max_qty
  bundle.dungeons[0].data.dungeons[0].rewards.material_drops.push(
    { reward_id: 'rew.pet_snack.honey_pinecone', min_qty: 1, max_qty: 2 },
    { reward_id: 'rew.mat.acorn_wood', min_qty: 4, max_qty: 2 },
  );
  // Add dangling island_id and story_triggers
  bundle.dungeons[0].data.dungeons[0].map_node.island_id = 'isl.g9.missing_island';
  bundle.dungeons[0].data.dungeons[0].story_triggers.victory_story_id = 'sty.g1s1.missing_story';

  const res = checkReferences(bundle);
  assert.ok(
    res.errors.some(
      (e) =>
        e.code === 'GAME_MODE_INCOMPATIBLE_QUESTION' &&
        e.entityId === 'dng.g1s1.literacy.u01_green_island' &&
        e.questionId === 'q.g1s1.math.u01_kp02_002',
    ),
  );
  assert.ok(res.errors.some((e) => e.code === 'INVALID_MATERIAL_DROP' && e.targetId === 'rew.pet_snack.honey_pinecone'));
  assert.ok(res.errors.some((e) => e.code === 'INVALID_QUANTITY_RANGE' && e.targetId === 'rew.mat.acorn_wood'));
  assert.ok(res.errors.some((e) => e.code === 'DANGLING_REFERENCE' && e.targetId === 'isl.g9.missing_island'));
  assert.ok(res.errors.some((e) => e.code === 'DANGLING_REFERENCE' && e.targetId === 'sty.g1s1.missing_story'));
});

test('blocks forge guaranteed_success=false, fail_rate fields, non-equipment upgrade, and level > max_upgrade_level', () => {
  const validator = createSchemaValidator();
  const bundle = loadFullStarterBundle();
  const sfDoc = bundle.shopForge[0].data;

  // 1. Schema + safety check reject guaranteed_success=false and forbidden fail_rate
  const badGuarantee = structuredClone(sfDoc);
  badGuarantee.forge.recipes[0].guaranteed_success = false;
  badGuarantee.forge.recipes[0].fail_rate = 0.2;
  assert.ok(validator.validateDocument('shop-forge.schema.json', badGuarantee, 'shop_forge/bad.json').length > 0);
  const safetyErrs = checkSafetyAndPedagogy({
    shopForge: [{ file: 'shop_forge/bad.json', data: badGuarantee }],
  });
  assert.ok(safetyErrs.errors.some((e) => e.code === 'FORGE_UNSAFE_GUARANTEE'));

  // 2. Ref check rejects upgrade targeting pet_snack and target_level > max_upgrade_level
  const badUpgradeBundle = loadFullStarterBundle();
  badUpgradeBundle.shopForge[0].data.forge.recipes.push(
    {
      recipe_id: 'rec.g1s1.bad_upgrade_snack',
      recipe_type: 'upgrade',
      name: '错误升级零食',
      description: '测试非装备升级拦截',
      guaranteed_success: true,
      stardust_cost: 10,
      ingredients: [{ reward_id: 'rew.mat.acorn_wood', quantity: 1 }],
      output: { reward_id: 'rew.pet_snack.honey_pinecone', quantity: 1, target_level: 2 },
    },
    {
      recipe_id: 'rec.g1s1.bad_upgrade_lv6',
      recipe_type: 'upgrade',
      name: '超上限升级',
      description: '测试超最大强化等级拦截',
      guaranteed_success: true,
      stardust_cost: 10,
      ingredients: [{ reward_id: 'rew.mat.starlight_oak', quantity: 1 }],
      output: { reward_id: 'rew.equip.star_calc_wand', quantity: 1, target_level: 6 },
    },
  );
  const refRes = checkReferences(badUpgradeBundle);
  assert.ok(refRes.errors.some((e) => e.code === 'INVALID_UPGRADE_TARGET' && e.entityId === 'rec.g1s1.bad_upgrade_snack'));
  assert.ok(refRes.errors.some((e) => e.code === 'UPGRADE_LEVEL_EXCEEDS_MAX' && e.entityId === 'rec.g1s1.bad_upgrade_lv6'));
});

test('blocks shop non-stardust currency, anti_monetization_declaration violation, excessive discount, and dangling rotation item', () => {
  const validator = createSchemaValidator();
  const bundle = loadFullStarterBundle();
  const badShop = structuredClone(bundle.shopForge[0].data);
  badShop.shop.anti_monetization_declaration.no_gacha_or_lootbox = false;
  badShop.shop.items[0].currency = 'cny';
  badShop.shop.daily_rotation_pool.push({ shop_item_id: 'shp.g1s1.nonexistent', discount_pct: 60 });

  const schemaErrs = validator.validateDocument('shop-forge.schema.json', badShop, 'shop_forge/bad-shop.json');
  assert.ok(schemaErrs.some((e) => e.jsonPointer.includes('/shop/anti_monetization_declaration/no_gacha_or_lootbox')));
  assert.ok(schemaErrs.some((e) => e.jsonPointer.includes('/shop/items/0/currency')));
  assert.ok(schemaErrs.some((e) => e.jsonPointer.includes('/discount_pct')));

  const safetyRes = checkSafetyAndPedagogy({
    shopForge: [{ file: 'shop_forge/bad-shop.json', data: badShop }],
  });
  assert.ok(safetyRes.errors.some((e) => e.code === 'SHOP_ANTI_MONETIZATION_VIOLATION'));
  assert.ok(safetyRes.errors.some((e) => e.code === 'SHOP_INVALID_CURRENCY'));
  assert.ok(safetyRes.errors.some((e) => e.code === 'SHOP_INVALID_DISCOUNT'));

  bundle.shopForge[0].data = badShop;
  const refRes = checkReferences(bundle);
  assert.ok(
    refRes.errors.some((e) => e.code === 'DANGLING_REFERENCE' && e.targetId === 'shp.g1s1.nonexistent'),
  );
});

test('blocks non-ascending companion evolution_stages and external URLs inside stories/shop_forge', () => {
  const bundle = loadFullStarterBundle();
  bundle.gamification[0].data.companions[0].evolution_stages[2].min_bond_points = 100; // not strictly ascending
  bundle.stories[0].data.stories[0].nodes[0].text = '请访问 https://evil.example.com 看故事';
  bundle.shopForge[0].data.forge.recipes[0].description = '打开 www.bad-shop.example 领取';

  const res = checkSafetyAndPedagogy(bundle);
  assert.ok(res.errors.some((e) => e.code === 'COMPANION_EVOLUTION_ORDER' && e.entityId === 'cmp.mili_fox'));
  assert.ok(
    res.errors.some((e) => e.code === 'CHILD_SAFETY_URL' && e.file === 'stories/g1s1-starter-stories.json'),
  );
  assert.ok(
    res.errors.some((e) => e.code === 'CHILD_SAFETY_URL' && e.file === 'shop_forge/g1s1-starter-shop-forge.json'),
  );
});

test('remains 100% backward compatible with legacy v1.0 packs lacking stories, shop_forge, game_mode, and pet evolutions', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-v1-compat-'));
  try {
    const legacyDir = path.join(tmpDir, 'legacy-pack');
    fs.cpSync(STARTER_PACK, legacyDir, { recursive: true });

    // Strip v1.0-optional extensions from manifest, dungeons, and gamification
    const manifestPath = path.join(legacyDir, 'pack.manifest.json');
    const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
    delete manifest.files.stories;
    delete manifest.files.shop_forge;
    fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2), 'utf8');

    fs.rmSync(path.join(legacyDir, 'stories'), { recursive: true, force: true });
    fs.rmSync(path.join(legacyDir, 'shop_forge'), { recursive: true, force: true });

    const dngPath = path.join(legacyDir, 'dungeons', 'g1s1-starter-dungeons.json');
    const dng = JSON.parse(fs.readFileSync(dngPath, 'utf8'));
    for (const d of dng.dungeons) {
      delete d.game_mode;
      delete d.map_node;
      delete d.story_triggers;
      delete d.rewards.material_drops;
    }
    fs.writeFileSync(dngPath, JSON.stringify(dng, null, 2), 'utf8');

    const gamPath = path.join(legacyDir, 'gamification', 'starter-catalog.json');
    const gam = JSON.parse(fs.readFileSync(gamPath, 'utf8'));
    for (const c of gam.companions) {
      delete c.evolution_stages;
      delete c.pet_skill;
      delete c.allowed_gear_slot;
      delete c.pet_interactions;
    }
    fs.writeFileSync(gamPath, JSON.stringify(gam, null, 2), 'utf8');

    const res = validatePack(legacyDir);
    assert.equal(res.valid, true, JSON.stringify(res.errors, null, 2));
    assert.deepEqual(res.errors, []);
    assert.deepEqual(res.warnings, []);
    assert.equal(res.stats.stories, 0);
    assert.equal(res.stats.forgeRecipes, 0);
    assert.equal(res.stats.shopItems, 0);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('enforces boss_challenge -> boss_beam_battle when game_mode is set while allowing omitted game_mode', () => {
  const validator = createSchemaValidator();
  const bundle = loadFullStarterBundle();
  const dngDoc = structuredClone(bundle.dungeons[0].data);

  // 1. Negative: boss_challenge with game_mode.kind = "bridge_builder" must be rejected
  const boss = dngDoc.dungeons.find((d) => d.dungeon_type === 'boss_challenge');
  assert.ok(boss);
  boss.game_mode.kind = 'bridge_builder';
  const schemaErrs = validator.validateDocument('dungeon.schema.json', dngDoc, 'dungeons/bad-boss.json');
  assert.ok(schemaErrs.some((e) => e.jsonPointer.includes('/game_mode/kind')));

  bundle.dungeons[0].data = dngDoc;
  const refRes = checkReferences(bundle);
  assert.ok(
    refRes.errors.some((e) => e.code === 'BOSS_GAME_MODE_REQUIRED' && e.entityId === boss.dungeon_id),
  );

  // 2. Positive: legacy v1.0 boss_challenge omitting game_mode still passes
  const legacyDoc = structuredClone(dngDoc);
  const legacyBoss = legacyDoc.dungeons.find((d) => d.dungeon_type === 'boss_challenge');
  delete legacyBoss.game_mode;
  assert.deepEqual(validator.validateDocument('dungeon.schema.json', legacyDoc, 'dungeons/legacy-boss.json'), []);
  bundle.dungeons[0].data = legacyDoc;
  const legacyRefRes = checkReferences(bundle);
  assert.equal(
    legacyRefRes.errors.some((e) => e.code === 'BOSS_GAME_MODE_REQUIRED'),
    false,
  );
});

test('accepts forge recipe omitting optional stardust_cost', () => {
  const validator = createSchemaValidator();
  const bundle = loadFullStarterBundle();
  const sfDoc = structuredClone(bundle.shopForge[0].data);
  delete sfDoc.forge.recipes[0].stardust_cost;

  const schemaErrs = validator.validateDocument('shop-forge.schema.json', sfDoc, 'shop_forge/no-cost.json');
  assert.deepEqual(schemaErrs, []);

  bundle.shopForge[0].data = sfDoc;
  assert.deepEqual(checkReferences(bundle).errors, []);
  assert.deepEqual(checkSafetyAndPedagogy(bundle).errors, []);
});

test('blocks equipment stat_bonuses exceeding fairness caps in both schema and safety-pedagogy', () => {
  const validator = createSchemaValidator();
  const bundle = loadFullStarterBundle();
  const gamDoc = structuredClone(bundle.gamification[0].data);

  const packEquip = gamDoc.rewards.find((r) => r.reward_id === 'rew.equip.pinecone_pack');
  const wandEquip = gamDoc.rewards.find((r) => r.reward_id === 'rew.equip.star_calc_wand');
  assert.ok(packEquip && wandEquip);

  // Exceed stardust_bonus (> 0.25) and free_l1_hint (> 1) and combo_sparkle_visual (> 3)
  packEquip.equipment_config.stat_bonuses[0].value = 9999;
  wandEquip.equipment_config.stat_bonuses[0].value = 2;
  wandEquip.equipment_config.stat_bonuses[1].value = 5;

  const schemaErrs = validator.validateDocument('gamification-catalog.schema.json', gamDoc, 'gamification/op.json');
  assert.ok(schemaErrs.length >= 3, `Expected >= 3 schema errors, got ${JSON.stringify(schemaErrs)}`);

  bundle.gamification[0].data = gamDoc;
  const safetyRes = checkSafetyAndPedagogy(bundle);
  const capErrs = safetyRes.errors.filter((e) => e.code === 'EQUIPMENT_STAT_CAP_EXCEEDED');
  assert.ok(capErrs.some((e) => e.entityId === 'rew.equip.pinecone_pack' && e.statCode === 'stardust_bonus'));
  assert.ok(capErrs.some((e) => e.entityId === 'rew.equip.star_calc_wand' && e.statCode === 'free_l1_hint'));
  assert.ok(capErrs.some((e) => e.entityId === 'rew.equip.star_calc_wand' && e.statCode === 'combo_sparkle_visual'));
});

