import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/play_session/question_renderers/question_renderers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

QuestionItem _buildSpotAndTapFixture() {
  const voice = VoiceScript(
    text: '点出图画里发亮的星星和蘑菇！',
    locale: 'zh-CN',
    speed: 'slow',
    audioStatus: 'tts_only',
  );
  return const QuestionItem(
    questionId: 'q.test.spot_forest',
    kpIds: <String>['kp.test.spot'],
    grade: 1,
    semester: 's1',
    subject: 'literacy',
    literacyDomain: 'nature_science',
    scenarios: <String>['literacy_explore'],
    gameplayType: 'spot_and_tap',
    difficulty: 1,
    cognitiveLevel: 'understand',
    estimatedSeconds: 30,
    prompt: QuestionPrompt(
      text: '点出图画里发光的星星和红蘑菇！',
      voiceScript: voice,
    ),
    interaction: QuestionInteraction(
      hotspots: <TapHotspot>[
        TapHotspot(
          hotspotId: 'hs_star',
          label: '星星',
          xPct: 25,
          yPct: 35,
          radiusPct: 16,
        ),
        TapHotspot(
          hotspotId: 'hs_stone',
          label: '小石头',
          xPct: 50,
          yPct: 75,
          radiusPct: 14,
        ),
        TapHotspot(
          hotspotId: 'hs_mushroom',
          label: '红蘑菇',
          xPct: 78,
          yPct: 50,
          radiusPct: 16,
        ),
      ],
    ),
    answer: QuestionAnswer(
      value: <String>['hs_star', 'hs_mushroom'],
      explanationForKid: '火眼金睛！星星和红蘑菇都找到啦！',
      explanationVoice: voice,
    ),
    hintLadder: <HintStep>[],
    errorDiagnosis: <ErrorDiagnosis>[],
    rewards: QuestionRewards(baseXp: 15, masteryWeight: 1.0),
    tags: <String>['测试'],
  );
}

