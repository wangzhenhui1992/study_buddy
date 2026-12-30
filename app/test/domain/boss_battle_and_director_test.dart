import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const bossFsm = BossBattleFsm();
  const director = AdaptiveDirector();
  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('BossBattleFsm (shield break, leaf_shield absorption, non-punitive floor)',
      () {
    test('breaks all 3 shields of Pinecone King across 3 starlight beams and transitions expressions',
        () {
      final bossDungeon = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
      final bossConfig = bossDungeon.bossConfig!;

      var state = bossFsm.start(
        bossConfig: bossConfig,
        hasLeafShieldSkill: false,
      );
      expect(state.bossName, '顽皮松果大王');
      expect(state.maxShieldPoints, 3);
      expect(state.remainingShieldPoints, 3);
      expect(state.starlightBeamCount, 0);
      expect(state.remainingHearts, 3);
      expect(state.leafShieldCharges, 0);
      expect(state.isDefeated, isFalse);
      expect(state.bossExpression, BossExpression.playful);
      expect(state.lastAction, BossBattleAction.intro);

      // Hit 1
      state = bossFsm.onCorrectAnswer(state);
      expect(state.remainingShieldPoints, 2);
      expect(state.starlightBeamCount, 1);
      expect(state.shieldsBroken, 1);
      expect(state.lastAction, BossBattleAction.beamHit);
      expect(state.bossExpression, BossExpression.surprised);
      expect(state.isDefeated, isFalse);

      // Hit 2
      state = bossFsm.onCorrectAnswer(state);
      expect(state.remainingShieldPoints, 1);
      expect(state.starlightBeamCount, 2);
      expect(state.isDefeated, isFalse);

      // Hit 3 -> Defeated!
      state = bossFsm.onCorrectAnswer(state);
      expect(state.remainingShieldPoints, 0);
      expect(state.starlightBeamCount, 3);
      expect(state.shieldBreakFraction, closeTo(1.0, 0.001));
      expect(state.isDefeated, isTrue);
      expect(state.lastAction, BossBattleAction.bossDefeated);
      expect(state.bossExpression, BossExpression.applauding);
    });

    test('leaf_shield absorbs 1st miss with zero heart loss and minimum 1 heart is always protected',
        () {
      final bossDungeon = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
      final bossConfig = bossDungeon.bossConfig!;

      var state = bossFsm.start(
        bossConfig: bossConfig,
        hasLeafShieldSkill: true,
        maxHearts: 3,
      );
      expect(state.leafShieldCharges, 1);
      expect(state.hasActiveLeafShield, isTrue);
      expect(state.remainingHearts, 3);

      // 1st wrong -> absorbed harmlessly by leaf_shield
      state = bossFsm.onWrongAnswer(state);
      expect(state.leafShieldCharges, 0);
      expect(state.leafShieldConsumedCount, 1);
      expect(state.remainingHearts, 3);
      expect(state.lastAction, BossBattleAction.leafShieldAbsorbed);
      expect(state.bossExpression, BossExpression.surprised);

      // 2nd wrong -> 2 hearts
      state = bossFsm.onWrongAnswer(state);
      expect(state.remainingHearts, 2);
      expect(state.lastAction, BossBattleAction.heartTouched);
      expect(state.bossExpression, BossExpression.giggling);

      // 3rd wrong -> 1 heart (minimum floor reached)
      state = bossFsm.onWrongAnswer(state);
      expect(state.remainingHearts, 1);
      expect(state.lastAction, BossBattleAction.heartTouched);

      // 4th wrong -> STILL 1 heart (protected, NEVER kicks child out!)
      state = bossFsm.onWrongAnswer(state);
      expect(state.remainingHearts, 1);
      expect(state.lastAction, BossBattleAction.gentleHeartProtected);
      expect(state.statusMessage, contains('温暖心心'));

      // 5th wrong -> STILL 1 heart
      state = bossFsm.onWrongAnswer(state);
      expect(state.remainingHearts, 1);
      expect(state.lastAction, BossBattleAction.gentleHeartProtected);
      expect(state.isDefeated, isFalse);
    });

    test('respects helperSkillAllowed == false by disabling leaf_shield charges',
        () {
      const noSkillBoss = BossConfig(
        bossName: '纯考场大王',
        bossVisual: MediaRef(
          path: 'assets/images/boss.webp',
          altText: 'Boss',
          status: 'planned',
        ),
        shieldPoints: 2,
        helperSkillAllowed: false,
      );

      final state = bossFsm.start(
        bossConfig: noSkillBoss,
        hasLeafShieldSkill: true,
      );
      expect(state.leafShieldCharges, 0);
      expect(state.hasActiveLeafShield, isFalse);
    });
  });

  group('AdaptiveDirector (offline deterministic L1 hint coaching)', () {
    test('stays silent after 1 wrong attempt and triggers inviteL1Hint after 2 consecutive wrongs',
        () {
      final qWithMaterial = pack.questionsById['q.g1s1.math.u01_kp01_001']!;
      final diagnosis = qWithMaterial.errorDiagnosis.first;

      // 0 wrongs -> silent
      expect(
        director.evaluate(
          question: qWithMaterial,
          consecutiveWrongCount: 0,
          revealedHintLevel: 0,
        ),
        AdaptiveDirectorSuggestion.none,
      );

      // 1 wrong -> silent (do not interrupt prematurely)
      expect(
        director.evaluate(
          question: qWithMaterial,
          consecutiveWrongCount: 1,
          revealedHintLevel: 0,
          lastDiagnosis: diagnosis,
        ),
        AdaptiveDirectorSuggestion.none,
      );

      // 2 consecutive wrongs without hint -> invite L1 hint + recommended material!
      final suggestion = director.evaluate(
        question: qWithMaterial,
        consecutiveWrongCount: 2,
        revealedHintLevel: 0,
        lastDiagnosis: diagnosis,
      );
      expect(suggestion.hasSuggestion, isTrue);
      expect(suggestion.action, AdaptiveDirectorAction.inviteL1Hint);
      expect(suggestion.shouldHighlightHintButton, isTrue);
      expect(
        suggestion.recommendedMaterialId,
        'mat.g1s1.math.u01_add10_preview',
      );
      expect(suggestion.message, contains('免费'));
    });

    test('stays silent once L1 hint is already revealed (never nags repeatedly)',
        () {
      final q = pack.questionsById['q.g1s1.math.u01_kp02_002']!;
      final suggestion = director.evaluate(
        question: q,
        consecutiveWrongCount: 3,
        revealedHintLevel: 1,
      );
      expect(suggestion, AdaptiveDirectorSuggestion.none);
      expect(suggestion.hasSuggestion, isFalse);
    });

    test('suggests L1 hint cleanly even when question has no recommended_material_id',
        () {
      final qNoMaterial = pack.questionsById['q.g1s1.math.u01_kp02_002']!;
      final suggestion = director.evaluate(
        question: qNoMaterial,
        consecutiveWrongCount: 2,
        revealedHintLevel: 0,
      );
      expect(suggestion.action, AdaptiveDirectorAction.inviteL1Hint);
      expect(suggestion.recommendedMaterialId, isNull);
      expect(suggestion.message, isNotEmpty);
    });
  });
}
