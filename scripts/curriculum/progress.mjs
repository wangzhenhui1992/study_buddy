import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

// A digest per published lesson keeps existing SRS, mastery, story, video,
// preview and stage IDs tied to their original meaning. New questions may
// be appended. Correcting pronunciation or teaching notes is safe.
export function lessonIdentities(documents, previous, includeSources = false) {
  const records = {};
  const index = (file, key) => new Map(
    documents[file + '/voyage.json'][file].map(row => [row[key], row]));
  const questions = index('questions', 'question_id');
  const levels = index('dungeons', 'unit_id');
  const units = new Map(documents['curriculum.json'].units.map(u => [u.unit_id, u]));
  for (const key of previous ? Object.keys(previous) : units.keys()) {
    const unit = units.get(key);
    const d = levels.get(key);
    assert.ok(unit && d, '历史课程丢失 ' + key);
    const ids = d.challenge_source.question_ids;
    const count = previous?.[key][0] ?? ids.length;
    const stable = [
      unit.grade, unit.semester, unit.subject, unit.title, d.title, d.dungeon_id, d.kp_ids,
      d.preview_material_ids, d.video_ids, d.story_triggers?.before_story_id,
      ids.slice(0, count).map(id => {
        const q = questions.get(id);
        assert.ok(q, '历史题号丢失 ' + id);
        return [id, q.kp_ids, q.gameplay_type, q.prompt.text, q.prompt.listen_audio?.text,
          q.interaction, q.answer.value];
      }),
    ];
    // The 1.0.0 snapshot predates the textbook index. From 1.1.0 on,
    // additions must not silently move a lesson or lock it behind a new one.
    if (includeSources) {
      stable.push(unit.knowledge_points.map(point => [
        point.kp_id, point.prerequisites.toSorted(), point.external_refs.map(ref => ref.ref_id),
      ]));
    }
    const plain = JSON.stringify(stable, (k, v) => k === 'pinyin' ? undefined : v);
    const digest = createHash('sha256').update(plain).digest('hex');
    records[key] = [count, digest];
    if (previous) {
      assert.equal(digest, previous[key][1], '稳定编号、原题或答案变化 ' + key);
    }
  }
  return records;
}

export function checkHistory({ manifest, documents }) {
  const check = (name, includeSources) => {
    const snapshots = JSON.parse(readFileSync(
      new URL('../../content/extensions/' + name, import.meta.url)));
    assert.ok(Object.hasOwn(snapshots, manifest.pack_id), '年级包编号已变更');
    return lessonIdentities(documents, snapshots[manifest.pack_id].lessons, includeSources);
  };
  check('progress-v1.json', false);
  return check('progress-v1.1.json', true);
}
