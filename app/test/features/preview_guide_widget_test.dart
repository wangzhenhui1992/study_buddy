import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/preview_guide/preview_guide.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';
import 'package:study_buddy/features/story_theater/story_theater_screen.dart';

import 'test_harness.dart';

class _FailOncePreviewStorageBundle extends DelegatingGameStorageBundle {
  _FailOncePreviewStorageBundle(super.inner);

  int attempts = 0;

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    attempts += 1;
    if (attempts == 1) {
      throw StateError('Simulated local storage hiccup during preview save');
    }
    await inner.completePreviewTransaction(
      request,
      beforeCommitHook: beforeCommitHook,
    );
  }
}

void main() {
  Widget buildRoutedTestApp({
    required GameStorageBundle storage,
    required RecordingAudioVoiceService voice,
    required String initialLocation,
    LearningMaterial? overrideMaterial,
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(
          path: '/preview',
          builder: (_, _) => const PreviewGuideHubScreen(),
        ),
        GoRoute(
          path: '/preview/:materialId',
          builder: (_, state) => PreviewGuideScreen(
            materialId: state.pathParameters['materialId'] ?? '',
            nextDungeonId: state.uri.queryParameters['nextDungeon'],
            overrideMaterial: overrideMaterial,
          ),
        ),
        GoRoute(
          path: '/dungeon/:dungeonId',
          builder: (_, state) =>
              PlaySessionScreen(dungeonId: state.pathParameters['dungeonId']!),
        ),
        GoRoute(
          path: '/story/:storyId',
          builder: (_, state) => StoryTheaterScreen(
            storyId: state.pathParameters['storyId']!,
            nextRoute: state.uri.queryParameters['next'],
          ),
        ),
        GoRoute(
          path: '/island',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('ISLAND'))),
        ),
      ],
    );

    return ProviderScope(
      overrides: buildTestOverrides(storage: storage, voiceService: voice),
      child: MaterialApp.router(
        theme: buildStudyBuddyTheme(),
        routerConfig: router,
      ),
    );
  }

  group('Task 5.1 - Preview Guide Hub & Interactive Picture-Book Screen', () {
    for (final viewport in const [Size(1024, 600), Size(1280, 800)]) {
      testWidgets('opens the theater and returns to preview at $viewport', (
        tester,
      ) async {
        setTabletViewport(tester, size: viewport);
        final storage = createMemoryDriftBundle();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);
        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: RecordingAudioVoiceService(),
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('island_dock_preview_btn')));
        await tester.pumpAndSettle();
        final videos = find.byKey(const ValueKey('preview_hub_videos_btn'));
        expect(tester.getSize(videos).height, greaterThanOrEqualTo(56));
        expect(tester.getSize(videos).width, greaterThanOrEqualTo(56));
        await tester.tap(videos);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('video_hub')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('video_hub_back_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(PreviewGuideHubScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'completes math preview (count_tap + tap_reveal + 2 quick checks), persists preview log & rewards, shows previewed badge, and jumps to Forest Bridge at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        await tester.pumpWidget(
          buildRoutedTestApp(
            storage: storage,
            voice: voice,
            initialLocation: '/preview',
          ),
        );
        await tester.pumpAndSettle();

        // Both real starter pack materials appear on hub
        expect(find.text('过桥前侦察：松果分合与合起来'), findsOneWidget);
        expect(find.text('绿色小岛：湿垃圾和可回收物怎么分？'), findsOneWidget);

        // Verify >= 56dp button size
        final openMathBtn = find.byKey(
          const ValueKey<String>(
            'preview_open_mat.g1s1.math.u01_add10_preview',
          ),
        );
        expect(tester.getSize(openMathBtn).height, greaterThanOrEqualTo(56));

        await tester.tap(openMathBtn);
        await tester.pumpAndSettle();

        // Slide 1: heading, Grade 1 pinyin shown by default, voice auto-narrated
        expect(find.text('10 颗松果装两篮'), findsOneWidget);
        expect(
          find.text('liù hé sì hé qǐ lái zhèng hǎo shì shí'),
          findsOneWidget,
        );
        expect(voice.spokenScripts, isNotEmpty);

        // Speaker button >= 56dp replays voice
        final speakerBtn = find.byKey(
          const ValueKey<String>('preview_slide_voice_btn'),
        );
        expect(tester.getSize(speakerBtn).height, greaterThanOrEqualTo(56));
        final beforeSpeakerCount = voice.spokenScripts.length;
        await tester.tap(speakerBtn);
        await tester.pumpAndSettle();
        expect(voice.spokenScripts.length, greaterThan(beforeSpeakerCount));

        // Toggle pinyin off and back on
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_pinyin_toggle_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('liù hé sì hé qǐ lái zhèng hǎo shì shí'),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_pinyin_toggle_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('liù hé sì hé qǐ lái zhèng hǎo shì shí'),
          findsOneWidget,
        );

        // Slide 1 interactive_action: count_tap
        final countBtn = find.byKey(
          const ValueKey<String>('preview_action_btn_s01'),
        );
        expect(tester.getSize(countBtn).height, greaterThanOrEqualTo(56));
        await tester.ensureVisible(countBtn);
        await tester.tap(countBtn);
        await tester.pumpAndSettle();
        expect(find.text('数得真仔细！6 和 4 合起来就是 10！'), findsOneWidget);
        expect(find.text('已数 1 / 10'), findsOneWidget);

        // Go to Slide 2: tap_reveal
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('“又来了”就是加法'), findsOneWidget);

        final revealBtn = find.byKey(
          const ValueKey<String>('preview_action_btn_s02'),
        );
        await tester.ensureVisible(revealBtn);
        await tester.tap(revealBtn);
        await tester.pumpAndSettle();
        expect(find.text('4 往后数 3 下：5、6、7！一共有 7 颗松果！'), findsOneWidget);

        // Enter Quick Check (2 questions)
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('preview_quick_check_card')),
          findsOneWidget,
        );

        // QC 1: fill_blank_tiles q.g1s1.math.u01_kp01_001 -> T4
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T4'),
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
          find.byKey(const ValueKey<String>('preview_qc_correct_banner')),
          findsOneWidget,
        );

        // Next QC
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_qc_next_btn')),
        );
        await tester.pumpAndSettle();

        // QC 2: single_choice_visual q.g1s1.math.u01_kp02_001 -> B
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_B'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_qc_next_btn')),
        );
        await tester.pumpAndSettle();

        // Completion celebration view + rewards + dynamic dungeon jump CTA
        expect(
          find.byKey(const ValueKey<String>('preview_completion_view')),
          findsOneWidget,
        );
        expect(find.text('+20 XP'), findsOneWidget);
        expect(find.text('+10 星尘'), findsOneWidget);
        expect(find.text('去挑战森林数字桥'), findsOneWidget);

        // Verify persisted SQLite state
        final profile = await storage.profiles.getPrimaryProfile();
        expect(profile?.xp, 20);
        expect(profile?.stardust, 10);
        final logs = await storage.sessions.listSessionLogs('profile_primary');
        expect(
          logs.any(
            (l) =>
                l.scenarioType == 'preview' &&
                l.dungeonId == 'mat.g1s1.math.u01_add10_preview',
          ),
          isTrue,
        );

        // Go back to hub -> verify "已侦察" badge appears
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_done_hub_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey<String>(
              'preview_done_badge_mat.g1s1.math.u01_add10_preview',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'completes literacy sorting story preview (2 slides + sorting_buckets quick check) and jumps to Green Island dungeon at 1280x800',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        await tester.pumpWidget(
          buildRoutedTestApp(
            storage: storage,
            voice: voice,
            initialLocation: '/preview/mat.g1s1.literacy.u01_sorting_story',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('棕色桶：湿垃圾（会烂掉的食物）'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('蓝色桶：可回收物（能再变新宝贝）'), findsOneWidget);

        // Enter sorting_buckets quick check
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();

        const qId = 'q.g1s1.literacy.u01_kp01_001';
        Future<void> sortItem(String itemId, String bucketId) async {
          final itemFinder = find.byKey(
            ValueKey<String>('sort_item_${qId}_$itemId'),
          );
          await tester.ensureVisible(itemFinder);
          await tester.tap(itemFinder);
          await tester.pumpAndSettle();

          final bucketFinder = find.byKey(
            ValueKey<String>('sort_bucket_${qId}_$bucketId'),
          );
          await tester.ensureVisible(bucketFinder);
          await tester.tap(bucketFinder);
          await tester.pumpAndSettle();
        }

        await sortItem('it_banana', 'wet_waste');
        await sortItem('it_bottle', 'recyclable');
        await sortItem('it_box', 'recyclable');
        await sortItem('it_apple', 'wet_waste');

        final submitSorting = find.byKey(
          const ValueKey<String>('sort_submit_btn_$qId'),
        );
        await tester.ensureVisible(submitSorting);
        await tester.tap(submitSorting);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('preview_qc_next_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('去挑战绿色家园分类大冒险'), findsOneWidget);

        // Tap dynamic jump CTA -> enters Green Island bubble sorting dungeon!
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_go_dungeon_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('绿色家园分类大冒险'), findsOneWidget);
      },
    );

    testWidgets(
      'supports listen_repeat, flip_card, drag_try interactive actions and recovers gracefully via try/catch/finally when preview save throws once',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final inner = createMemoryDriftBundle();
        final flakyStorage = _FailOncePreviewStorageBundle(inner);
        final voice = RecordingAudioVoiceService();
        addTearDown(flakyStorage.close);
        await seedCompletedOnboardingProfile(flakyStorage);

        const syntheticMaterial = LearningMaterial(
          materialId: 'mat.g1s1.math.u01_actions_fixture',
          kpIds: <String>['sh54.g1.s1.math.u01.kp01'],
          grade: 1,
          semester: 's1',
          subject: 'math',
          materialType: 'preview_guide',
          scenarios: <String>['preview'],
          title: '互动大演练导学卡',
          estimatedMinutes: 2,
          companionIntro: VoiceScript(
            text: '一起试试听音跟读、翻卡和拖拽互动吧！',
            locale: 'zh-CN',
            speed: 'slow',
            audioStatus: 'tts_only',
          ),
          slides: <MaterialSlide>[
            MaterialSlide(
              slideId: 's01',
              heading: '听音跟读卡',
              bodyText: '听一听声音并跟着读一遍！',
              voiceScript: VoiceScript(
                text: '六加四等于十！',
                locale: 'zh-CN',
                speed: 'slow',
                audioStatus: 'tts_only',
              ),
              interactiveAction: InteractiveAction(
                kind: 'listen_repeat',
                label: '点击听音跟读',
                feedbackText: '声音真清脆！',
              ),
            ),
            MaterialSlide(
              slideId: 's02',
              heading: '翻牌知识卡',
              bodyText: '点一点卡片看看背面的小秘密！',
              voiceScript: VoiceScript(
                text: '翻开知识卡吧！',
                locale: 'zh-CN',
                speed: 'slow',
                audioStatus: 'tts_only',
              ),
              interactiveAction: InteractiveAction(
                kind: 'flip_card',
                label: '翻开背面秘密',
                feedbackText: '背面秘密：凑十法让计算变飞快！',
              ),
            ),
            MaterialSlide(
              slideId: 's03',
              heading: '拖拽轻互动卡',
              bodyText: '把小星星拖进框框或者点按钮体验！',
              voiceScript: VoiceScript(
                text: '试着拖一拖或点一点吧！',
                locale: 'zh-CN',
                speed: 'slow',
                audioStatus: 'tts_only',
              ),
              interactiveAction: InteractiveAction(
                kind: 'drag_try',
                label: '放进星星盒',
                feedbackText: '星星稳稳放进去啦！',
              ),
            ),
          ],
          tags: <String>['测试夹具'],
        );

        await tester.pumpWidget(
          buildRoutedTestApp(
            storage: flakyStorage,
            voice: voice,
            initialLocation: '/preview/mat.g1s1.math.u01_actions_fixture',
            overrideMaterial: syntheticMaterial,
          ),
        );
        await tester.pumpAndSettle();

        // Slide 1: listen_repeat
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_action_btn_s01')),
        );
        await tester.pumpAndSettle();
        expect(find.text('声音真清脆！'), findsOneWidget);

        // Slide 2: flip_card
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_action_btn_s02')),
        );
        await tester.pumpAndSettle();
        expect(find.text('背面秘密：凑十法让计算变飞快！'), findsOneWidget);

        // Slide 3: drag_try
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_action_btn_s03')),
        );
        await tester.pumpAndSettle();
        expect(find.text('星星稳稳放进去啦！'), findsOneWidget);

        // Attempt 1 throws -> gentle error banner shown, button re-enabled via finally!
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('preview_complete_error_banner')),
          findsOneWidget,
        );
        expect(flakyStorage.attempts, 1);

        // Attempt 2 succeeds cleanly!
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_next_slide_btn')),
        );
        await tester.pumpAndSettle();
        expect(flakyStorage.attempts, 2);
        expect(
          find.byKey(const ValueKey<String>('preview_completion_view')),
          findsOneWidget,
        );
      },
    );
  });
}
