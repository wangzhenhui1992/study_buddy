import fs from 'node:fs';
import path from 'node:path';
import { isGameplayCompatibleWithMode } from './game-mode-compat.mjs';
import { makeDiagnostic, readJsonFile, resolveInsideRoot } from './utils.mjs';

function isPlainObject(val) {
  return val !== null && typeof val === 'object' && !Array.isArray(val);
}

function createEmptyIndex() {
  return {
    unitIds: new Map(),
    kpIds: new Map(),
    materialIds: new Map(),
    questionIds: new Map(),
    dungeonIds: new Map(),
    videoIds: new Map(),
    rewardIds: new Map(),
    companionIds: new Map(),
    questTemplateIds: new Map(),
    islandIds: new Map(),
    storyIds: new Map(),
    recipeIds: new Map(),
    shopItemIds: new Map(),
    questionGameplayTypes: new Map(),
    rewardDetails: new Map(),
  };
}

function registerId(map, id, file, entityType, errors) {
  if (!id) return;
  if (map.has(id)) {
    errors.push(
      makeDiagnostic(
        'DUPLICATE_ENTITY_ID',
        `Duplicate ${entityType} "${id}" (already defined in ${map.get(id)})`,
        { file, entityType, entityId: id },
      ),
    );
    return;
  }
  map.set(id, file);
}

/**
 * Extract all entity IDs from a parsed pack bundle into a fresh index.
 */
export function buildEntityIndex(bundle) {
  const index = createEmptyIndex();
  const errors = [];

  if (bundle.curriculum?.data?.units) {
    const file = bundle.curriculum.file;
    for (const unit of bundle.curriculum.data.units) {
      registerId(index.unitIds, unit.unit_id, file, 'unit_id', errors);
      for (const kp of unit.knowledge_points || []) {
        registerId(index.kpIds, kp.kp_id, file, 'kp_id', errors);
      }
    }
  }

  for (const doc of bundle.materials || []) {
    for (const m of doc.data?.materials || []) {
      registerId(index.materialIds, m.material_id, doc.file, 'material_id', errors);
    }
  }

  for (const doc of bundle.questions || []) {
    for (const q of doc.data?.questions || []) {
      registerId(index.questionIds, q.question_id, doc.file, 'question_id', errors);
      if (q.question_id && q.gameplay_type && !index.questionGameplayTypes.has(q.question_id)) {
        index.questionGameplayTypes.set(q.question_id, q.gameplay_type);
      }
    }
  }

  for (const doc of bundle.dungeons || []) {
    for (const dg of doc.data?.dungeons || []) {
      registerId(index.dungeonIds, dg.dungeon_id, doc.file, 'dungeon_id', errors);
    }
  }

  for (const doc of bundle.videos || []) {
    for (const v of doc.data?.videos || []) {
      registerId(index.videoIds, v.video_id, doc.file, 'video_id', errors);
    }
  }

  for (const doc of bundle.gamification || []) {
    for (const r of doc.data?.rewards || []) {
      registerId(index.rewardIds, r.reward_id, doc.file, 'reward_id', errors);
      if (r.reward_id && !index.rewardDetails.has(r.reward_id)) {
        index.rewardDetails.set(r.reward_id, {
          category: r.category,
          equipment_config: r.equipment_config || null,
        });
      }
    }
    for (const c of doc.data?.companions || []) {
      registerId(index.companionIds, c.companion_id, doc.file, 'companion_id', errors);
    }
    for (const qt of doc.data?.quest_templates || []) {
      registerId(index.questTemplateIds, qt.template_id, doc.file, 'template_id', errors);
    }
  }

  for (const doc of bundle.stories || []) {
    for (const isl of doc.data?.islands || []) {
      registerId(index.islandIds, isl.island_id, doc.file, 'island_id', errors);
    }
    for (const st of doc.data?.stories || []) {
      registerId(index.storyIds, st.story_id, doc.file, 'story_id', errors);
    }
  }

  for (const doc of bundle.shopForge || []) {
    for (const rec of doc.data?.forge?.recipes || []) {
      registerId(index.recipeIds, rec.recipe_id, doc.file, 'recipe_id', errors);
    }
    for (const item of doc.data?.shop?.items || []) {
      registerId(index.shopItemIds, item.shop_item_id, doc.file, 'shop_item_id', errors);
    }
  }

  return { index, errors };
}

