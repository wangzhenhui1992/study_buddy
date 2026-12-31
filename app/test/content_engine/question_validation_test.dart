import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

typedef _Json = Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, String> files;
  late String questionFile;
  late String videoFile;

  setUpAll(() async {
    final source = FlutterPackAssetSource();
    final manifestText = await source.readString('pack.manifest.json');
    final manifest = PackManifest.fromJson(jsonDecode(manifestText));
    files = {
      'pack.manifest.json': manifestText,
      for (final path in manifest.files.allDeclaredPaths)
        path: await source.readString(path),
    };
    questionFile = manifest.files.questions.single;
    videoFile = manifest.files.videos.single;

    // Exercise the complete parser with the actual starter pack. Supply its
    // three absent gameplay types in memory without touching bundled files.
    final bank = jsonDecode(files[questionFile]!) as _Json;
    final questions = (bank['questions'] as List).cast<_Json>();
    final seed = questions.singleWhere(
      (q) => q['gameplay_type'] == 'single_choice_visual',
    );
    void add(String type, _Json input, Object answer) {
      questions.add({
        ...seed,
        'question_id': 'q.g1s1.math.qa_$type',
        'gameplay_type': type,
        'interaction': input,
        'answer': {...seed['answer'] as _Json, 'value': answer},
      });
    }

    add('multi_choice_visual', seed['interaction'], ['A', 'C']);
    add(
      'ordering_sequence',
      {
        'sequence_items': [
          {'item_id': 'large', 'label': '三'},
          {'item_id': 'small', 'label': '一'},
        ],
      },
      ['small', 'large'],
    );
    add(
      'spot_and_tap',
      {
        'hotspots': [
          {
            'hotspot_id': 'leaf',
            'label': '叶',
            'x_pct': 20,
            'y_pct': 40,
            'radius_pct': 10,
          },
          {
            'hotspot_id': 'tree',
            'label': '树',
            'x_pct': 80,
            'y_pct': 40,
            'radius_pct': 10,
          },
        ],
      },
      ['tree'],
    );
    files[questionFile] = jsonEncode(bank);
  });

  Future<ParsedPackBundle> parse({
    String? type,
    void Function(_Json)? edit,
    void Function(_Json)? editPause,
  }) {
    final copy = Map.of(files);
    final lessons = jsonDecode(copy[videoFile]!) as _Json;
    final video = lessons['videos'].first;
    final pause = (video['scenes'] as List).cast<_Json>().singleWhere(
      (scene) => scene['beat_type'] == 'pause_check',
    );
    if (type != null) {
      final bank = jsonDecode(copy[questionFile]!) as _Json;
      final question = (bank['questions'] as List).cast<_Json>().singleWhere(
        (q) => q['gameplay_type'] == type,
      );
      edit?.call(question);
      copy[questionFile] = jsonEncode(bank);
      pause['pause_question_id'] = question['question_id'];
    }
    editPause?.call(pause);
    copy[videoFile] = jsonEncode(lessons);
    return const PackParser().parseFromSource(MemoryPackAssetSource(copy));
  }

  test('Every supported interaction works as a pause question', () async {
    for (final type in kSupportedGameplayTypes) {
      final bundle = await parse(type: type);
      final pause = bundle.videos.first.scenes.singleWhere(
        (scene) => scene.beatType == 'pause_check',
      );
      final question = bundle.questions.singleWhere(
        (q) => q.questionId == pause.pauseQuestionId,
      );
      expect(question.gameplayType, type);
      final submission = type == 'speak_repeat' ? true : question.answer.value;
      expect(
        const QuestionEvaluator().evaluate(question, submission).isCorrect,
        isTrue,
        reason: type,
      );
    }
  });

  test(
    'Repeated tile choices match the exact number of rendered slots',
    () async {
      await parse(
        type: 'fill_blank_tiles',
        edit: (q) {
          q['interaction']['template_text'] = '__ + __';
          q['answer']['value'] = ['T4', 'T4'];
        },
      );
    },
  );

  for (final id in [null, '', '   ', 'q.g1s1.math.missing']) {
    test('Rejects a pause_check with missing or unknown id "$id"', () async {
      await expectLater(
        parse(
          editPause: (scene) {
            if (id == null) {
              scene.remove('pause_question_id');
            } else {
              scene['pause_question_id'] = id;
            }
          },
        ),
        throwsA(
          isA<PackFormatException>().having(
            (e) => e.message,
            'reason',
            contains('pause_question_id'),
          ),
        ),
      );
    });
  }

  Matcher invalidQuestion(String reason) => throwsA(
    isA<PackFormatException>()
        .having((e) => e.sourceFile, 'source', questionFile)
        .having((e) => e.message, 'reason', contains(reason)),
  );

  for (final entry in <String, Object>{
    'single_choice_visual': 'MISSING',
    'true_false_visual': false,
    'audio_listen_pick': 'MISSING',
    'multi_choice_visual': ['A', 'A'],
    'matching_pairs': {'L1': 'R2', 'L2': 'R1', 'L3': 'R3', 'L4': 'R4'},
    'sorting_buckets': {'it_box': 'recyclable'},
    'ordering_sequence': ['small', 'small'],
    'fill_blank_tiles': ['T4', 'T3'],
    'speak_repeat': 'Incorrect utterance',
    'step_by_step_guided': ['N8', 'PLUS'],
    'spot_and_tap': ['unknown'],
  }.entries) {
    test('Rejects an unreachable answer for ${entry.key}', () async {
      await expectLater(
        parse(type: entry.key, edit: (q) => q['answer']['value'] = entry.value),
        invalidQuestion('answer.value'),
      );
    });
  }

  void reject(String type, String reason, void Function(_Json) edit) {
    test('Rejects $type with invalid $reason', () async {
      await expectLater(parse(type: type, edit: edit), invalidQuestion(reason));
    });
  }

  reject(
    'single_choice_visual',
    'gameplay_type',
    (q) => q['gameplay_type'] = 'unknown',
  );
  reject(
    'single_choice_visual',
    'unique',
    (q) => q['interaction']['options'][0]['id'] = 'B',
  );
  reject(
    'single_choice_visual',
    'option id',
    (q) => q['interaction']['options'][0]['id'] = 'a b',
  );
  reject(
    'true_false_visual',
    '2 to 6',
    (q) => q['interaction']['options'].removeAt(0),
  );
  reject(
    'multi_choice_visual',
    'answer.value',
    (q) => q['answer']['value'] = [],
  );
  reject(
    'audio_listen_pick',
    'listen_audio',
    (q) => q['prompt'].remove('listen_audio'),
  );
  reject(
    'speak_repeat',
    'target_utterance',
    (q) => q['interaction'].remove('target_utterance'),
  );
  reject(
    'matching_pairs',
    'right_id',
    (q) => q['interaction']['pairs'][1]['right_id'] = 'R1',
  );
  reject('sorting_buckets', 'target_bucket_id', (q) {
    final item = q['interaction']['bucket_items'][0];
    item['target_bucket_id'] = 'absent';
    q['answer']['value'][item['item_id']] = 'absent';
  });
  reject(
    'ordering_sequence',
    'sequence_items',
    (q) => q['interaction']['sequence_items'][1]['item_id'] = 'large',
  );
  reject('step_by_step_guided', 'correct_option_id', (q) {
    q['interaction']['steps'][0]['correct_option_id'] = 'ABSENT';
    q['answer']['value'][0] = 'ABSENT';
  });
  reject(
    'fill_blank_tiles',
    'template_text',
    (q) => q['interaction'].remove('template_text'),
  );
  reject(
    'fill_blank_tiles',
    'answer.value',
    (q) => q['interaction']['template_text'] = '__ + __',
  );
  reject(
    'spot_and_tap',
    'positions',
    (q) => q['interaction']['hotspots'][1]['x_pct'] = 20,
  );
  reject(
    'spot_and_tap',
    'radius',
    (q) => q['interaction']['hotspots'][0]['radius_pct'] = 31,
  );
}
