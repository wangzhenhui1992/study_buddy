import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/domain/srs/srs.dart';
import 'package:study_buddy/features/homework_lab/homework_lab.dart';
import 'package:study_buddy/features/literacy_explore/literacy_explore.dart';
import 'package:study_buddy/features/mistake_station/mistake_station.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/preview_guide/preview_guide.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

void main() {
  Widget buildTestApp({
    Key? scopeKey,
    required GameStorageBundle storage,
    required RecordingAudioVoiceService voice,
    required String initialLocation,
    int Function()? clock,
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(
          path: '/homework',
          builder: (_, state) => HomeworkLabScreen(
            initialSubject: state.uri.queryParameters['subject'],
            initialKpId: state.uri.queryParameters['kpId'],
          ),
        ),
        GoRoute(
          path: '/mistakes',
          builder: (_, _) => const MistakeStationScreen(),
        ),
        GoRoute(
          path: '/literacy',
          builder: (_, _) => const LiteracyExploreScreen(),
        ),
        GoRoute(
          path: '/preview',
          builder: (_, _) => const PreviewGuideHubScreen(),
        ),
        GoRoute(
          path: '/preview/:materialId',
          builder: (_, state) => PreviewGuideScreen(
            materialId: state.pathParameters['materialId'] ?? '',
          ),
        ),
        GoRoute(
          path: '/dungeon/:dungeonId',
          builder: (_, state) => PlaySessionScreen(
            dungeonId: state.pathParameters['dungeonId']!,
          ),
        ),
        GoRoute(
          path: '/mistake-session',
          builder: (_, _) =>
              const PlaySessionScreen(isAllMistakesStation: true),
        ),
        GoRoute(
          path: '/island',
          builder: (_, _) => const Scaffold(body: Center(child: Text('ISLAND'))),
        ),
      ],
    );

    return ProviderScope(
      key: scopeKey,
      overrides: buildTestOverrides(
        storage: storage,
        voiceService: voice,
        clock: clock,
      ),
      child: MaterialApp.router(
        theme: buildStudyBuddyTheme(),
        routerConfig: router,
      ),
    );
  }

  group('Task 5.2 - Homework Lab, Mistake Station & Literacy Explore', () {
    testWidgets(
      'Homework Lab renders all 8 questions, unlocks L1->L2->L3 hints, shows remediation_tip + guide link on wrong attempt, saves mistake to SQLite, and plays Chinese/English items at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        await tester.pumpWidget(
          buildTestApp(
            storage: storage,
            voice: voice,
            initialLocation: '/homework',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('题库 8 题'), findsOneWidget);

        // 1. Wrong answer on Q1 (q.g1s1.math.u01_kp01_001 -> T3) displays kid_feedback, remediation_tip, guide button & saves mistake!
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T3'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('homework_diagnosis_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('homework_remediation_tip')),
          findsOneWidget,
        );
        expect(
          find.text('接着数数时不把起始数字算作步数，从下一个数开始数。'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('homework_mistake_saved_badge')),
          findsOneWidget,
        );

        // Verify SQLite mistake record persisted immediately
        final activeMistakes =
            await storage.dungeons.listActiveMistakes('profile_primary');
        expect(activeMistakes.length, 1);
        expect(activeMistakes.first.questionId, 'q.g1s1.math.u01_kp01_001');
        expect(activeMistakes.first.errorTags, contains('counting_off_by_one'));

        // Recommended guide button >= 56dp navigates into PreviewGuideScreen
        final guideBtn =
            find.byKey(const ValueKey<String>('homework_open_material_btn'));
        expect(guideBtn, findsOneWidget);
        expect(tester.getSize(guideBtn).height, greaterThanOrEqualTo(56));
        await tester.ensureVisible(guideBtn);
        await tester.tap(guideBtn);
        await tester.pumpAndSettle();
        expect(find.text('10 颗松果装两篮'), findsOneWidget);

        // Return to Homework Lab
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_back_btn')),
        );
        await tester.pumpAndSettle();

        // 2. Select 3-level hint question (q.g1s1.math.u01_kp02_002) and unlock L1 -> L2 -> L3
        final stepQItem = find.byKey(
          const ValueKey<String>('homework_q_item_q.g1s1.math.u01_kp02_002'),
        );
        await tester.ensureVisible(stepQItem);
        await tester.tap(stepQItem);
        await tester.pumpAndSettle();

        final hintTrigger =
            find.byKey(const ValueKey<String>('homework_hint_trigger_btn'));
        expect(tester.getSize(hintTrigger).height, greaterThanOrEqualTo(56));

        // Unlock L1 (free)
        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_1')),
          findsOneWidget,
        );
        expect(find.textContaining('免费启发'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_2')),
          findsNothing,
        );

        // Unlock L2
        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_3')),
          findsNothing,
        );

        // Unlock L3
        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_3')),
          findsOneWidget,
        );

        // 3. Switch to English tab -> practice speak_repeat (q.g1s1.english.u01_kp01_002)
        await tester.tap(
          find.byKey(const ValueKey<String>('homework_subject_english')),
        );
        await tester.pumpAndSettle();
        final speakQItem = find.byKey(
          const ValueKey<String>('homework_q_item_q.g1s1.english.u01_kp01_002'),
        );
        await tester.ensureVisible(speakQItem);
        await tester.tap(speakQItem);
        await tester.pumpAndSettle();
        expect(find.text('Hello! I am Mimi.'), findsOneWidget);

        // 4. Switch to Chinese tab -> matching_pairs (q.g1s1.chinese.u01_kp01_001) renders cleanly
        await tester.tap(
          find.byKey(const ValueKey<String>('homework_subject_chinese')),
        );
        await tester.pumpAndSettle();
        expect(find.text('日 (rì)'), findsOneWidget);
      },
    );

    testWidgets(
      'Mistake Station renders empty celebration when zero mistakes exist, and renders stats, topErrorTags, SRS badges, and launches all-subject mistake session at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        const baseNow = 1700000000000;
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        // Part A: Zero mistakes -> warm celebration view
        await tester.pumpWidget(
          buildTestApp(
            storage: storage,
            voice: voice,
            initialLocation: '/mistakes',
            clock: () => baseNow,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('mistake_station_empty_celebration')),
          findsOneWidget,
        );
        expect(find.text('迷雾已全部清空！'), findsOneWidget);

        // Part B: Seed 1 due math mistake (stage 0), 1 pending Chinese mistake (stage 2, +3d), and 1 resolved mistake
        await storage.dungeons.upsertMistakeOnWrong(
          const MistakeRecord(
            profileId: 'profile_primary',
            questionId: 'q.g1s1.math.u01_kp01_001',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            wrongAnswerJson: '["T3"]',
            errorTags: <String>['counting_off_by_one'],
            srsStage: 0,
            nextReviewAt: baseNow - 1000,
            createdAt: baseNow - SrsScheduler.kMsPerDay,
          ),
        );
        await storage.dungeons.upsertMistakeOnWrong(
          const MistakeRecord(
            profileId: 'profile_primary',
            questionId: 'q.g1s1.chinese.u01_kp01_001',
            kpId: 'sh54.g1.s1.chinese.u01.kp01',
            wrongAnswerJson: '{"L1":"R2"}',
            errorTags: <String>['similar_char_confusion'],
            srsStage: 0,
            nextReviewAt: baseNow + 3 * SrsScheduler.kMsPerDay,
            createdAt: baseNow - 10000,
          ),
        );
        // Advance the Chinese mistake to stage 2 and add 1 resolved mistake
        final seeded = await storage.dungeons.listMistakes('profile_primary');
        final chineseRec = seeded.firstWhere(
          (m) => m.questionId == 'q.g1s1.chinese.u01_kp01_001',
        );
        await storage.dungeons.updateMistake(
          chineseRec.copyWith(
            srsStage: 2,
            nextReviewAt: baseNow + 3 * SrsScheduler.kMsPerDay,
          ),
        );
        await storage.dungeons.insertMistake(
          const MistakeRecord(
            profileId: 'profile_primary',
            questionId: 'q.g1s1.math.u01_kp02_003',
            kpId: 'sh54.g1.s1.math.u01.kp02',
            wrongAnswerJson: '"T"',
            errorTags: <String>['counting_off_by_one'],
            srsStage: 5,
            nextReviewAt: baseNow + 30 * SrsScheduler.kMsPerDay,
            resolvedAt: baseNow - 5000,
            createdAt: baseNow - 10 * SrsScheduler.kMsPerDay,
          ),
        );

        await tester.pumpWidget(
          buildTestApp(
            scopeKey: const ValueKey<String>('mistakes_part_b'),
            storage: storage,
            voice: voice,
            initialLocation: '/mistakes',
            clock: () => baseNow,
          ),
        );
        await tester.pumpAndSettle();

        // Stats verification
        expect(find.text('2 题'), findsOneWidget); // active
        expect(find.text('1 题'), findsNWidgets(2)); // due = 1, resolved = 1

        // High-frequency error tags cloud
        expect(
          find.byKey(const ValueKey<String>('mistake_top_error_tags')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('mistake_error_tag_counting_off_by_one'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('mistake_error_tag_similar_char_confusion'),
          ),
          findsOneWidget,
        );

        // SRS stage badges & next review days
        expect(find.text('SRS 第 1/5 阶'), findsOneWidget);
        expect(find.text('SRS 第 3/5 阶'), findsOneWidget);
        expect(find.text('已到期 · 立即清雾'), findsOneWidget);
        expect(find.text('3 天后到期'), findsOneWidget);

        // Both >= 56dp launch CTAs rendered dynamically
        final clearAllBtn = find.byKey(
          const ValueKey<String>('mistake_station_clear_all_btn'),
        );
        final packMistDungeonBtn = find.byKey(
          const ValueKey<String>('mistake_station_dungeon_btn'),
        );
        expect(tester.getSize(clearAllBtn).height, greaterThanOrEqualTo(56));
        expect(
          tester.getSize(packMistDungeonBtn).height,
          greaterThanOrEqualTo(56),
        );
        expect(find.text('去错题迷雾山谷'), findsOneWidget);

        // Launch all-subject mistake session -> opens PlaySessionScreen with assembled mistakes!
        await tester.tap(clearAllBtn);
        await tester.pumpAndSettle();
        expect(find.text('错题清雾站 · 全学科挑战'), findsOneWidget);
      },
    );

    testWidgets(
      'Literacy Explore Island displays all 7 literacy domains, matches pack literacy story & dungeon, and navigates cleanly at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        await tester.pumpWidget(
          buildTestApp(
            storage: storage,
            voice: voice,
            initialLocation: '/literacy',
          ),
        );
        await tester.pumpAndSettle();

        // All 7 schema literacy domain cards exist
        for (final domain in CurriculumMetadataStyle.kAllLiteracyDomains) {
          expect(
            find.byKey(ValueKey<String>('literacy_domain_${domain.domainCode}')),
            findsOneWidget,
          );
        }

        // Data-driven matched story & dungeon buttons >= 56dp
        final storyBtn = find.byKey(
          const ValueKey<String>(
            'literacy_open_material_mat.g1s1.literacy.u01_sorting_story',
          ),
        );
        final dungeonBtn = find.byKey(
          const ValueKey<String>(
            'literacy_open_dungeon_dng.g1s1.literacy.u01_green_island',
          ),
        );
        expect(storyBtn, findsOneWidget);
        expect(dungeonBtn, findsOneWidget);
        expect(tester.getSize(storyBtn).height, greaterThanOrEqualTo(56));
        expect(tester.getSize(dungeonBtn).height, greaterThanOrEqualTo(56));

        // Tap literacy story -> navigates cleanly to PreviewGuideScreen
        await tester.tap(storyBtn);
        await tester.pumpAndSettle();
        expect(find.text('棕色桶：湿垃圾（会烂掉的食物）'), findsOneWidget);
      },
    );
  });
}
