// 先读故事再找证据。题干保留作答所需的文字，无声和单题复习也能完成。
export { ask as q } from '../../write.mjs';

export function reader(grade, term, number, title, topic, mode, cards, questions, source) {
  return {
    grade, term, number, title, topic, mode, questions,
    cards: cards.map(card => card.split('|')),
    ...(source ? { ref: 'cne_p' + source } : {}),
  };
}