void main() {
  const evaluator = QuestionEvaluator();

  group('Task 3.3 - Step-by-Step, Spot-and-Tap & Offline Speak-Repeat', () {
    testWidgets(
      'step_by_step_guided renders starter q.g1s1.math.u01_kp02_002 with inline step_hint on wrong step and locked step 1 on step 2',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final q = pack.questionsById['q.g1s1.math.u01_kp02_002']!;
        Object? submitted;
        final spoken = <VoiceScript>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: QuestionInteractionPanel(
                  question: q,
                  packRootPath: pack.packRoot,
                  showPinyin: true,
                  isLockedCorrect: false,
                  lastSubmittedAnswer: null,
                  lastWasWrong: false,
                  retryShakeNonce: 0,
                  onSubmitAnswer: (ans) => submitted = ans,
                  onSpeakScript: spoken.add,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Step 1 wrong option MINUS -> displays step_hint without resetting
        final minusOpt = find.byKey(
          ValueKey<String>('guided_opt_${q.questionId}_0_MINUS'),
        );
        expect(tester.getSize(minusOpt).height, greaterThanOrEqualTo(72));
        await tester.tap(minusOpt);
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey<String>('guided_step_hint_${q.questionId}_0')),
          findsOneWidget,
        );
        expect(find.textContaining('又游来了小鸭'), findsOneWidget);

        // Step 1 correct option PLUS -> locks step 1 and reveals step 2
        await tester.tap(
          find.byKey(ValueKey<String>('guided_opt_${q.questionId}_0_PLUS')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey<String>('guided_step_done_${q.questionId}_0')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey<String>('guided_step_active_${q.questionId}_1')),
          findsOneWidget,
        );

        // Step 2 wrong option N7 -> step 1 stays locked, step 2 hint appears
        await tester.tap(
          find.byKey(ValueKey<String>('guided_opt_${q.questionId}_1_N7')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey<String>('guided_step_done_${q.questionId}_0')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey<String>('guided_step_hint_${q.questionId}_1')),
          findsOneWidget,
        );

        // Step 2 correct option N8 -> submits ['PLUS', 'N8']
        await tester.tap(
          find.byKey(ValueKey<String>('guided_opt_${q.questionId}_1_N8')),
        );
        await tester.pumpAndSettle();

        expect(submitted, equals(const <String>['PLUS', 'N8']));
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
        expect(spoken, isNotEmpty);
      },
    );

    testWidgets(
      'spot_and_tap resolves percentage coordinates via QuestionEvaluator.hitTestHotspot at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final q = _buildSpotAndTapFixture();
        Object? submitted;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: QuestionInteractionPanel(
                  question: q,
                  packRootPath: 'assets/packs/sh-2026-g1s1-starter',
                  showPinyin: true,
                  isLockedCorrect: false,
                  lastSubmittedAnswer: null,
                  lastWasWrong: false,
                  retryShakeNonce: 0,
                  onSubmitAnswer: (ans) => submitted = ans,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final canvasFinder =
            find.byKey(ValueKey<String>('spot_canvas_${q.questionId}'));
        final rect = tester.getRect(canvasFinder);

        // Tap exact percentage coordinates for hs_star (25%, 35%) and hs_mushroom (78%, 50%)
        await tester.tapAt(
          Offset(rect.left + rect.width * 0.25, rect.top + rect.height * 0.35),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('找到啦：「星星」'), findsOneWidget);

        await tester.tapAt(
          Offset(rect.left + rect.width * 0.78, rect.top + rect.height * 0.50),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('找到啦：「红蘑菇」'), findsOneWidget);

        final submitBtn =
            find.byKey(ValueKey<String>('spot_submit_btn_${q.questionId}'));
        expect(tester.getSize(submitBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );

    testWidgets(
      'speak_repeat renders starter q.g1s1.english.u01_kp01_002 100% offline with demo voice, >=72dp mic wave animation, and self-assessment confirm',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final q = pack.questionsById['q.g1s1.english.u01_kp01_002']!;
        Object? submitted;
        final spoken = <VoiceScript>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: QuestionInteractionPanel(
                  question: q,
                  packRootPath: pack.packRoot,
                  showPinyin: true,
                  isLockedCorrect: false,
                  lastSubmittedAnswer: null,
                  lastWasWrong: false,
                  retryShakeNonce: 0,
                  onSubmitAnswer: (ans) => submitted = ans,
                  onSpeakScript: spoken.add,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hello! I am Mimi.'), findsOneWidget);

        // Tap demo speaker button
        await tester.tap(
          find.byKey(ValueKey<String>('speak_demo_btn_${q.questionId}')),
        );
        await tester.pumpAndSettle();
        expect(spoken.any((s) => s.text == 'Hello! I am Mimi.'), isTrue);

        // Tap >= 72dp mic button and ensure finite sound-wave animation settles cleanly
        final micBtn =
            find.byKey(ValueKey<String>('speak_mic_btn_${q.questionId}'));
        expect(tester.getSize(micBtn).width, greaterThanOrEqualTo(72));
        expect(tester.getSize(micBtn).height, greaterThanOrEqualTo(72));
        await tester.tap(micBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('跟读声波亮起来了'), findsOneWidget);

        // Tap replay demo & self-assessment confirm
        final replayBtn = find.byKey(
          ValueKey<String>('speak_replay_demo_btn_${q.questionId}'),
        );
        final confirmBtn =
            find.byKey(ValueKey<String>('speak_confirm_btn_${q.questionId}'));
        expect(tester.getSize(replayBtn).height, greaterThanOrEqualTo(56));
        expect(tester.getSize(confirmBtn).height, greaterThanOrEqualTo(56));

        await tester.tap(replayBtn);
        await tester.pumpAndSettle();
        expect(spoken.length, greaterThanOrEqualTo(2));

        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );
  });
}
