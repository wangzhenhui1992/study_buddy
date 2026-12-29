import fs from 'node:fs';
import { makeDiagnostic, normalizeSafeRelativePath, resolveInsideRoot } from './utils.mjs';

const EXTERNAL_URL_RE = /https?:\/\/|www\./i;
const COMMERCIAL_RE = /(?:立即充值|扫码付款|点击下载|付费解锁|VIP会员付费|购买金币)/i;
const ASSET_PATH_KEYS = new Set([
  'path',
  'audio_path',
  'video_path',
  'poster_path',
  'subtitle_vtt_path',
]);

const HIGH_CONFIDENCE_SPOILER_PATTERNS = [
  /(?:正确)?答案(?:就是|是|为)\s*[A-Za-z0-9一二三四五六七八九十]/i,
  /(?:直接|应该)?选(?:择)?\s*[A-F](?:选项|项)?(?:\b|[^\p{L}])/iu,
  /(?:正确选项|选出)(?:就是|是)\s*[A-F](?:\b|[^\p{L}])/iu,
];

function walkStrings(node, pointer, visitor) {
  if (typeof node === 'string') {
    visitor(node, pointer, null);
    return;
  }
  if (Array.isArray(node)) {
    for (let i = 0; i < node.length; i += 1) {
      walkStrings(node[i], `${pointer}/${i}`, visitor);
    }
    return;
  }
  if (node && typeof node === 'object') {
    for (const [key, value] of Object.entries(node)) {
      const nextPointer = `${pointer}/${key}`;
      if (typeof value === 'string') {
        visitor(value, nextPointer, key);
      } else {
        walkStrings(value, nextPointer, visitor);
      }
    }
  }
}

function countHanChars(text) {
  return (String(text || '').match(/[\u4e00-\u9fff]/g) || []).length;
}

function checkReadyAssets(node, file, packDir, pointer, errors) {
  if (!packDir || !node || typeof node !== 'object') return;
  if (Array.isArray(node)) {
    for (let i = 0; i < node.length; i += 1) {
      checkReadyAssets(node[i], file, packDir, `${pointer}/${i}`, errors);
    }
    return;
  }
  // MediaRef with status: "ready"
  if (node.status === 'ready' && typeof node.path === 'string') {
    const resolved = resolveInsideRoot(packDir, node.path);
    if (!resolved.ok || !fs.existsSync(resolved.absPath)) {
      errors.push(
        makeDiagnostic(
          'MISSING_READY_ASSET',
          `Asset marked status="ready" does not exist on disk: ${node.path}`,
          { file, jsonPointer: `${pointer}/path`, assetPath: node.path },
        ),
      );
    }
  }
  // VoiceScript with audio_status: "ready"
  if (node.audio_status === 'ready' && typeof node.audio_path === 'string') {
    const resolved = resolveInsideRoot(packDir, node.audio_path);
    if (!resolved.ok || !fs.existsSync(resolved.absPath)) {
      errors.push(
        makeDiagnostic(
          'MISSING_READY_ASSET',
          `Audio asset marked audio_status="ready" does not exist on disk: ${node.audio_path}`,
          { file, jsonPointer: `${pointer}/audio_path`, assetPath: node.audio_path },
        ),
      );
    }
  }
  for (const [k, v] of Object.entries(node)) {
    if (v && typeof v === 'object') {
      checkReadyAssets(v, file, packDir, `${pointer}/${k}`, errors);
    }
  }
}

/**
 * Run child-safety, path traversal, pedagogy non-spoiler hint ladder,
 * low-grade readability, and video storyboard timeline checks.
 */
