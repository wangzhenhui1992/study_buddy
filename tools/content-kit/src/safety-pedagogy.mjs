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

  return Object.freeze({ errors, warnings });
}