/**
 * Load read-only entity IDs from declared `dependencies` packs under `packsRoot`.
 */
export function loadDependencyIndices(dependencies = [], packsRoot) {
  const combined = createEmptyIndex();
  const errors = [];
  if (!Array.isArray(dependencies) || dependencies.length === 0) {
    return { index: combined, errors };
  }

  for (const depPackId of dependencies) {
    const depDir = path.join(packsRoot, depPackId);
    const manifestPath = path.join(depDir, 'pack.manifest.json');
    if (!fs.existsSync(manifestPath)) {
      errors.push(
        makeDiagnostic(
          'MISSING_DEPENDENCY_PACK',
          `Declared dependency pack "${depPackId}" not found under ${packsRoot}`,
          { file: 'pack.manifest.json', entityId: depPackId },
        ),
      );
      continue;
    }

    const mRead = readJsonFile(manifestPath);
    if (!mRead.ok) {
      errors.push(
        makeDiagnostic(
          'INVALID_DEPENDENCY_PACK',
          `Failed to read dependency pack "${depPackId}": ${mRead.error}`,
          { file: 'pack.manifest.json', entityId: depPackId },
        ),
      );
      continue;
    }

    const files = mRead.data?.files || {};
    const loadList = (list) =>
      (Array.isArray(list) ? list : [])
        .map((rel) => {
          const r = resolveInsideRoot(depDir, rel);
          if (!r.ok || !fs.existsSync(r.absPath)) return null;
          const j = readJsonFile(r.absPath);
          return j.ok ? { file: `${depPackId}/${rel}`, data: j.data } : null;
        })
        .filter(Boolean);

    let curriculum = null;
    if (files.curriculum) {
      const r = resolveInsideRoot(depDir, files.curriculum);
      if (r.ok && fs.existsSync(r.absPath)) {
        const j = readJsonFile(r.absPath);
        if (j.ok) curriculum = { file: `${depPackId}/${files.curriculum}`, data: j.data };
      }
    }

    const depBundle = {
      curriculum,
      materials: loadList(files.materials),
      questions: loadList(files.questions),
      dungeons: loadList(files.dungeons),
      videos: loadList(files.videos),
      gamification: loadList(files.gamification),
      stories: loadList(files.stories),
      shopForge: loadList(files.shop_forge),
    };

    const { index: depIndex } = buildEntityIndex(depBundle);
    for (const key of Object.keys(combined)) {
      for (const [id, file] of depIndex[key].entries()) {
        if (!combined[key].has(id)) combined[key].set(id, file);
      }
    }
  }

  return { index: combined, errors };
}

