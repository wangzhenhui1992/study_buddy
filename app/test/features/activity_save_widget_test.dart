import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/homework_lab/homework_lab.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/preview_guide/preview_guide.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

class _DelayedStore extends DelegatingGameStorageBundle {
  _DelayedStore() : super(WebLocalGameStore());
  int attempts = 0;
  bool failNext = true;
  Completer<void>? pause;

  @override
  Future<T> runActivityTransaction<T>(Future<T> Function() activity) {
    attempts++;
    final stop = pause;
    final fail = failNext;
    pause = null;
    failNext = false;
    return super.runActivityTransaction(() async {
      final result = await activity();
      if (stop != null) await stop.future;
      if (fail) throw StateError('simulated save failure');
      return result;
    });
  }
}

const _first = 'q.g1s1.math.u01_kp01_001';
const _second = 'q.g1s1.math.u01_kp02_001';
const _profile = 'profile_primary';
Finder _key(String id) => find.byKey(ValueKey(id));

Future<_DelayedStore> _open(
  WidgetTester tester, {
  Widget home = const HomeworkLabScreen(),
  Size size = const Size(1024, 528),
}) async {
  setTabletViewport(tester, size: size);
  final store = _DelayedStore();
  addTearDown(store.close);
  await seedCompletedOnboardingProfile(store);
  await tester.pumpWidget(
    ProviderScope(
      overrides: buildTestOverrides(
        storage: store,
        voiceService: RecordingAudioVoiceService(),
      ),
      child: MaterialApp(theme: buildStudyBuddyTheme(), home: home),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final item = _key(key);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> _answer(WidgetTester tester, String tile) async {
  await _tap(tester, 'fill_tile_${_first}_$tile');
  await _tap(tester, 'fill_blank_submit_btn_$_first');
}

void main() {
  for (final preview in [true, false]) {
    testWidgets(
      'late save failure after leaving ${preview ? 'preview' : 'dungeon'}',
      (tester) async {
        final visible = ValueNotifier(true);
        addTearDown(visible.dispose);
        final store = await _open(
          tester,
          size: const Size(1024, 600),
          home: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, show, child) =>
                show ? child! : const SizedBox.shrink(),
            child: preview
                ? const PreviewGuideScreen(
                    materialId: 'mat.g1s1.math.u01_add10_preview',
                  )
                : const PlaySessionScreen(
                    dungeonId: 'dng.g1s1.math.u01_forest_bridge',
                  ),
          ),
        );
        final next = preview
            ? 'preview_qc_next_btn'
            : 'bridge_next_question_btn';
        if (preview) {
          await _tap(tester, 'preview_next_slide_btn');
          await _tap(tester, 'preview_next_slide_btn');
        }
        await _answer(tester, 'T4');
        await _tap(tester, next);
        await _tap(tester, 'answer_opt_${_second}_B');
        if (!preview) {
          await _tap(tester, next);
          await _tap(tester, 'answer_tf_q.g1s1.math.u01_kp02_003_F');
        }
        final gate = Completer<void>();
        store.pause = gate;
        await _tap(tester, next);
        expect(store.attempts, 1);
        visible.value = false;
        await tester.pumpAndSettle();
        gate.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(await store.sessions.listSessionLogs(_profile), isEmpty);
      },
    );
  }

  testWidgets('late failure cannot follow a child to the next question', (
    tester,
  ) async {
    final store = await _open(tester);
    final gate = Completer<void>();
    store.pause = gate;
    await _answer(tester, 'T3');
    await _tap(tester, 'homework_q_item_$_second');
    gate.complete();
    await tester.pumpAndSettle();
    expect(_key('homework_save_error_banner'), findsNothing);
    expect(_key('homework_retry_save_btn'), findsNothing);
    expect(await store.dungeons.listKpMastery(_profile), isEmpty);
    await _tap(tester, 'answer_opt_${_second}_B');
    expect(_key('homework_correct_banner'), findsOneWidget);
    expect(
      (await store.dungeons.listKpMastery(_profile)).single.correctCount,
      1,
    );
  });

  testWidgets('a previous success cannot mark a pending mistake as saved', (
    tester,
  ) async {
    final store = await _open(tester);
    final first = Completer<void>();
    final second = Completer<void>();
    store.failNext = false;
    store.pause = first;
    await _answer(tester, 'T3');
    await _tap(tester, 'homework_q_item_$_second');
    store.pause = second;
    await _tap(tester, 'answer_opt_${_second}_A');
    first.complete();
    await tester.pumpAndSettle();
    expect(store.attempts, 2);
    expect(_key('homework_mistake_saved_badge'), findsNothing);
    expect(find.text('正在记录本次练习……'), findsOneWidget);
    expect(
      (await store.dungeons.listMistakes(_profile)).single.questionId,
      _first,
    );
    second.complete();
    await tester.pumpAndSettle();
    expect(_key('homework_mistake_saved_badge'), findsOneWidget);
    expect(await store.dungeons.listMistakes(_profile), hasLength(2));
  });

  testWidgets('guided answers survive retries without redoing the steps', (
    tester,
  ) async {
    final store = await _open(tester);
    const id = 'q.g1s1.math.u01_kp02_002';
    await _tap(tester, 'homework_q_item_$id');
    await _tap(tester, 'guided_opt_${id}_0_MINUS');
    await _tap(tester, 'homework_retry_save_btn');
    expect(
      (await store.dungeons.listMistakes(_profile)).single.wrongAnswerJson,
      '"MINUS"',
    );
    await _tap(tester, 'guided_opt_${id}_0_PLUS');
    store.failNext = true;
    await _tap(tester, 'guided_opt_${id}_1_N8');
    await _tap(tester, 'homework_retry_save_btn');
    expect(_key('homework_correct_banner'), findsOneWidget);
    expect(_key('homework_save_error_banner'), findsNothing);
    final mastery = (await store.dungeons.listKpMastery(_profile)).single;
    expect(mastery.attempts, 2);
    expect(mastery.correctCount, 1);
  });

  for (final correct in [false, true]) {
    testWidgets(
      'retry saves a ${correct ? 'correct' : 'wrong'} answer just once',
      (tester) async {
        final store = await _open(tester);
        await _answer(tester, correct ? 'T4' : 'T3');
        expect(_key('homework_save_error_banner'), findsOneWidget);
        expect(await store.dungeons.listKpMastery(_profile), isEmpty);
        expect(await store.dungeons.listMistakes(_profile), isEmpty);
        final retry = _key('homework_retry_save_btn');
        expect(tester.getSize(retry).height, greaterThanOrEqualTo(56));
        await tester.ensureVisible(retry);
        await tester.pumpAndSettle();
        // Dispatch the same stale callback twice before Flutter rebuilds.
        final save = tester.widget<TactileGameButton>(retry).onPressed!;
        save();
        save();
        await tester.pumpAndSettle();
        expect(store.attempts, 2);
        expect(retry, findsNothing);
        expect(_key('homework_save_error_banner'), findsNothing);
        final mastery = (await store.dungeons.listKpMastery(_profile)).single;
        expect(mastery.attempts, 1);
        expect(mastery.correctCount, correct ? 1 : 0);
        final mistakes = await store.dungeons.listMistakes(_profile);
        if (correct) {
          expect(mistakes, isEmpty);
          expect(_key('homework_correct_banner'), findsOneWidget);
        } else {
          expect(mistakes.single.questionId, _first);
          expect(mistakes.single.wrongAnswerJson, '["T3"]');
          expect(_key('homework_mistake_saved_badge'), findsOneWidget);
        }
        expect(
          (await store.streakPacing.getStreakState(_profile))!.currentStreak,
          correct ? 1 : 0,
        );
      },
    );
  }
}
