// 只压缩录入格式。例子、正确项、易错项和提示逐题编写，应用内不生成题目。
const modes = {
  bridge: 'bridge_builder', kitchen: 'magic_kitchen', bubble: 'bubble_sorting',
  treasure: 'treasure_hunt', boss: 'boss_beam_battle',
};

export function forGrade(grade) {
  return function unit(term, number, topicNumber, title, topic, stage, cards, questions) {
    return {
      grade, term, number, title, topic, mode: modes[stage],
      ref: 'cnm_p' + String(topicNumber).padStart(3, '0'),
      cards: cards.map(line => line.split('|')), questions,
    };
  };
}

export { ask } from '../write.mjs';
