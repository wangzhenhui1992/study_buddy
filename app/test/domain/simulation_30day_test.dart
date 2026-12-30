import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/avatar/avatar_growth_calculator.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/story/story_player_fsm.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const growthCalc = AvatarGrowthCalculator();
  const playFsm = PlaySessionFsm();
  const storyFsm = StoryPlayerFsm();

  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('30-day headless virtual player simulation', () {
    test(
        'Portrait A (slow starter with mistakes & L1 hints) never stalls or gets zero reward over 30 days',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = pack.questionsForDungeon(bridge.dungeonId);
      final miliDef = pack.companionsById['cmp.mili_fox']!;

      var profile = const ChildProfile(
        id: 'bot_a',
        nickname: '慢热小芽',
        avatarId: 'av_1',
        grade: 1,
        semester: 's1',
        activeCompanionId: 'cmp.mili_fox',
        onboardingCompleted: true,
        createdAt: 0,
        updatedAt: 0,
      );
      var companion = const CompanionStateRecord(
        profileId: 'bot_a',
        companionId: 'cmp.mili_fox',
        bondPoints: 0,
        evolutionStage: 1,
        unlockedAt: 0,
        updatedAt: 0,
      );
      var mastery = <String, KpMasteryRecord>{};
      final inventory = <String, int>{};
      var clearCount = 0;

      // Day 0 opening story.
      var sState = storyFsm.start(pack.onboardingStory()!);
      sState = storyFsm.advance(sState);
      sState = storyFsm.selectChoice(sState, 'ch_pat');
      sState = storyFsm.advance(sState);
      sState = storyFsm.advance(sState);
      companion = growthCalc
          .applyCompanionBond(
            state: companion,
            bondDelta: sState.completionSummary!.totalBondDelta,
            companion: miliDef,
          )
          .state;

      for (var day = 1; day <= 30; day++) {
        final nowMs = day * 86400000;
        var session = playFsm.start(
          dungeon: bridge,
          questions: questions,
          previousClearCount: clearCount,
          activeCompanionHasMaterialBoost: true,
          startedAtMs: nowMs,
        );

        // Q1: ask L1 hint, make 1 mistake, then correct.
        session = playFsm.requestHint(session);
        session = playFsm.submitAnswer(session, const <String>['T3']);
        expect(session.phase, PlaySessionPhase.feedbackRetry);
        session = playFsm.submitAnswer(session, const <String>['T4']);
        session = playFsm.advanceAfterCorrect(
          session,
          profileId: profile.id,
          existingMasteryByKpId: mastery,
          nowMs: nowMs + 15000,
        );

        // Q2: make 1 mistake then correct.
        session = playFsm.submitAnswer(session, 'A');
        session = playFsm.submitAnswer(session, 'B');
        session = playFsm.advanceAfterCorrect(
          session,
          profileId: profile.id,
          existingMasteryByKpId: mastery,
          nowMs: nowMs + 30000,
        );

        // Q3: correct on first try.
        session = playFsm.submitAnswer(session, 'F');
        session = playFsm.advanceAfterCorrect(
          session,
          profileId: profile.id,
          existingMasteryByKpId: mastery,
          nowMs: nowMs + 45000,
          random: Random(100 + day),
        );

        final settlement = session.settlement!;
        // Non-punitive: always >= 1 star and positive XP/stardust/materials.
        expect(settlement.starsEarned, greaterThanOrEqualTo(1));
        expect(settlement.xpEarned, greaterThan(0));
        expect(settlement.stardustEarned, greaterThan(0));

        final prevLevel = profile.level;
        profile = growthCalc
            .applyXp(
              profile: profile,
              xpDelta: settlement.xpEarned,
              growthStages: pack.growthStages,
              nowMs: nowMs,
            )
            .profile;
        expect(profile.level, greaterThanOrEqualTo(prevLevel));

        profile = growthCalc.applyStardust(
          profile: profile,
          delta: settlement.stardustEarned,
          nowMs: nowMs,
        );

        final prevStage = companion.evolutionStage;
        companion = growthCalc
            .applyCompanionBond(
              state: companion,
              bondDelta: settlement.companionBondEarned,
              companion: miliDef,
              nowMs: nowMs,
            )
            .state;
        expect(companion.evolutionStage, greaterThanOrEqualTo(prevStage));

        mastery = Map<String, KpMasteryRecord>.from(mastery)
          ..addAll(settlement.updatedKpMastery);
        for (final drop in settlement.itemDrops.entries) {
          inventory[drop.key] = (inventory[drop.key] ?? 0) + drop.value;
        }
        clearCount += 1;
      }

      // Over 30 days: 60 + 29*25 = 785 XP -> Lv.5 (100+140+180+220 = 640, rem 145).
      expect(profile.level, 5);
      expect(profile.stardust, 600);
      // Bond: 15 (opening) + 30*10 = 315 -> evolved all the way to stage 3!
      expect(companion.bondPoints, 315);
      expect(companion.evolutionStage, 3);
      // Mastery clamped cleanly to 100.0 without overflow.
      for (final kp in mastery.values) {
        expect(kp.masteryScore, inInclusiveRange(0.0, 100.0));
      }
      expect(inventory['rew.mat.acorn_wood']!, greaterThanOrEqualTo(90));
    });

    test(
        'Portrait B (perfect 3-star explorer) exhibits diminishing repeat XP and bounded economy',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = pack.questionsForDungeon(bridge.dungeonId);

      var totalXp = 0;
      var clearCount = 0;
      for (var day = 1; day <= 30; day++) {
        var session = playFsm.start(
          dungeon: bridge,
          questions: questions,
          previousClearCount: clearCount,
          startedAtMs: day * 86400000,
        );
        session = playFsm.submitAnswer(session, const <String>['T4']);
        session = playFsm.advanceAfterCorrect(
          session,
          profileId: 'bot_b',
          existingMasteryByKpId: const <String, KpMasteryRecord>{},
        );
        session = playFsm.submitAnswer(session, 'B');
        session = playFsm.advanceAfterCorrect(
          session,
          profileId: 'bot_b',
          existingMasteryByKpId: const <String, KpMasteryRecord>{},
        );
        session = playFsm.submitAnswer(session, 'F');
        session = playFsm.advanceAfterCorrect(
          session,
          profileId: 'bot_b',
          existingMasteryByKpId: const <String, KpMasteryRecord>{},
          random: Random(200 + day),
        );

        final settlement = session.settlement!;
        expect(settlement.starsEarned, 3);
        if (day == 1) {
          expect(settlement.xpEarned, 60);
        } else {
          expect(settlement.xpEarned, 25); // Diminishing repeat XP enforced.
        }
        totalXp += settlement.xpEarned;
        clearCount += 1;
      }

      expect(totalXp, 60 + 29 * 25);
    });
  });
}
