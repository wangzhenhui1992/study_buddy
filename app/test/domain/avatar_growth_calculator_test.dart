import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/avatar/avatar_growth_calculator.dart';
import 'package:study_buddy/domain/models/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const calculator = AvatarGrowthCalculator();

  late LoadedContentPack starterPack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    starterPack = await repo.loadBuiltinPack();
  });

  ChildProfile sampleProfile({
    int level = 1,
    int xp = 0,
    int stardust = 0,
  }) {
    return ChildProfile(
      id: 'profile_1',
      nickname: '星光小果',
      avatarId: 'avatar_sprout',
      grade: 1,
      semester: 's1',
      level: level,
      xp: xp,
      stardust: stardust,
      activeCompanionId: 'cmp.mili_fox',
      onboardingCompleted: false,
      createdAt: 1000,
      updatedAt: 1000,
    );
  }

  group('AvatarGrowthCalculator', () {
    test('follows exact XP curve xp_to_next(L) = 100 + (L - 1) * 40', () {
      expect(calculator.xpToNextLevel(1), 100);
      expect(calculator.xpToNextLevel(2), 140);
      expect(calculator.xpToNextLevel(5), 260);
      expect(calculator.xpToNextLevel(10), 460);
      expect(calculator.xpToNextLevel(0), 100);
    });

    test('levels up immutably from Lv.1 (80 XP) + 60 XP -> Lv.2 (40 XP)', () {
      final original = sampleProfile(level: 1, xp: 80);

      final result = calculator.applyXp(
        profile: original,
        xpDelta: 60,
        growthStages: starterPack.growthStages,
        nowMs: 2000,
      );

      // Original profile remains untouched (immutability).
      expect(original.level, 1);
      expect(original.xp, 80);

      expect(result.leveledUp, isTrue);
      expect(result.levelsGained, 1);
      expect(result.profile.level, 2);
      expect(result.profile.xp, 40);
      expect(result.profile.updatedAt, 2000);
      expect(result.xpToNextLevel, 140);
      expect(result.newStage?.stageId, 'stg.sprout');
      expect(result.stageChanged, isFalse);
    });

    test('supports multi-level jump and transitions across all 4 growth stages',
        () {
      // Lv.1 -> Lv.6 requires 100 + 140 + 180 + 220 + 260 = 900 XP.
      final p1 = sampleProfile(level: 1, xp: 0);
      final toLv6 = calculator.applyXp(
        profile: p1,
        xpDelta: 915,
        growthStages: starterPack.growthStages,
      );
      expect(toLv6.profile.level, 6);
      expect(toLv6.profile.xp, 15);
      expect(toLv6.levelsGained, 5);
      expect(toLv6.previousStage?.stageId, 'stg.sprout');
      expect(toLv6.newStage?.stageId, 'stg.forest_explorer');
      expect(toLv6.stageChanged, isTrue);

      expect(
        calculator.stageForLevel(16, starterPack.growthStages)?.stageId,
        'stg.star_scholar',
      );
      expect(
        calculator.stageForLevel(31, starterPack.growthStages)?.stageId,
        'stg.galaxy_guardian',
      );
      expect(
        calculator.stageForLevel(150, starterPack.growthStages)?.stageId,
        'stg.galaxy_guardian',
      );
    });

    test('clamps negative XP, stardust, and material quantities safely >= 0',
        () {
      final profile = sampleProfile(level: 2, xp: 50, stardust: 10);

      final xpResult = calculator.applyXp(
        profile: profile,
        xpDelta: -999,
        growthStages: starterPack.growthStages,
      );
      expect(xpResult.appliedXp, 0);
      expect(xpResult.profile.level, 2);
      expect(xpResult.profile.xp, 50);

      final stardustAfterSpend = calculator.applyStardust(
        profile: profile,
        delta: -50,
        nowMs: 3000,
      );
      expect(stardustAfterSpend.stardust, 0);
      expect(profile.stardust, 10);

      final mat = const InventoryItemRecord(
        profileId: 'profile_1',
        rewardId: 'rew.mat.acorn_wood',
        category: 'craft_material',
        quantity: 2,
        unlockedAt: 1000,
        updatedAt: 1000,
      );
      final clampedMat = calculator.applyItemQuantity(
        item: mat,
        delta: -10,
        nowMs: 3000,
      );
      expect(clampedMat.quantity, 0);
      expect(mat.quantity, 2);
    });

    test('companion bond never decreases and evolves across 3 stages cleanly',
        () {
      final miliDef = starterPack.companionsById['cmp.mili_fox']!;
      final initialState = const CompanionStateRecord(
        profileId: 'profile_1',
        companionId: 'cmp.mili_fox',
        bondPoints: 90,
        evolutionStage: 1,
        unlockedAt: 1000,
        updatedAt: 1000,
      );

      // +15 bond crosses threshold 100 -> stage 2.
      final evolved2 = calculator.applyCompanionBond(
        state: initialState,
        bondDelta: 15,
        companion: miliDef,
        nowMs: 2000,
      );
      expect(initialState.bondPoints, 90);
      expect(evolved2.state.bondPoints, 105);
      expect(evolved2.state.evolutionStage, 2);
      expect(evolved2.evolved, isTrue);
      expect(evolved2.currentEvolution?.title, '森林小侦探米粒');

      // Negative bond delta is strictly clamped to 0 and never downgrades.
      final negativeAttempt = calculator.applyCompanionBond(
        state: evolved2.state,
        bondDelta: -50,
        companion: miliDef,
        nowMs: 3000,
      );
      expect(negativeAttempt.appliedBondDelta, 0);
      expect(negativeAttempt.state.bondPoints, 105);
      expect(negativeAttempt.state.evolutionStage, 2);
      expect(negativeAttempt.evolved, isFalse);

      // Reaching >= 300 evolves to stage 3.
      final evolved3 = calculator.applyCompanionBond(
        state: evolved2.state,
        bondDelta: 200,
        companion: miliDef,
        nowMs: 4000,
      );
      expect(evolved3.state.bondPoints, 305);
      expect(evolved3.state.evolutionStage, 3);
      expect(evolved3.evolved, isTrue);
      expect(evolved3.currentEvolution?.title, '星光尾巴守护狐');
    });
  });
}
