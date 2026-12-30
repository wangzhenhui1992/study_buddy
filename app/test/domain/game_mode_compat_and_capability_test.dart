import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

Dungeon _makeTestDungeon({
  required String dungeonId,
  required ChallengeSource challengeSource,
  GameModeConfig? gameMode,
}) {
  const voice = VoiceScript(
    text: '测试语音',
    locale: 'zh-CN',
    speed: 'slow',
    audioStatus: 'tts_only',
  );
  return Dungeon(
    dungeonId: dungeonId,
    dungeonType: 'subject_stage',
    title: '测试关卡',
    storyTheme: '测试主题',
    grade: 1,
    semester: 's1',
    subject: 'math',
    kpIds: const <String>['sh54.g1.s1.math.u01.kp01'],
    unlockRule: const UnlockRule(mode: 'always_open'),
    recommendedMinutes: 5,
    challengeSource: challengeSource,
    starRules: const StarRules(
      oneStarMinAccuracy: 0.5,
      twoStarMinAccuracy: 0.75,
      threeStarMinAccuracy: 0.9,
      hintL1Penalty: false,
    ),
    rewards: const DungeonRewards(
      firstClearXp: 50,
      repeatClearXp: 20,
      stardust: 15,
      guaranteedDrops: <String>[],
    ),
    gameMode: gameMode,
    companionDialogue: const CompanionDialogue(
      intro: voice,
      midCheer: voice,
      victory: voice,
      gentleRetry: voice,
    ),
  );
}