export function checkSafetyAndPedagogy(bundle, packDir = null) {
  const errors = [];
  const warnings = [];

  const allDocs = [
    bundle.manifest,
    bundle.curriculum,
    ...(bundle.materials || []),
    ...(bundle.questions || []),
    ...(bundle.dungeons || []),
    ...(bundle.videos || []),
    ...(bundle.gamification || []),
    ...(bundle.stories || []),
    ...(bundle.shopForge || []),
  ].filter(Boolean);

  // 1. Universal child-safety URL, commercial, path-traversal, and ready-asset checks
  for (const doc of allDocs) {
    walkStrings(doc.data, '', (str, pointer, key) => {
      if (EXTERNAL_URL_RE.test(str)) {
        errors.push(
          makeDiagnostic(
            'CHILD_SAFETY_URL',
            `External URL forbidden in runtime content pack at ${pointer || '/'}: "${str.slice(0, 80)}"`,
            { file: doc.file, jsonPointer: pointer || '/' },
          ),
        );
      }
      if (COMMERCIAL_RE.test(str)) {
        errors.push(
          makeDiagnostic(
            'CHILD_SAFETY_COMMERCIAL',
            `Commercial/ad/payment wording forbidden in child content at ${pointer || '/'}`,
            { file: doc.file, jsonPointer: pointer || '/' },
          ),
        );
      }
      if (key && ASSET_PATH_KEYS.has(key)) {
        const safe = normalizeSafeRelativePath(str);
        if (!safe.ok || !safe.normalized.startsWith('assets/')) {
          errors.push(
            makeDiagnostic(
              'PATH_TRAVERSAL',
              `Unsafe or non-local asset path at ${pointer}: "${str}"`,
              { file: doc.file, jsonPointer: pointer },
            ),
          );
        }
      }
    });

    if (packDir) {
      checkReadyAssets(doc.data, doc.file, packDir, '', errors);
    }
  }

  // 2. Question hint-ladder non-spoiler & G1-G2 readability checks
  for (const doc of bundle.questions || []) {
    for (const q of doc.data?.questions || []) {
      const qid = q.question_id;
      const hints = Array.isArray(q.hint_ladder) ? q.hint_ladder : [];

      const levels = hints.map((h) => h.level);
      const sortedUnique = [...new Set(levels)].sort((a, b) => a - b);
      if (
        levels.length !== sortedUnique.length ||
        levels.some((lv, idx) => lv !== sortedUnique[idx])
      ) {
        errors.push(
          makeDiagnostic(
            'HINT_LADDER_ORDER',
            `Question "${qid}": hint_ladder levels must be unique and strictly ascending (got ${JSON.stringify(levels)})`,
            { file: doc.file, entityId: qid },
          ),
        );
      }

      for (const h of hints) {
        if (h.level === 1 || h.level === 2) {
          if (h.reveals_final_answer === true) {
            errors.push(
              makeDiagnostic(
                'HINT_SPOILER_FLAG',
                `Question "${qid}" Level ${h.level} hint must set reveals_final_answer=false`,
                { file: doc.file, entityId: qid, hintLevel: h.level },
              ),
            );
          }
          const combinedText = `${h.text || ''}\n${h.voice_script?.text || ''}`;
          for (const pattern of HIGH_CONFIDENCE_SPOILER_PATTERNS) {
            if (pattern.test(combinedText)) {
              errors.push(
                makeDiagnostic(
                  'HINT_SPOILER_TEXT',
                  `Question "${qid}" Level ${h.level} hint appears to reveal the final answer directly`,
                  { file: doc.file, entityId: qid, hintLevel: h.level },
                ),
              );
              break;
            }
          }
        }
      }

      if (!q.prompt?.voice_script?.text) {
        errors.push(
          makeDiagnostic(
            'MISSING_VOICE_SCRIPT',
            `Question "${qid}" is missing prompt.voice_script.text`,
            { file: doc.file, entityId: qid },
          ),
        );
      }

      if (typeof q.grade === 'number' && q.grade <= 2) {
        const hanCount = countHanChars(q.prompt?.text);
        if (hanCount > 40 && !q.prompt?.pinyin_text) {
          warnings.push(
            makeDiagnostic(
              'LOW_GRADE_READABILITY',
              `Question "${qid}" (grade ${q.grade}) prompt has ${hanCount} Chinese characters without pinyin_text`,
              { file: doc.file, entityId: qid },
            ),
          );
        }
      }
    }
  }

  // 3. Video micro-lesson timeline continuity & screen text budget checks
  for (const doc of bundle.videos || []) {
    for (const v of doc.data?.videos || []) {
      const vid = v.video_id;
      const scenes = Array.isArray(v.scenes) ? v.scenes : [];
      const maxChars = v.style_guide?.max_on_screen_chars_per_scene ?? 24;
      let cursor = 0;

      for (const sc of scenes) {
        if (sc.start_sec !== cursor) {
          errors.push(
            makeDiagnostic(
              'VIDEO_TIMELINE_MISMATCH',
              `Video "${vid}" scene "${sc.scene_id}": expected start_sec=${cursor}, got ${sc.start_sec}`,
              { file: doc.file, entityId: vid, sceneId: sc.scene_id },
            ),
          );
        }
        cursor = sc.start_sec + sc.duration_sec;

        const screenLen = String(sc.on_screen_text || '').length;
        if (screenLen > maxChars) {
          errors.push(
            makeDiagnostic(
              'VIDEO_SCREEN_TEXT_OVERFLOW',
              `Video "${vid}" scene "${sc.scene_id}": on_screen_text length ${screenLen} exceeds style_guide limit ${maxChars}`,
              { file: doc.file, entityId: vid, sceneId: sc.scene_id },
            ),
          );
        }
      }

      if (cursor !== v.target_duration_sec) {
        errors.push(
          makeDiagnostic(
            'VIDEO_TIMELINE_MISMATCH',
            `Video "${vid}": scene timeline ends at ${cursor}s, expected target_duration_sec=${v.target_duration_sec}s`,
            { file: doc.file, entityId: vid },
          ),
        );
      }
    }
  }

  // 4. Companion evolution_stages strictly ascending stage & min_bond_points + equipment stat bonus caps
  const STAT_BONUS_MAX = Object.freeze({
    free_l1_hint: 1,
    boss_shield_plus_one: 1,
    mistake_xp_boost: 0.25,
    stardust_bonus: 0.25,
    companion_bond_boost: 0.25,
    combo_sparkle_visual: 3,
  });

  for (const doc of bundle.gamification || []) {
    for (const c of doc.data?.companions || []) {
      const stages = c.evolution_stages;
      if (!Array.isArray(stages) || stages.length === 0) continue;
      for (let i = 1; i < stages.length; i += 1) {
        const prev = stages[i - 1];
        const curr = stages[i];
        if (
          typeof prev?.stage !== 'number' ||
          typeof curr?.stage !== 'number' ||
          curr.stage <= prev.stage ||
          typeof prev?.min_bond_points !== 'number' ||
          typeof curr?.min_bond_points !== 'number' ||
          curr.min_bond_points <= prev.min_bond_points
        ) {
          errors.push(
            makeDiagnostic(
              'COMPANION_EVOLUTION_ORDER',
              `Companion "${c.companion_id}" evolution_stages must have strictly ascending stage and min_bond_points`,
              { file: doc.file, entityId: c.companion_id },
            ),
          );
          break;
        }
      }
    }

    for (const r of doc.data?.rewards || []) {
      const bonuses = r?.equipment_config?.stat_bonuses;
      if (!Array.isArray(bonuses)) continue;
      for (const bonus of bonuses) {
        if (!bonus || !(bonus.code in STAT_BONUS_MAX)) continue;
        const cap = STAT_BONUS_MAX[bonus.code];
        if (typeof bonus.value !== 'number' || bonus.value < 0 || bonus.value > cap) {
          errors.push(
            makeDiagnostic(
              'EQUIPMENT_STAT_CAP_EXCEEDED',
              `Equipment "${r.reward_id}" stat bonus "${bonus.code}" value ${String(bonus.value)} exceeds allowed range [0, ${cap}]`,
              {
                file: doc.file,
                entityId: r.reward_id,
                statCode: bonus.code,
                value: bonus.value,
                maxAllowed: cap,
              },
            ),
          );
        }
      }
    }
  }

  // 5. Story node voice_script completeness
  for (const doc of bundle.stories || []) {
    for (const st of doc.data?.stories || []) {
      for (const node of st.nodes || []) {
        if (!node?.voice_script?.text) {
          errors.push(
            makeDiagnostic(
              'MISSING_VOICE_SCRIPT',
              `Story "${st.story_id}" node "${node?.node_id}" is missing voice_script.text`,
              { file: doc.file, entityId: st.story_id, nodeId: node?.node_id },
            ),
          );
        }
      }
    }
  }

  // 6. Starlight Forge anti-anxiety & Starlight Shop anti-monetization checks
  const FORBIDDEN_FORGE_FAIL_KEYS = ['fail_rate', 'failure_rate', 'break_chance', 'destroy_on_fail'];
  for (const doc of bundle.shopForge || []) {
    const recipes = doc.data?.forge?.recipes || [];
    for (const rec of recipes) {
      if (rec?.guaranteed_success !== true) {
        errors.push(
          makeDiagnostic(
            'FORGE_UNSAFE_GUARANTEE',
            `Forge recipe "${rec?.recipe_id}" must enforce guaranteed_success=true (zero breaking/failure anxiety)`,
            { file: doc.file, entityId: rec?.recipe_id },
          ),
        );
      }
      for (const badKey of FORBIDDEN_FORGE_FAIL_KEYS) {
        if (rec && Object.prototype.hasOwnProperty.call(rec, badKey)) {
          errors.push(
            makeDiagnostic(
              'FORGE_UNSAFE_GUARANTEE',
              `Forge recipe "${rec?.recipe_id}" contains forbidden failure/breaking field "${badKey}"`,
              { file: doc.file, entityId: rec?.recipe_id, field: badKey },
            ),
          );
        }
      }
    }

    const shop = doc.data?.shop;
    if (shop) {
      const decl = shop.anti_monetization_declaration;
      if (
        !decl ||
        decl.no_real_money !== true ||
        decl.no_gacha_or_lootbox !== true ||
        decl.no_ads_unlock !== true
      ) {
        errors.push(
          makeDiagnostic(
            'SHOP_ANTI_MONETIZATION_VIOLATION',
            'Shop anti_monetization_declaration must set no_real_money, no_gacha_or_lootbox, and no_ads_unlock all to true',
            { file: doc.file, jsonPointer: '/shop/anti_monetization_declaration' },
          ),
        );
      }

      for (const item of shop.items || []) {
        if (item?.currency !== 'stardust') {
          errors.push(
            makeDiagnostic(
              'SHOP_INVALID_CURRENCY',
              `Shop item "${item?.shop_item_id}" uses forbidden currency "${String(item?.currency)}", only "stardust" is allowed`,
              { file: doc.file, entityId: item?.shop_item_id },
            ),
          );
        }
        if (typeof item?.price !== 'number' || !Number.isInteger(item.price) || item.price < 0) {
          errors.push(
            makeDiagnostic(
              'SHOP_INVALID_PRICE',
              `Shop item "${item?.shop_item_id}" price must be a non-negative integer`,
              { file: doc.file, entityId: item?.shop_item_id },
            ),
          );
        }
      }

      for (const rot of shop.daily_rotation_pool || []) {
        if (typeof rot?.discount_pct !== 'number' || rot.discount_pct < 0 || rot.discount_pct > 50) {
          errors.push(
            makeDiagnostic(
              'SHOP_INVALID_DISCOUNT',
              `Shop daily_rotation_pool item "${rot?.shop_item_id}" discount_pct must be between 0 and 50`,
              { file: doc.file, entityId: rot?.shop_item_id },
            ),
          );
        }
      }
    }
  }

  return Object.freeze({ errors, warnings });
}
