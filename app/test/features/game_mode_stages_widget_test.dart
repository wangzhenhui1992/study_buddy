import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/play_session/stages/stages.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

Dungeon _cloneDungeonWithMode(Dungeon base, GameModeConfig? gameMode) {
  return Dungeon(
    dungeonId: '${base.dungeonId}_${gameMode?.kind ?? 'legacy'}',
    dungeonType: base.dungeonType,
    title: base.title,
    storyTheme: base.storyTheme,
    grade: base.grade,
    semester: base.semester,
    subject: base.subject,
    kpIds: base.kpIds,
    unlockRule: base.unlockRule,
    recommendedMinutes: base.recommendedMinutes,
    challengeSource: base.challengeSource,
    bossConfig: gameMode?.kind == 'boss_beam_battle'
        ? (base.bossConfig ??
            const BossConfig(
              bossName: '顽皮松果大王',
              bossVisual: MediaRef(
                path: 'assets/images/boss_pinecone_king.webp',
                altText: '松果大王',
                status: 'planned',
              ),
              shieldPoints: 3,
              helperSkillAllowed: true,
            ))
        : null,
    starRules: base.starRules,
    rewards: base.rewards,
    gameMode: gameMode,
    companionDialogue: base.companionDialogue,
  );
}

void main() {
  group('Task 4.1 - All 5 Light-Game Mode Shells + v1.0 Standard Stage', () {
    testWidgets(
      'GameModeStageFactory dispatches all 6 stages cleanly with zero overflow at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final boss = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
        final kitchen = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
        final bubble = pack.dungeonsById['dng.g1s1.literacy.u01_green_island']!;
        final treasure = _cloneDungeonWithMode(
          bridge,
          const GameModeConfig(
            kind: 'treasure_hunt',
            arenaTheme: '星空藏宝图',
          ),
        );
        final legacyV1 = _cloneDungeonWithMode(bridge, null);
        final sampleQuestions = pack.questionsForDungeon(bridge.dungeonId);

        final cases = <(Dungeon, String)>[
          (bridge, 'stage_bridge_builder'),
          (kitchen, 'stage_magic_kitchen'),
          (bubble, 'stage_bubble_sorting'),
          (boss, 'stage_boss_beam_battle'),
          (treasure, 'stage_treasure_hunt'),
          (legacyV1, 'stage_standard_adventure'),
        ];

        const fsm = PlaySessionFsm();
        for (final (dungeon, expectedKey) in cases) {
          final session = fsm.start(
            dungeon: dungeon,
            questions: sampleQuestions,
            previousClearCount: 0,
            hasLeafShieldSkill: true,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 980,
                    height: 190,
                    child: GameModeStageFactory.buildStage(
                      session: session,
                      companionId: 'cmp.mili_fox',
                      evolutionStage: 1,
                      sparkleNonce: 1,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(ValueKey<String>(expectedKey)),
            findsOneWidget,
            reason: 'Expected stage key $expectedKey for mode ${dungeon.gameMode?.kind}',
          );
        }
      },
    );

    testWidgets(
      'BossBeamBattleStageCanvas renders shield count, hearts, leaf shield, and fires finite rainbow beam on correct answer',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final bossDungeon =
            pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
        final questions = pack.questionsForDungeon(bossDungeon.dungeonId);

        const fsm = PlaySessionFsm();
        var state = fsm.start(
          dungeon: bossDungeon,
          questions: questions,
          previousClearCount: 0,
          hasLeafShieldSkill: true,
        );

        Future<void> pumpStage(PlaySessionState s, int sparkle) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 980,
                    height: 195,
                    child: GameModeStageFactory.buildStage(
                      session: s,
                      companionId: 'cmp.mili_fox',
                      evolutionStage: 2,
                      sparkleNonce: sparkle,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        await pumpStage(state, 0);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey<String>('boss_hearts_row')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('boss_leaf_shield_badge')), findsOneWidget);
        expect(find.text('护盾 3/3'), findsOneWidget);

        // Wrong answer #1 -> leaf shield absorbs, hearts remain 3!
        state = fsm.submitAnswer(state, const <String>['T3']);
        await pumpStage(state, 0);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('boss_leaf_shield_badge')), findsNothing);
        expect(find.textContaining('护盾叶子稳稳挡住'), findsOneWidget);
        expect(state.bossState!.remainingHearts, 3);

        // Wrong answers #2, #3, #4 -> hearts never drop below 1 warm protected heart
        state = fsm.submitAnswer(state, const <String>['T3']);
        state = fsm.submitAnswer(state, const <String>['T3']);
        state = fsm.submitAnswer(state, const <String>['T3']);
        await pumpStage(state, 0);
        await tester.pumpAndSettle();
        expect(state.bossState!.remainingHearts, 1);
        expect(find.textContaining('温暖心心'), findsOneWidget);

        // Correct answer #1 -> fires finite rainbow starlight beam & breaks shield 3 -> 2
        state = fsm.submitAnswer(state, const <String>['T4']);
        await pumpStage(state, 1);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('护盾 2/3'), findsOneWidget);

        // Advance & solve Q2 + Q3 to break remaining shields -> boss defeated!
        state = fsm.advanceAfterCorrect(
          state,
          profileId: 'p1',
          existingMasteryByKpId: const <String, dynamic>{}.cast(),
        );
        state = fsm.submitAnswer(state, 'F');
        await pumpStage(state, 2);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('护盾 1/3'), findsOneWidget);

        state = fsm.advanceAfterCorrect(
          state,
          profileId: 'p1',
          existingMasteryByKpId: const <String, dynamic>{}.cast(),
        );
        state = fsm.submitGuidedStep(state, stepIndex: 0, selectedOptionId: 'PLUS');
        state = fsm.submitGuidedStep(state, stepIndex: 1, selectedOptionId: 'N8');
        await pumpStage(state, 3);
        await tester.pump(const Duration(milliseconds: 260));
        await tester.pumpAndSettle();
        expect(find.text('护盾 0/3'), findsOneWidget);
        expect(state.bossState!.isDefeated, isTrue);
        expect(find.textContaining('鼓掌认输'), findsOneWidget);
      },
    );

    testWidgets(
      'magic_kitchen, bubble_sorting, treasure_hunt, and standard_adventure progress smoothly to completion with zero overflow at 1280x800 and 1024x600',
      (tester) async {
        for (final viewport in const <Size>[Size(1024, 600), Size(1280, 800)]) {
          setTabletViewport(tester, size: viewport);
          final pack = await PackRepository(
            assetSource: createSyncedStarterPackSource(),
          ).loadBuiltinPack();
          final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
          final kitchen = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
          final bubble = pack.dungeonsById['dng.g1s1.literacy.u01_green_island']!;
          final treasure = _cloneDungeonWithMode(
            bridge,
            const GameModeConfig(
              kind: 'treasure_hunt',
              arenaTheme: '星空藏宝图',
            ),
          );
          final legacyV1 = _cloneDungeonWithMode(bridge, null);
          final qSingle = pack.questionsById['q.g1s1.math.u01_kp02_001']!;

          const fsm = PlaySessionFsm();
          final specs = <(Dungeon, String, String)>[
            (kitchen, '驱雾彩虹果酱 1/1 勺', '1/1 勺果酱'),
            (bubble, '泡泡入篮 1/1', '1/1 个泡泡'),
            (treasure, '星空寻宝 1/1 步', '1/1 步星迹'),
            (legacyV1, '星光闯关 1/1', '1/1 颗星'),
          ];

          for (final (dungeon, stageBadge, topProgress) in specs) {
            var session = fsm.start(
              dungeon: dungeon,
              questions: <QuestionItem>[qSingle],
              previousClearCount: 0,
            );
            session = fsm.submitAnswer(session, 'B');

            await tester.pumpWidget(
              MaterialApp(
                theme: buildStudyBuddyTheme(),
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: viewport.width - 40,
                      height: viewport.height < 650 ? 170 : 210,
                      child: GameModeStageFactory.buildStage(
                        session: session,
                        companionId: 'cmp.momo_owl',
                        evolutionStage: 3,
                        sparkleNonce: 2,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text(stageBadge), findsOneWidget);
            expect(GameModeStageFactory.progressLabel(session), topProgress);
          }

          // Verify exact M1 bridge_builder copy preserved
          final bridgeSession = fsm.start(
            dungeon: bridge,
            questions: <QuestionItem>[qSingle],
            previousClearCount: 0,
          );
          expect(GameModeStageFactory.progressLabel(bridgeSession), '0/1 块木板');
          expect(
            GameModeStageFactory.nextStepCta(bridgeSession, isLast: false),
            '下一块木板',
          );
          expect(
            GameModeStageFactory.nextStepCta(bridgeSession, isLast: true),
            '打开对岸宝箱',
          );
          expect(
            GameModeStageFactory.fillBlankSubmitLabel('bridge_builder'),
            '放上木板',
          );
          expect(
            GameModeStageFactory.continueDialogLabel('bridge_builder'),
            '继续修桥',
          );
        }
      },
    );
  });
}
