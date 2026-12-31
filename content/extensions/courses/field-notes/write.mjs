// 一次观察从不同学科进入。每个题干必须自足，单独出现在复习关也能学。
export { ask as q } from '../write.mjs';

export function visit(grade, term, collection) {
  return (subject, title, topic, mode, pages, questions, domain, number = 70) => ({
    grade, term, collection, subject, title, topic, number, mode, domain,
    cards: pages.map(page => page.split('|')), questions,
  });
}
