import assert from 'node:assert/strict';
import { subjects } from '../../content/extensions/world.mjs';
import fieldNotes from '../../content/extensions/courses/field-notes.mjs';

// Keep the set audited against the teaching index identical to the set shipped.
export async function loadCourses() {
  const rows = [];
  for (const subject of Object.keys(subjects)) {
    const { default: courses } = await import('../../content/extensions/courses/' + subject + '.mjs');
    rows.push(...courses.map(course => ({ ...course, subject })));
  }
  for (const course of fieldNotes) {
    assert.ok(Object.hasOwn(subjects, course.subject) && course.number >= 70 && course.number < 80 &&
      course.ref == null, '课外探索的科目、课号或来源不符 ' + course.title);
    rows.push(course);
  }
  for (const row of rows) {
    assert.ok([1, 2, 3, 4, 5].includes(row.grade) && [1, 2].includes(row.term),
      '教案年级或学期无效 ' + row.title);
  }
  return rows;
}
