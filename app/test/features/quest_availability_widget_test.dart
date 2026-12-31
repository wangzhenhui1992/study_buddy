import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/quests/quests.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

Finder _key(String text) => find.byKey(ValueKey(text));

Future<void> _tap(WidgetTester t, String id) async {
  final button = _key(id);
  await t.ensureVisible(button);
  await t.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget);
  await t.tap(button);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void main() {
  const now = 1700000000000;
  late WebLocalGameStore db;
  late ProviderContainer providers;
  late GameSessionController controller;
  late RecordingAudioVoiceService voice;
  late List<String> routes;
  AppGameState game() =>
      providers.read(gameSessionControllerProvider).requireValue;

  Future<void> boot(
    WidgetTester t,
    Size size, {
    DailyQuestRecord? initialQuest,
    int grade = 1,
  }) async {
    setTabletViewport(t, size: size);
    db = WebLocalGameStore();
    await seedCompletedOnboardingProfile(db, grade: grade);
    if (initialQuest != null) {
      await db.sessions.upsertDailyQuests([initialQuest]);
    }
    voice = RecordingAudioVoiceService();
    routes = [];
    providers = ProviderContainer(
      overrides: buildTestOverrides(
        storage: db,
        voiceService: voice,
        clock: () => now,
      ),
    );
    addTearDown(providers.dispose);
    await providers.read(gameSessionControllerProvider.future);
    controller = providers.read(gameSessionControllerProvider.notifier);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: providers,
        child: MaterialApp(
          theme: buildStudyBuddyTheme(),
          home: QuestBoardScreen(onNavigateToRoute: routes.add),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  DailyQuestRecord savedQuest(String templateId) => DailyQuestRecord(
    id: 'saved',
    profileId: 'profile_primary',
    dateKey: LocalDateKeys.formatDateKey(
      DateTime.fromMillisecondsSinceEpoch(now),
    ),
    templateId: templateId,
    cadence: 'daily',
    targetCount: 3,
    progressCount: 1,
    updatedAt: now,
  );

  testWidgets('quests wait for a matching grade or an explicit visit', (
    t,
  ) async {
    await boot(t, const Size(1024, 528), grade: 3);
    final quest = game().weeklyQuests.firstWhere(
      (q) =>
          game().resolvedQuestTemplatesById[q.templateId]?.triggerScenario ==
          QuestTriggerScenarios.literacyExplore,
    );
    await _tap(t, 'quests_tab_weekly');
    expect(_key('quest_paused_${quest.id}'), findsOneWidget);
    expect(_key('quest_go_btn_${quest.id}'), findsNothing);
    expect(find.textContaining('准备好 3 年级课程'), findsWidgets);
    await controller.selectIsland(game().allIslands.single.islandId);
    await t.pumpAndSettle();
    expect(_key('quest_paused_${quest.id}'), findsNothing);
    await _tap(t, 'quest_go_btn_${quest.id}');
    expect(routes, [AppRoutes.literacy]);
  });

  testWidgets(
    'switching off literacy pauses an existing weekly goal but keeps earned rewards',
    (t) async {
      await boot(t, const Size(1024, 528));
      final quest = game().weeklyQuests.firstWhere(
        (q) =>
            game().resolvedQuestTemplatesById[q.templateId]?.triggerScenario ==
            QuestTriggerScenarios.literacyExplore,
      );
      final settings = game().settings!;
      final mathOnly = settings.copyWith(enabledSubjects: ['math']);
      final partial = quest.copyWith(progressCount: 1);
      await db.sessions.upsertDailyQuests([partial]);
      providers.read(parentGateTokenProvider.notifier).grantAccess();
      await controller.saveParentSettings(mathOnly);
      await _tap(t, 'quests_tab_weekly');
      expect(_key('quest_paused_${quest.id}'), findsOneWidget);
      expect(_key('quest_go_btn_${quest.id}'), findsNothing);
      expect(find.textContaining('综合素养已暂停'), findsOneWidget);
      await _tap(t, 'quest_voice_${quest.id}');
      expect(voice.spokenScripts.last.text, contains('综合素养已暂停'));
      expect(game().weeklyQuests, contains(partial));

      await controller.saveParentSettings(settings);
      await t.pumpAndSettle();
      expect(_key('quest_paused_${quest.id}'), findsNothing);
      expect(game().weeklyQuests, contains(partial));
      await _tap(t, 'quest_go_btn_${quest.id}');
      expect(routes, [AppRoutes.literacy]);

      await db.sessions.upsertDailyQuests([
        quest.copyWith(progressCount: quest.targetCount),
      ]);
      await controller.saveParentSettings(mathOnly);
      await t.pumpAndSettle();
      final before = game().profile!.stardust;
      final reward =
          game().resolvedQuestTemplatesById[quest.templateId]!.stardustReward;
      await _tap(t, 'quest_claim_btn_${quest.id}');
      expect(game().profile!.stardust, before + reward);
      expect(_key('quest_claimed_badge_${quest.id}'), findsOneWidget);
      expect(_key('quest_claim_btn_${quest.id}'), findsNothing);
    },
  );

  testWidgets(
    'review shortcut follows the actual question through pause, uninstall and reinstall',
    (t) async {
      final partial = savedQuest('qt.daily.clear_mistakes');
      await boot(t, const Size(1280, 800), initialQuest: partial);
      expect(_key('quest_paused_saved'), findsOneWidget);
      expect(_key('quest_go_btn_saved'), findsNothing);
      const library = String.fromEnvironment(
        'STUDY_BUDDY_GRADE_LIBRARY',
        defaultValue: 'assets/grade_library',
      );
      final bytes = File('$library/sh-2026-g3-voyage.sbp').readAsBytesSync();
      providers.read(parentGateTokenProvider.notifier).grantAccess();
      final pack = await controller.importExternalSbpBytes(bytes);
      final question = pack.installedPack.questions.firstWhere(
        (q) => q.subject == 'math',
      );
      await db.dungeons.insertMistake(
        MistakeRecord(
          profileId: partial.profileId,
          questionId: question.questionId,
          kpId: question.kpIds.first,
          nextReviewAt: now,
          createdAt: now,
          wrongAnswerJson: '"A"',
        ),
      );
      final settings = game().settings!;
      await controller.saveParentSettings(
        settings.copyWith(enabledSubjects: ['english']),
      );
      await t.pumpAndSettle();
      expect(_key('quest_go_btn_saved'), findsNothing);
      expect(find.textContaining('学科已暂停'), findsOneWidget);
      await controller.saveParentSettings(settings);
      await t.pumpAndSettle();
      expect(_key('quest_go_btn_saved'), findsOneWidget);
      await controller.uninstallExternalPack(pack.packId);
      await t.pumpAndSettle();
      expect(_key('quest_go_btn_saved'), findsNothing);
      expect(find.textContaining('装回'), findsOneWidget);
      expect(game().dailyQuests, contains(partial));
      await controller.importExternalSbpBytes(bytes);
      await t.pumpAndSettle();
      expect(game().dailyQuests, contains(partial));
      await _tap(t, 'quest_go_btn_saved');
      expect(routes, [AppRoutes.mistakes]);
    },
  );

  testWidgets(
    'an uninstalled quest template never routes to an unrelated stage',
    (t) async {
      final partial = savedQuest('qt.uninstalled.review');
      await boot(t, const Size(1024, 600), initialQuest: partial);
      expect(game().dailyQuests, contains(partial));
      expect(_key('quest_paused_saved'), findsOneWidget);
      expect(_key('quest_go_btn_saved'), findsNothing);
      expect(find.textContaining('装回'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'a missing reward definition leaves the finished task intact for reinstall',
    (t) async {
      final completed = savedQuest('qt.uninstalled.reward')
          .copyWith(progressCount: 3);
      await boot(t, const Size(1024, 528), initialQuest: completed);
      expect(game().dailyQuests, contains(completed));
      expect(_key('quest_paused_saved'), findsOneWidget);
      expect(_key('quest_claim_btn_saved'), findsNothing);
      expect(_key('quests_claimable_header_badge'), findsNothing);
      expect(find.textContaining('任务已完成。请家长装回'), findsOneWidget);
      expect(
        await db.sessions.getDailyQuest(completed.profileId, completed.id),
        completed,
      );
      expect(t.takeException(), isNull);
    },
  );
}