function validateQuestionAnswer(q, file, errors, warnings) {
  const qid = q.question_id;
  const gt = q.gameplay_type;
  const inter = q.interaction || {};
  const ans = q.answer?.value;

  const fail = (message) => {
    errors.push(
      makeDiagnostic('ANSWER_MISMATCH', `Question "${qid}" (${gt}): ${message}`, {
        file,
        entityId: qid,
        gameplayType: gt,
      }),
    );
  };

  if (gt === 'single_choice_visual' || gt === 'true_false_visual' || gt === 'audio_listen_pick') {
    const optIds = new Set((inter.options || []).map((o) => o.id));
    if (typeof ans !== 'string' || !optIds.has(ans)) {
      fail(`answer.value "${String(ans)}" is not in interaction.options [${[...optIds].join(', ')}]`);
    }
    if (gt === 'true_false_visual' && (!optIds.has('T') || !optIds.has('F'))) {
      warnings.push(
        makeDiagnostic(
          'TRUE_FALSE_CONVENTION',
          `Question "${qid}": true_false_visual options should use ids "T" and "F"`,
          { file, entityId: qid },
        ),
      );
    }
    if (gt === 'audio_listen_pick' && !q.prompt?.listen_audio) {
      fail('audio_listen_pick requires prompt.listen_audio');
    }
    return;
  }

  if (gt === 'multi_choice_visual') {
    const optIds = new Set((inter.options || []).map((o) => o.id));
    if (!Array.isArray(ans) || ans.length === 0) {
      fail('answer.value must be a non-empty array of option ids');
      return;
    }
    if (new Set(ans).size !== ans.length) {
      fail('answer.value contains duplicate option ids');
    }
    for (const id of ans) {
      if (typeof id !== 'string' || !optIds.has(id)) {
        fail(`answer.value item "${String(id)}" is not in interaction.options`);
      }
    }
    return;
  }

  if (gt === 'matching_pairs') {
    const expected = {};
    const leftSeen = new Set();
    const rightSeen = new Set();
    for (const p of inter.pairs || []) {
      if (leftSeen.has(p.left_id) || rightSeen.has(p.right_id)) {
        fail(`duplicate pair endpoint (${p.left_id} / ${p.right_id})`);
      }
      leftSeen.add(p.left_id);
      rightSeen.add(p.right_id);
      expected[p.left_id] = p.right_id;
    }
    if (!isPlainObject(ans)) {
      fail('answer.value must be an object mapping left_id -> right_id');
      return;
    }
    const keys = Object.keys(ans);
    if (keys.length !== Object.keys(expected).length) {
      fail(`answer.value has ${keys.length} pairs, expected ${Object.keys(expected).length}`);
      return;
    }
    for (const [l, r] of Object.entries(expected)) {
      if (ans[l] !== r) {
        fail(`pair mapping mismatch for "${l}": expected "${r}", got "${String(ans[l])}"`);
      }
    }
    return;
  }

  if (gt === 'sorting_buckets') {
    const bucketIds = new Set((inter.buckets || []).map((b) => b.bucket_id));
    const expected = {};
    for (const it of inter.bucket_items || []) {
      if (!bucketIds.has(it.target_bucket_id)) {
        fail(`bucket_item "${it.item_id}" references unknown bucket_id "${it.target_bucket_id}"`);
      }
      expected[it.item_id] = it.target_bucket_id;
    }
    if (!isPlainObject(ans)) {
      fail('answer.value must be an object mapping item_id -> bucket_id');
      return;
    }
    if (Object.keys(ans).length !== Object.keys(expected).length) {
      fail(`answer.value has ${Object.keys(ans).length} entries, expected ${Object.keys(expected).length}`);
      return;
    }
    for (const [itemId, bucketId] of Object.entries(expected)) {
      if (ans[itemId] !== bucketId) {
        fail(`bucket mapping mismatch for "${itemId}": expected "${bucketId}", got "${String(ans[itemId])}"`);
      }
    }
    return;
  }

  if (gt === 'ordering_sequence') {
    const seqIds = (inter.sequence_items || []).map((s) => s.item_id);
    const seqSet = new Set(seqIds);
    if (!Array.isArray(ans) || ans.length !== seqIds.length) {
      fail(`answer.value must be an ordered array of ${seqIds.length} item_ids`);
      return;
    }
    if (new Set(ans).size !== ans.length || ans.some((id) => !seqSet.has(id))) {
      fail('answer.value must be an exact permutation of interaction.sequence_items[].item_id');
    }
    return;
  }

  if (gt === 'fill_blank_tiles') {
    const tileIds = new Set((inter.tile_bank || []).map((t) => t.id));
    if (!Array.isArray(ans) || ans.length === 0) {
      fail('answer.value must be a non-empty array of tile ids');
      return;
    }
    for (const tid of ans) {
      if (typeof tid !== 'string' || !tileIds.has(tid)) {
        fail(`tile id "${String(tid)}" is not in interaction.tile_bank`);
      }
    }
    const blanks = (String(inter.template_text || '').match(/___/g) || []).length;
    if (blanks > 0 && ans.length !== blanks) {
      fail(`template_text contains ${blanks} blanks ("___"), but answer.value has ${ans.length} entries`);
    }
    return;
  }

  if (gt === 'speak_repeat') {
    const target = inter.target_utterance?.text;
    if (typeof ans !== 'string' || ans.trim().length === 0) {
      fail('answer.value must be a non-empty string for speak_repeat');
    } else if (target && ans.trim() !== target.trim()) {
      fail(`answer.value "${ans}" does not match target_utterance.text "${target}"`);
    }
    return;
  }

  if (gt === 'step_by_step_guided') {
    const steps = inter.steps || [];
    const expected = [];
    for (const step of steps) {
      const optIds = new Set((step.options || []).map((o) => o.id));
      if (!optIds.has(step.correct_option_id)) {
        fail(`step "${step.step_id}" correct_option_id "${step.correct_option_id}" not in step.options`);
      }
      expected.push(step.correct_option_id);
    }
    if (!Array.isArray(ans) || ans.length !== expected.length || ans.some((v, i) => v !== expected[i])) {
      fail(`answer.value ${JSON.stringify(ans)} does not match steps' correct_option_ids ${JSON.stringify(expected)}`);
    }
    return;
  }

  if (gt === 'spot_and_tap') {
    const hotspotIds = new Set((inter.hotspots || []).map((h) => h.hotspot_id));
    if (!Array.isArray(ans) || ans.length === 0) {
      fail('answer.value must be a non-empty array of hotspot_ids');
      return;
    }
    if (new Set(ans).size !== ans.length) {
      fail('answer.value contains duplicate hotspot_ids');
    }
    for (const hid of ans) {
      if (typeof hid !== 'string' || !hotspotIds.has(hid)) {
        fail(`hotspot_id "${String(hid)}" not found in interaction.hotspots`);
      }
    }
  }
}