QuestionItem _makeTestQuestion(String gameplayType) {
  const voice = VoiceScript(
    text: '测试题干',
    locale: 'zh-CN',
    speed: 'slow',
    audioStatus: 'tts_only',
  );
  return QuestionItem(
    questionId: 'q.test.$gameplayType',
    kpIds: const <String>['sh54.g1.s1.math.u01.kp01'],
    grade: 1,
    semester: 's1',
    subject: 'math',
    scenarios: const <String>['consolidation'],
    gameplayType: gameplayType,
    difficulty: 1,
    cognitiveLevel: 'understand',
    estimatedSeconds: 30,
    prompt: const QuestionPrompt(text: '测试题', voiceScript: voice),
    interaction: const QuestionInteraction(),
    answer: const QuestionAnswer(
      value: 'A',
      explanationForKid: '答对啦',
      explanationVoice: voice,
    ),
    hintLadder: const <HintStep>[],
    errorDiagnosis: const <ErrorDiagnosis>[],
    rewards: const QuestionRewards(baseXp: 15, masteryWeight: 1.0),
    tags: const <String>['测试'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const checker = DungeonCapabilityChecker();
  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('GameModeCompat matrix alignment with tools/content-kit/src/game-mode-compat.mjs',
      () {
    test('defines all 11 gameplay types and all 5 supported game modes', () {
      expect(GameModeCompat.allGameplayTypes, hasLength(11));
      expect(GameModeCompat.allGameplayTypesList, hasLength(11));
      expect(
        GameModeCompat.supportedGameModes,
        equals(<String>{
          'bridge_builder',
          'magic_kitchen',
          'bubble_sorting',
          'boss_beam_battle',
          'treasure_hunt',
        }),
      );
    });

    test('matches exact per-mode compatibility matrix sets', () {
      expect(
        GameModeCompat.allowedGameplayTypes('bridge_builder'),
        equals(<String>{
          'single_choice_visual',
          'true_false_visual',
          'fill_blank_tiles',
          'matching_pairs',
          'ordering_sequence',
        }),
      );
      expect(
        GameModeCompat.allowedGameplayTypes('magic_kitchen'),
        equals(<String>{
          'fill_blank_tiles',
          'single_choice_visual',
          'multi_choice_visual',
          'true_false_visual',
          'sorting_buckets',
          'step_by_step_guided',
        }),
      );
      expect(
        GameModeCompat.allowedGameplayTypes('bubble_sorting'),
        equals(<String>{
          'sorting_buckets',
          'matching_pairs',
          'audio_listen_pick',
          'speak_repeat',
          'true_false_visual',
        }),
      );
      expect(
        GameModeCompat.allowedGameplayTypes('boss_beam_battle'),
        equals(GameModeCompat.allGameplayTypes),
      );
      expect(
        GameModeCompat.allowedGameplayTypes('treasure_hunt'),
        equals(<String>{
          'spot_and_tap',
          'single_choice_visual',
          'true_false_visual',
          'matching_pairs',
          'audio_listen_pick',
        }),
      );
    });

    test('handles v1.0 null fallback, incompatible pairs, and unknown modes/types',
        () {
      // Null mode (v1.0 standard fallback) allows all 11 known gameplay types.
      for (final type in GameModeCompat.allGameplayTypes) {
        expect(GameModeCompat.isCompatible(null, type), isTrue);
      }
      expect(GameModeCompat.isCompatible(null, 'unknown_type'), isFalse);

      // Specific compatibility checks.
      expect(
        GameModeCompat.isCompatible('magic_kitchen', 'matching_pairs'),
        isFalse,
      );
      expect(
        GameModeCompat.isCompatible('magic_kitchen', 'fill_blank_tiles'),
        isTrue,
      );
      expect(
        GameModeCompat.isCompatible('bubble_sorting', 'speak_repeat'),
        isTrue,
      );
      expect(
        GameModeCompat.isCompatible('bubble_sorting', 'fill_blank_tiles'),
        isFalse,
      );
      expect(
        GameModeCompat.isCompatible('treasure_hunt', 'spot_and_tap'),
        isTrue,
      );

      // Unknown future mode rejects everything.
      expect(GameModeCompat.isKnownGameMode('future_space_race'), isFalse);
      expect(GameModeCompat.isPlayableOrLegacyMode('future_space_race'), isFalse);
      expect(GameModeCompat.isPlayableOrLegacyMode(null), isTrue);
      expect(
        GameModeCompat.isCompatible('future_space_race', 'single_choice_visual'),
        isFalse,
      );
    });
  });

  group('DungeonCapabilityChecker (M2 full support + gentle future teaser)', () {
    test('marks all 4 starter pack dungeons 100% playable', () {
      for (final dungeon in pack.dungeons) {
        final questions = pack.questionsForDungeon(dungeon.dungeonId);
        final result = checker.checkSupport(dungeon, questions);
        expect(
          result.isPlayable,
          isTrue,
          reason:
              'Starter dungeon ${dungeon.dungeonId} (${dungeon.gameMode?.kind}, ${dungeon.challengeSource.mode}) must be playable in M2',
        );
        expect(result.reason, isNull);
        expect(result.usesStandardFallback, isFalse);
      }
    });

    test('supports treasure_hunt and v1.0 omitted game_mode fallback', () {
      final sampleQuestions = <QuestionItem>[
        for (final type in GameModeCompat.allGameplayTypes)
          _makeTestQuestion(type),
      ];

      final treasureDungeon = _makeTestDungeon(
        dungeonId: 'dng.test.treasure',
        challengeSource: const ChallengeSource(
          mode: 'fixed_questions',
          questionIds: <String>['q.test.spot_and_tap'],
        ),
        gameMode: const GameModeConfig(
          kind: 'treasure_hunt',
          arenaTheme: '星空寻宝海滩',
        ),
      );
      final treasureResult = checker.checkSupport(
        treasureDungeon,
        <QuestionItem>[_makeTestQuestion('spot_and_tap')],
      );
      expect(treasureResult.isPlayable, isTrue);
      expect(treasureResult.gameModeKind, 'treasure_hunt');
      expect(treasureResult.usesStandardFallback, isFalse);

      final legacyV1Dungeon = _makeTestDungeon(
        dungeonId: 'dng.test.legacy_v1',
        challengeSource: const ChallengeSource(
          mode: 'fixed_questions',
          questionIds: <String>['q.test.single_choice_visual'],
        ),
        gameMode: null,
      );
      final legacyResult = checker.checkSupport(legacyV1Dungeon, sampleQuestions);
      expect(legacyResult.isPlayable, isTrue);
      expect(legacyResult.gameModeKind, isNull);
      expect(legacyResult.usesStandardFallback, isTrue);
    });

    test('returns gentle teaser for unknown future game_mode, challenge_source, or gameplay_type',
        () {
      final futureModeDungeon = _makeTestDungeon(
        dungeonId: 'dng.test.future_mode',
        challengeSource: const ChallengeSource(
          mode: 'fixed_questions',
          questionIds: <String>['q.test.single_choice_visual'],
        ),
        gameMode: const GameModeConfig(
          kind: 'future_rhythm_stage',
          arenaTheme: '未来音乐节拍舞台',
        ),
      );
      final futureModeRes = checker.checkSupport(
        futureModeDungeon,
        <QuestionItem>[_makeTestQuestion('single_choice_visual')],
      );
      expect(futureModeRes.isPlayable, isFalse);
      expect(futureModeRes.reason, DungeonUnsupportedReason.unsupportedGameMode);
      expect(futureModeRes.previewMessage, isNotEmpty);

      final futureSourceDungeon = _makeTestDungeon(
        dungeonId: 'dng.test.dynamic_kp_mix',
        challengeSource: const ChallengeSource(
          mode: 'dynamic_kp_mix',
          minQuestions: 5,
          maxQuestions: 8,
        ),
        gameMode: const GameModeConfig(
          kind: 'bridge_builder',
          arenaTheme: '综合复习塔',
        ),
      );
      final futureSourceRes = checker.checkSupport(
        futureSourceDungeon,
        const <QuestionItem>[],
      );
      expect(futureSourceRes.isPlayable, isFalse);
      expect(
        futureSourceRes.reason,
        DungeonUnsupportedReason.dynamicChallengeSource,
      );
      expect(futureSourceRes.previewMessage, isNotEmpty);

      final unknownQuestionDungeon = _makeTestDungeon(
        dungeonId: 'dng.test.unknown_q',
        challengeSource: const ChallengeSource(
          mode: 'fixed_questions',
          questionIds: <String>['q.test.future_hologram'],
        ),
        gameMode: const GameModeConfig(
          kind: 'boss_beam_battle',
          arenaTheme: '未知题型测试',
        ),
      );
      final unknownQRes = checker.checkSupport(
        unknownQuestionDungeon,
        <QuestionItem>[_makeTestQuestion('future_hologram')],
      );
      expect(unknownQRes.isPlayable, isFalse);
      expect(
        unknownQRes.reason,
        DungeonUnsupportedReason.unsupportedQuestionType,
      );
      expect(unknownQRes.unsupportedGameplayTypes, <String>['future_hologram']);

      // fixed_questions with empty resolved list is not playable, whereas dynamic_mistakes IS.
      final emptyFixed = _makeTestDungeon(
        dungeonId: 'dng.test.empty_fixed',
        challengeSource: const ChallengeSource(
          mode: 'fixed_questions',
          questionIds: <String>['q.missing'],
        ),
        gameMode: const GameModeConfig(
          kind: 'bridge_builder',
          arenaTheme: '空题测试',
        ),
      );
      expect(
        checker.checkSupport(emptyFixed, const <QuestionItem>[]).reason,
        DungeonUnsupportedReason.emptyQuestions,
      );

      final dynamicMistake = _makeTestDungeon(
        dungeonId: 'dng.test.dynamic_mistakes',
        challengeSource: const ChallengeSource(
          mode: 'dynamic_mistakes',
          minQuestions: 3,
          maxQuestions: 6,
        ),
        gameMode: const GameModeConfig(
          kind: 'magic_kitchen',
          arenaTheme: '错题迷雾厨房',
        ),
      );
      expect(
        checker.checkSupport(dynamicMistake, const <QuestionItem>[]).isPlayable,
        isTrue,
      );
    });
  });
}
