import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/packs/grade_library.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

class _LocalCourses extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester t, String key) async {
  final button = _key(key);
  expect(button, findsOneWidget, reason: key);
  await t.ensureVisible(button);
  await t.pumpAndSettle();
  await t.tap(button);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: key);
}

Future<ProviderContainer> _mount(
  WidgetTester t,
  List<Override> overrides,
) async {
  final providers = ProviderContainer(overrides: overrides);
  addTearDown(providers.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      key: UniqueKey(),
      container: providers,
      child: const StudyBuddyApp(),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  return providers;
}

Future<void> _challenge(WidgetTester t) async {
  final button = _key('island_parent_gate_btn');
  final hold = await t.startGesture(t.getCenter(button));
  await t.pump();
  await t.pump(const Duration(milliseconds: 2100));
  await hold.up();
  await t.pumpAndSettle();
  expect(_key('parent_gate_math_prompt'), findsOneWidget);
}

Future<void> _verify(WidgetTester t, {bool fromSetup = true}) async {
  await _challenge(t);
  final prompt = t.widget<Text>(_key('parent_gate_math_prompt')).data!;
  final operands = RegExp(r'\d+')
      .allMatches(prompt)
      .map((m) => int.parse(m[0]!))
      .toList();
  final answer = prompt.contains('×')
      ? operands.first * operands.last
      : operands.first ~/ operands.last;
  for (final digit in '$answer'.split('')) {
    await _tap(t, 'parent_gate_key_$digit');
  }
  await _tap(t, 'parent_gate_math_submit_btn');
  if (!fromSetup) await _tap(t, 'parent_hub_tab_packs');
  expect(_key('grade_install_3'), findsOneWidget);
}

void main() {
  testWidgets('saved reviews remain accessible without a default grade', (
    t,
  ) async {
    setTabletViewport(t, size: const Size(1024, 528));
    final storage = createMemoryDriftBundle();
    addTearDown(storage.close);
    await seedCompletedOnboardingProfile(storage, grade: 3);
    final c = await _mount(t, [
      ...buildTestOverrides(
        storage: storage,
        voiceService: RecordingAudioVoiceService(),
      ),
      gradeLibraryProvider.overrideWithValue(
        GradeLibrary(bundle: _LocalCourses()),
      ),
    ]);
    final game = c.read(gameSessionControllerProvider).requireValue;
    final q = game.practiceQuestions.firstWhere(
      (item) => item.subject == 'math',
    );
    const now = 1700000000000;
    final review = '/homework?subject=${q.subject}&kpId=${q.kpIds.first}';
    final router = c.read(appRouterProvider);
    router.go(review);
    await t.pumpAndSettle();
    expect(find.text('准备 3 年级课程'), findsOneWidget);
    await storage.dungeons.insertMistake(
      MistakeRecord(
        profileId: game.profile!.id,
        questionId: q.questionId,
        kpId: q.kpIds.first,
        nextReviewAt: now,
        createdAt: now,
        wrongAnswerJson: '"A"',
        errorTags: const ['mistake'],
      ),
    );
    await c.read(gameSessionControllerProvider.notifier).reload();
    await t.pumpAndSettle();
    await _tap(t, 'island_dock_mistakes_btn');
    await _tap(t, 'mistake_practice_lab_${q.questionId}');
    expect(router.routerDelegate.currentConfiguration.uri.toString(), review);
    expect(find.text('准备 3 年级课程'), findsNothing);
    await _tap(t, 'fill_tile_${q.questionId}_T3');
    await _tap(t, 'fill_blank_submit_btn_${q.questionId}');
    await _tap(t, 'homework_open_material_btn');
    expect(find.text('10 颗松果装两篮'), findsOneWidget);
    await _tap(t, 'preview_back_btn');
    expect(_key('homework_diagnosis_card'), findsOneWidget);
  });

  testWidgets('a missing grade can visit a different installed library', (
    t,
  ) async {
    setTabletViewport(t, size: const Size(1024, 528));
    final storage = createMemoryDriftBundle();
    addTearDown(storage.close);
    await seedCompletedOnboardingProfile(storage, grade: 3);
    final c = await _mount(t, [
      ...buildTestOverrides(
        storage: storage,
        voiceService: RecordingAudioVoiceService(),
      ),
      gradeLibraryProvider.overrideWithValue(
        GradeLibrary(bundle: _LocalCourses()),
      ),
    ]);
    await _verify(t);
    await _tap(t, 'grade_pick_2');
    await _tap(t, 'grade_install_2');
    await _tap(t, 'parent_hub_back_btn');
    expect(find.text('准备 3 年级课程'), findsOneWidget);
    expect(_key('grade_trial_btn'), findsNothing);
    await _tap(t, 'island_switch_btn');
    final island = c
        .read(gameSessionControllerProvider)
        .requireValue
        .allIslands
        .singleWhere((i) => i.grade == 2);
    await _tap(t, 'island_option_${island.islandId}');
    expect(find.text('2 年级上册'), findsOneWidget);
    expect(_key('return_profile_grade_btn').hitTestable(), findsOneWidget);
    await _tap(t, 'return_profile_grade_btn');
    expect(find.text('准备 3 年级课程'), findsOneWidget);
  });

  for (final size in const [Size(1024, 528), Size(1280, 800)]) {
    testWidgets('grade 3 onboarding and an explicit trial at $size', (t) async {
      setTabletViewport(t, size: size);
      final storage = createMemoryDriftBundle();
      addTearDown(storage.close);
      final overrides = [
        ...buildTestOverrides(
          storage: storage,
          voiceService: RecordingAudioVoiceService(),
        ),
        gradeLibraryProvider.overrideWithValue(
          GradeLibrary(bundle: _LocalCourses()),
        ),
      ];
      final c = await _mount(t, overrides);
      await _tap(t, 'preset_nickname_星光小果');
      await _tap(t, 'onboarding_grade_3');
      expect(find.textContaining('家长'), findsWidgets);
      for (final key in [
        'onboarding_companion_cmp.mili_fox',
        'onboarding_start_adventure_btn',
        'story_continue_btn',
        'story_choice_ch_pat',
        'story_continue_btn',
        'story_continue_btn',
        'storybook_modal_continue_btn',
      ]) {
        await _tap(t, key);
      }
      expect(find.text('准备 3 年级课程'), findsOneWidget);
      expect(find.text('橡果森林岛'), findsNothing);
      expect(_key('island_dock_preview_btn'), findsNothing);
      expect(_key('island_switch_btn'), findsNothing);
      for (final key in ['island_parent_gate_btn', 'grade_trial_btn']) {
        expect(_key(key).hitTestable(), findsOneWidget);
        expect(t.getSize(_key(key)).height, greaterThanOrEqualTo(56));
      }
      await _tap(t, 'grade_trial_btn');
      expect(find.text('橡果森林岛'), findsOneWidget);
      expect(find.text('1 年级上册 · 体验中'), findsOneWidget);
      expect(find.text('回到 3 年级'), findsOneWidget);
      expect(
        c.read(gameSessionControllerProvider).requireValue.profile!.grade,
        3,
      );
      await _tap(t, 'return_profile_grade_btn');
      expect(find.text('准备 3 年级课程'), findsOneWidget);
      await _tap(t, 'grade_trial_btn');
      await _mount(t, overrides);
      expect(find.text('准备 3 年级课程'), findsOneWidget);
      expect(find.text('橡果森林岛'), findsNothing);
    });

    testWidgets(
      'old grade 3 profile, gated install, restart and removal at $size',
      (t) async {
        setTabletViewport(t, size: size);
        final storage = createMemoryDriftBundle();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage, grade: 3, stardust: 82);
        final overrides = [
          ...buildTestOverrides(
            storage: storage,
            voiceService: RecordingAudioVoiceService(),
          ),
          gradeLibraryProvider.overrideWithValue(
            GradeLibrary(bundle: _LocalCourses()),
          ),
        ];
        final c = await _mount(t, overrides);
        final router = c.read(appRouterProvider);
        for (final path in [
          '/parent?tab=packs',
          '/PrEvIeW',
          '/preview/lesson',
          '/videos',
          '/video/lesson',
          '/homework',
          '/literacy',
          '/dungeon/bridge',
        ]) {
          router.go(path);
          await t.pumpAndSettle();
          expect(find.text('准备 3 年级课程'), findsOneWidget, reason: path);
        }
        await _tap(t, 'island_parent_gate_btn');
        expect(_key('parent_gate_dialog'), findsNothing);
        await _challenge(t);
        await _tap(t, 'parent_gate_cancel_btn');
        expect(c.read(parentGateTokenProvider), isNull);
        expect(
          c
              .read(gameSessionControllerProvider)
              .requireValue
              .installedPacks
              .single
              .isBuiltin,
          isTrue,
        );
        await _verify(t);
        await _tap(t, 'grade_install_3');
        await _tap(t, 'parent_hub_back_btn');
        expect(c.read(parentGateTokenProvider), isNull);
        expect(find.text('珊瑚灯塔岛'), findsOneWidget);
        expect(find.text('3 年级上册'), findsOneWidget);
        final restarted = await _mount(t, overrides);
        expect(find.text('珊瑚灯塔岛'), findsOneWidget);
        expect(find.text('橡果森林岛'), findsNothing);
        await _verify(t, fromSetup: false);
        await _tap(t, 'parent_packs_uninstall_sh-2026-g3-voyage');
        await _tap(t, 'parent_packs_confirm_ok_btn');
        await _tap(t, 'parent_hub_back_btn');
        expect(find.text('准备 3 年级课程'), findsOneWidget);
        final profile = restarted
            .read(gameSessionControllerProvider)
            .requireValue
            .profile!;
        expect(profile.grade, 3);
        expect(profile.stardust, 82);
      },
    );
  }
}
