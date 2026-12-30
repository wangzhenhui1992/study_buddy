import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/features/play_session/question_renderers/question_renderers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

void main() {
  const evaluator = QuestionEvaluator();

  group('Task 3.2 - Matching Pairs & Dual-Mode Sorting Buckets Renderers', () {
    testWidgets(
      'matching_pairs renders starter q.g1s1.chinese.u01_kp01_001 with Bezier arcs, tap pairing, undo & confirm at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final q = pack.questionsById['q.g1s1.chinese.u01_kp01_001']!;
        Object? submitted;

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
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey<String>('match_arcs_${q.questionId}')),
          findsOneWidget,
        );

        // Verify >= 72dp card heights
        for (final pair in q.interaction.pairs) {
          final leftFinder = find.byKey(
            ValueKey<String>('match_left_${q.questionId}_${pair.leftId}'),
          );
          final rightFinder = find.byKey(
            ValueKey<String>('match_right_${q.questionId}_${pair.rightId}'),
          );
          expect(tester.getSize(leftFinder).height, greaterThanOrEqualTo(72));
          expect(tester.getSize(rightFinder).height, greaterThanOrEqualTo(72));
        }

        // Pair L1 -> R2 (mistake), then undo by tapping paired L1
        await tester.tap(
          find.byKey(ValueKey<String>('match_left_${q.questionId}_L1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey<String>('match_right_${q.questionId}_R2')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('已连 1/4 对'), findsOneWidget);

        // Undo L1 by tapping paired left card
        await tester.tap(
          find.byKey(ValueKey<String>('match_left_${q.questionId}_L1')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('已连 0/4 对'), findsOneWidget);

        // Pair all 4 correctly
        for (final pair in q.interaction.pairs) {
          await tester.tap(
            find.byKey(
              ValueKey<String>('match_left_${q.questionId}_${pair.leftId}'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              ValueKey<String>('match_right_${q.questionId}_${pair.rightId}'),
            ),
          );
          await tester.pumpAndSettle();
        }
        expect(find.textContaining('已连 4/4 对'), findsOneWidget);

        final submitBtn =
            find.byKey(ValueKey<String>('match_submit_btn_${q.questionId}'));
        expect(tester.getSize(submitBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(
          submitted,
          equals(const <String, String>{
            'L1': 'R1',
            'L2': 'R2',
            'L3': 'R3',
            'L4': 'R4',
          }),
        );
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );

    testWidgets(
      'sorting_buckets renders starter q.g1s1.literacy.u01_kp01_001 with tap-to-assign, chip undo, AND drag-and-drop at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final q = pack.questionsById['q.g1s1.literacy.u01_kp01_001']!;
        Object? submitted;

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
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final bananaFinder = find.byKey(
          ValueKey<String>('sort_item_${q.questionId}_it_banana'),
        );
        final wetBucket = find.byKey(
          ValueKey<String>('sort_bucket_${q.questionId}_wet_waste'),
        );
        final recyclableBucket = find.byKey(
          ValueKey<String>('sort_bucket_${q.questionId}_recyclable'),
        );
        expect(tester.getSize(bananaFinder).height, greaterThanOrEqualTo(72));

        // 1. Tap-to-assign banana into wrong recyclable bucket, then undo chip!
        await tester.tap(bananaFinder);
        await tester.pumpAndSettle();
        await tester.tap(recyclableBucket);
        await tester.pumpAndSettle();
        final placedBanana = find.byKey(
          ValueKey<String>('sort_placed_${q.questionId}_it_banana'),
        );
        expect(placedBanana, findsOneWidget);

        // Undo by tapping chip inside bucket
        await tester.tap(placedBanana);
        await tester.pumpAndSettle();
        expect(bananaFinder, findsOneWidget);

        // 2. Drag-and-drop banana into wet_waste bucket!
        final dragDelta =
            tester.getCenter(wetBucket) - tester.getCenter(bananaFinder);
        await tester.drag(bananaFinder, dragDelta);
        await tester.pumpAndSettle();
        expect(placedBanana, findsOneWidget);

        // 3. Assign remaining 3 items via tap-to-assign
        Future<void> tapAssign(String itemId, Finder targetBucket) async {
          await tester.tap(
            find.byKey(ValueKey<String>('sort_item_${q.questionId}_$itemId')),
          );
          await tester.pumpAndSettle();
          await tester.tap(targetBucket);
          await tester.pumpAndSettle();
        }

        await tapAssign('it_bottle', recyclableBucket);
        await tapAssign('it_box', recyclableBucket);
        await tapAssign('it_apple', wetBucket);

        final submitBtn =
            find.byKey(ValueKey<String>('sort_submit_btn_${q.questionId}'));
        expect(tester.getSize(submitBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(
          submitted,
          equals(const <String, String>{
            'it_banana': 'wet_waste',
            'it_bottle': 'recyclable',
            'it_box': 'recyclable',
            'it_apple': 'wet_waste',
          }),
        );
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );
  });
}
