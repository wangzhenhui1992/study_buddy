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

// 对于单选与填空，教案正确项在前，打包时按题号洗牌。判断题用布尔值。
// 配对、分组、排序、分步各自保持 README 规定的结构。
export function ask(kind, text, data, hints, explanation, misconception) {
  const choices = typeof data === 'string' ? data.split('|') : data;
  const steps = hints.split('|');
  if (steps.length !== 3) throw new Error('提示级数不对 ' + text);
  return [kind, text, choices, ...steps, explanation, misconception];
}