/**
 * Verify all cross-file references and 11 gameplay template answer invariants.
 */
export function checkReferences(bundle, externalIndex = null) {
  const { index, errors } = buildEntityIndex(bundle);
  const warnings = [];

  const hasId = (bucket, id) => index[bucket].has(id) || Boolean(externalIndex?.[bucket]?.has(id));
  const getQuestionGameplayType = (qid) =>
    index.questionGameplayTypes.get(qid) || externalIndex?.questionGameplayTypes?.get(qid) || null;
  const getRewardDetail = (rid) =>
    index.rewardDetails.get(rid) || externalIndex?.rewardDetails?.get(rid) || null;

  const requireRef = (bucket, id, file, ownerId, field) => {
    if (!id) return;
    if (!hasId(bucket, id)) {
      errors.push(
        makeDiagnostic(
          'DANGLING_REFERENCE',
          `Dangling reference "${id}" in ${ownerId} (${field})`,
          { file, entityId: ownerId, field, targetId: id },
        ),
      );
    }
  };

  // 1. Curriculum prerequisites & soft_prerequisites
  if (bundle.curriculum?.data?.units) {
    const file = bundle.curriculum.file;
    for (const unit of bundle.curriculum.data.units) {
      for (const kp of unit.knowledge_points || []) {
        for (const pre of kp.prerequisites || []) {
          requireRef('kpIds', pre, file, kp.kp_id, 'prerequisites');
        }
        for (const soft of kp.soft_prerequisites || []) {
          requireRef('kpIds', soft, file, kp.kp_id, 'soft_prerequisites');
        }
      }
    }
  }

  // 2. Materials
  for (const doc of bundle.materials || []) {
    for (const m of doc.data?.materials || []) {
      for (const k of m.kp_ids || []) requireRef('kpIds', k, doc.file, m.material_id, 'kp_ids');
      for (const qid of m.quick_check_question_ids || []) {
        requireRef('questionIds', qid, doc.file, m.material_id, 'quick_check_question_ids');
      }
      if (m.related_video_id) {
        requireRef('videoIds', m.related_video_id, doc.file, m.material_id, 'related_video_id');
      }
    }
  }

  // 3. Questions + 11 gameplay template answer checks
  for (const doc of bundle.questions || []) {
    for (const q of doc.data?.questions || []) {
      for (const k of q.kp_ids || []) requireRef('kpIds', k, doc.file, q.question_id, 'kp_ids');
      for (const ed of q.error_diagnosis || []) {
        if (ed.recommended_material_id) {
          requireRef(
            'materialIds',
            ed.recommended_material_id,
            doc.file,
            q.question_id,
            'error_diagnosis.recommended_material_id',
          );
        }
      }
      validateQuestionAnswer(q, doc.file, errors, warnings);
    }
  }

  // 4. Dungeons
  for (const doc of bundle.dungeons || []) {
    for (const dg of doc.data?.dungeons || []) {
      if (dg.unit_id) requireRef('unitIds', dg.unit_id, doc.file, dg.dungeon_id, 'unit_id');
      for (const k of dg.kp_ids || []) requireRef('kpIds', k, doc.file, dg.dungeon_id, 'kp_ids');
      for (const reqD of dg.unlock_rule?.required_dungeon_ids || []) {
        requireRef('dungeonIds', reqD, doc.file, dg.dungeon_id, 'unlock_rule.required_dungeon_ids');
      }
      for (const mid of dg.preview_material_ids || []) {
        requireRef('materialIds', mid, doc.file, dg.dungeon_id, 'preview_material_ids');
      }
      for (const vid of dg.video_ids || []) {
        requireRef('videoIds', vid, doc.file, dg.dungeon_id, 'video_ids');
      }
      if (dg.dungeon_type === 'boss_challenge' && dg.game_mode && dg.game_mode.kind !== 'boss_beam_battle') {
        errors.push(
          makeDiagnostic(
            'BOSS_GAME_MODE_REQUIRED',
            `Boss dungeon "${dg.dungeon_id}" must use game_mode.kind="boss_beam_battle" when game_mode is specified (got "${dg.game_mode.kind}")`,
            {
              file: doc.file,
              entityId: dg.dungeon_id,
              gameMode: dg.game_mode.kind,
            },
          ),
        );
      }
      for (const qid of dg.challenge_source?.question_ids || []) {
        requireRef('questionIds', qid, doc.file, dg.dungeon_id, 'challenge_source.question_ids');
        if (dg.game_mode?.kind) {
          const gt = getQuestionGameplayType(qid);
          if (gt && !isGameplayCompatibleWithMode(dg.game_mode.kind, gt)) {
            errors.push(
              makeDiagnostic(
                'GAME_MODE_INCOMPATIBLE_QUESTION',
                `Dungeon "${dg.dungeon_id}" game_mode "${dg.game_mode.kind}" is incompatible with question "${qid}" gameplay_type "${gt}"`,
                {
                  file: doc.file,
                  entityId: dg.dungeon_id,
                  gameMode: dg.game_mode.kind,
                  questionId: qid,
                  gameplayType: gt,
                },
              ),
            );
          }
        }
      }
      if (dg.map_node?.island_id) {
        requireRef('islandIds', dg.map_node.island_id, doc.file, dg.dungeon_id, 'map_node.island_id');
      }
      for (const cid of dg.map_node?.connected_dungeon_ids || []) {
        requireRef('dungeonIds', cid, doc.file, dg.dungeon_id, 'map_node.connected_dungeon_ids');
      }
      if (dg.story_triggers?.before_story_id) {
        requireRef(
          'storyIds',
          dg.story_triggers.before_story_id,
          doc.file,
          dg.dungeon_id,
          'story_triggers.before_story_id',
        );
      }
      if (dg.story_triggers?.victory_story_id) {
        requireRef(
          'storyIds',
          dg.story_triggers.victory_story_id,
          doc.file,
          dg.dungeon_id,
          'story_triggers.victory_story_id',
        );
      }
      for (const rid of dg.rewards?.guaranteed_drops || []) {
        requireRef('rewardIds', rid, doc.file, dg.dungeon_id, 'rewards.guaranteed_drops');
      }
      for (const rid of dg.rewards?.three_star_bonus_drops || []) {
        requireRef('rewardIds', rid, doc.file, dg.dungeon_id, 'rewards.three_star_bonus_drops');
      }
      for (const drop of dg.rewards?.material_drops || []) {
        requireRef('rewardIds', drop.reward_id, doc.file, dg.dungeon_id, 'rewards.material_drops');
        const detail = getRewardDetail(drop.reward_id);
        if (detail && detail.category !== 'craft_material') {
          errors.push(
            makeDiagnostic(
              'INVALID_MATERIAL_DROP',
              `Dungeon "${dg.dungeon_id}" material_drops item "${drop.reward_id}" has category "${detail.category}", expected "craft_material"`,
              {
                file: doc.file,
                entityId: dg.dungeon_id,
                field: 'rewards.material_drops',
                targetId: drop.reward_id,
              },
            ),
          );
        }
        if (typeof drop.min_qty === 'number' && typeof drop.max_qty === 'number' && drop.min_qty > drop.max_qty) {
          errors.push(
            makeDiagnostic(
              'INVALID_QUANTITY_RANGE',
              `Dungeon "${dg.dungeon_id}" material_drops "${drop.reward_id}" has min_qty (${drop.min_qty}) > max_qty (${drop.max_qty})`,
              {
                file: doc.file,
                entityId: dg.dungeon_id,
                field: 'rewards.material_drops',
                targetId: drop.reward_id,
              },
            ),
          );
        }
      }
    }
  }

  // 5. Videos
  for (const doc of bundle.videos || []) {
    for (const v of doc.data?.videos || []) {
      for (const k of v.kp_ids || []) requireRef('kpIds', k, doc.file, v.video_id, 'kp_ids');
      if (v.style_guide?.host_companion_id) {
        requireRef('companionIds', v.style_guide.host_companion_id, doc.file, v.video_id, 'style_guide.host_companion_id');
      }
      for (const sc of v.scenes || []) {
        if (sc.pause_question_id) {
          requireRef('questionIds', sc.pause_question_id, doc.file, v.video_id, `scenes[${sc.scene_id}].pause_question_id`);
        }
      }
    }
  }

  // 6. Gamification catalog internal refs
  for (const doc of bundle.gamification || []) {
    for (const c of doc.data?.companions || []) {
      for (const snack of c.favorite_snacks || []) {
        requireRef('rewardIds', snack, doc.file, c.companion_id, 'favorite_snacks');
      }
    }
    for (const qt of doc.data?.quest_templates || []) {
      if (qt.bonus_reward_id) {
        requireRef('rewardIds', qt.bonus_reward_id, doc.file, qt.template_id, 'bonus_reward_id');
      }
    }
  }

  // 7. Stories cross-file references
  for (const doc of bundle.stories || []) {
    for (const st of doc.data?.stories || []) {
      requireRef('islandIds', st.island_id, doc.file, st.story_id, 'island_id');
      if (st.trigger_target_id) {
        const tt = st.trigger_type;
        if (tt === 'unit_intro') {
          requireRef('unitIds', st.trigger_target_id, doc.file, st.story_id, 'trigger_target_id');
        } else if (
          tt === 'onboarding_intro' ||
          tt === 'dungeon_pre' ||
          tt === 'dungeon_victory' ||
          tt === 'boss_victory'
        ) {
          requireRef('dungeonIds', st.trigger_target_id, doc.file, st.story_id, 'trigger_target_id');
        } else if (tt === 'companion_bond') {
          requireRef('companionIds', st.trigger_target_id, doc.file, st.story_id, 'trigger_target_id');
        } else if (tt === 'mistake_cleared') {
          if (st.trigger_target_id.startsWith('dng.')) {
            requireRef('dungeonIds', st.trigger_target_id, doc.file, st.story_id, 'trigger_target_id');
          } else if (st.trigger_target_id.startsWith('sh54.')) {
            requireRef('unitIds', st.trigger_target_id, doc.file, st.story_id, 'trigger_target_id');
          } else if (!hasId('dungeonIds', st.trigger_target_id) && !hasId('unitIds', st.trigger_target_id)) {
            errors.push(
              makeDiagnostic(
                'DANGLING_REFERENCE',
                `Dangling reference "${st.trigger_target_id}" in ${st.story_id} (trigger_target_id)`,
                { file: doc.file, entityId: st.story_id, field: 'trigger_target_id', targetId: st.trigger_target_id },
              ),
            );
          }
        }
      }
      for (const node of st.nodes || []) {
        if (node.speaker_type === 'companion' && node.speaker_id) {
          requireRef('companionIds', node.speaker_id, doc.file, st.story_id, `nodes[${node.node_id}].speaker_id`);
        }
        for (const rid of node.reward_ids || []) {
          requireRef('rewardIds', rid, doc.file, st.story_id, `nodes[${node.node_id}].reward_ids`);
        }
      }
    }
  }

  // 8. Shop & Forge cross-file references + upgrade target checks
  for (const doc of bundle.shopForge || []) {
    for (const rec of doc.data?.forge?.recipes || []) {
      for (const ing of rec.ingredients || []) {
        requireRef('rewardIds', ing.reward_id, doc.file, rec.recipe_id, 'ingredients.reward_id');
      }
      if (rec.output?.reward_id) {
        requireRef('rewardIds', rec.output.reward_id, doc.file, rec.recipe_id, 'output.reward_id');
      }
      if (rec.recipe_type === 'upgrade') {
        const targetId = rec.output?.reward_id;
        const detail = targetId ? getRewardDetail(targetId) : null;
        if (detail && detail.category !== 'equipment') {
          errors.push(
            makeDiagnostic(
              'INVALID_UPGRADE_TARGET',
              `Upgrade recipe "${rec.recipe_id}" targets "${targetId}" (category="${detail.category}"), expected category="equipment"`,
              {
                file: doc.file,
                entityId: rec.recipe_id,
                targetId,
                actualCategory: detail.category,
              },
            ),
          );
        }
        const targetLevel = rec.output?.target_level;
        if (typeof targetLevel !== 'number' || !Number.isInteger(targetLevel) || targetLevel < 2) {
          errors.push(
            makeDiagnostic(
              'INVALID_UPGRADE_LEVEL',
              `Upgrade recipe "${rec.recipe_id}" requires integer output.target_level >= 2`,
              { file: doc.file, entityId: rec.recipe_id, targetId },
            ),
          );
        } else if (
          detail?.equipment_config?.max_upgrade_level != null &&
          targetLevel > detail.equipment_config.max_upgrade_level
        ) {
          errors.push(
            makeDiagnostic(
              'UPGRADE_LEVEL_EXCEEDS_MAX',
              `Upgrade recipe "${rec.recipe_id}" target_level=${targetLevel} exceeds "${targetId}" max_upgrade_level=${detail.equipment_config.max_upgrade_level}`,
              {
                file: doc.file,
                entityId: rec.recipe_id,
                targetId,
                targetLevel,
                maxUpgradeLevel: detail.equipment_config.max_upgrade_level,
              },
            ),
          );
        }
      }
    }

    const localShopItemIds = new Set();
    for (const item of doc.data?.shop?.items || []) {
      if (item.shop_item_id) localShopItemIds.add(item.shop_item_id);
      requireRef('rewardIds', item.reward_id, doc.file, item.shop_item_id, 'reward_id');
    }
    for (const rot of doc.data?.shop?.daily_rotation_pool || []) {
      if (rot?.shop_item_id && !localShopItemIds.has(rot.shop_item_id)) {
        errors.push(
          makeDiagnostic(
            'DANGLING_REFERENCE',
            `Dangling reference "${rot.shop_item_id}" in shop.daily_rotation_pool (not defined in shop.items)`,
            {
              file: doc.file,
              entityId: 'shop.daily_rotation_pool',
              field: 'shop.daily_rotation_pool.shop_item_id',
              targetId: rot.shop_item_id,
            },
          ),
        );
      }
    }
  }

  const stats = Object.freeze({
    units: index.unitIds.size,
    kps: index.kpIds.size,
    materials: index.materialIds.size,
    questions: index.questionIds.size,
    dungeons: index.dungeonIds.size,
    videos: index.videoIds.size,
    islands: index.islandIds.size,
    stories: index.storyIds.size,
    forgeRecipes: index.recipeIds.size,
    shopItems: index.shopItemIds.size,
    rewards: index.rewardIds.size,
    companions: index.companionIds.size,
    questTemplates: index.questTemplateIds.size,
  });

  return Object.freeze({ stats, errors, warnings });
}
