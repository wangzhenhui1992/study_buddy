// 各册的 70 号课从同一地点进入四科，每课也可单独挑战或复习。
import park from './field-notes/park.mjs';
import ferry from './field-notes/ferry.mjs';
import lane from './field-notes/lane.mjs';
import library from './field-notes/library.mjs';
import creek from './field-notes/creek.mjs';
import museum from './field-notes/museum.mjs';
import weather from './field-notes/weather.mjs';
import garden from './field-notes/garden.mjs';
import estuary from './field-notes/estuary.mjs';
import space from './field-notes/space.mjs';
import math1 from './field-notes/fix-g1.mjs';
import math2 from './field-notes/fix-g2.mjs';
import math3 from './field-notes/fix-g3.mjs';
import math4 from './field-notes/fix-g4.mjs';
import math5 from './field-notes/fix-g5.mjs';
import reading1 from './field-notes/read-g1.mjs';
import reading2 from './field-notes/read-g2.mjs';
import reading3 from './field-notes/read-g3.mjs';
import reading4 from './field-notes/read-g4.mjs';
import reading5 from './field-notes/read-g5.mjs';

export default [
  ...park, ...ferry, ...lane, ...library, ...creek,
  ...museum, ...weather, ...garden, ...estuary, ...space,
  ...math1, ...math2, ...math3, ...math4, ...math5,
  ...reading1, ...reading2, ...reading3, ...reading4, ...reading5,
];
