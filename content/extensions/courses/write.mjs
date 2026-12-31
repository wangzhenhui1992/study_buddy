// 还原 README 的八元组。单选等题的选项和三级提示可用竖线分隔；
// 判断题、配对、分组、排序、分步和跟读保持原数据结构。
export function ask(kind, text, data, hints, explanation, misconception) {
  const choices = typeof data === 'string' && kind !== 'repeat' ? data.split('|') : data;
  const steps = hints.split('|');
  if (steps.length !== 3) throw new Error('提示级数不对 ' + text);
  return [kind, text, choices, ...steps, explanation, misconception];
}
