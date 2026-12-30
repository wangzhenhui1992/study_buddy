import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';

import 'test_harness.dart';

void main() {
  group('Task 5.3 - 60s Opening & Branching Story Theater', () {
    testWidgets(
      'Grade 1 displays pinyin by default, speaks voice, walks 2-choose-1 branch with >=72dp buttons, unlocks storybook page, and enters island map',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        // Create profile with onboarding_completed = false so boot guard enters sty.g1s1.acorn_opening
        const nowMs = 1700000000000;
        await storage.createProfileTransaction(
          const CreateProfileRequest(
            profile: ChildProfile(
              id: 'profile_primary',
              nickname: '乐乐',
              avatarId: 'avatar_leaf',
              grade: 1,
              semester: 's1',
              activeCompanionId: 'cmp.mili_fox',
              onboardingCompleted: false,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
            starterCompanion: CompanionStateRecord(
              profileId: 'profile_primary',
              companionId: 'cmp.mili_fox',
              bondPoints: 0,
              evolutionStage: 1,
              unlockedAt: nowMs,
              updatedAt: nowMs,
            ),
            initialSettings: ParentSettingsRecord(
              profileId: 'profile_primary',
              enabledGrades: <int>[1],
              updatedAt: nowMs,
            ),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Node 1 (open_01): pinyin displayed by default for Grade 1 + auto voice played
        expect(find.text('你好！橡果森林岛'), findsOneWidget);
        expect(
          find.textContaining('yī zhèn nuǎn nuǎn de fēng'),
          findsOneWidget,
        );
        expect(voice.spokenScripts.length, greaterThanOrEqualTo(1));

        // Replay speaker button >= 56dp triggers voice playback
        final speakerFinder =
            find.byKey(const ValueKey<String>('story_replay_voice_btn'));
        expect(tester.getSize(speakerFinder).height, greaterThanOrEqualTo(56));
        final countBeforeReplay = voice.spokenScripts.length;
        await tester.tap(speakerFinder);
        await tester.pumpAndSettle();
        expect(voice.spokenScripts.length, countBeforeReplay + 1);

        // Advance to branching node open_02
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();

        // Assert 2-choose-1 large choice cards >= 72dp
        final choiceWave =
            find.byKey(const ValueKey<String>('story_choice_ch_wave'));
        final choicePat =
            find.byKey(const ValueKey<String>('story_choice_ch_pat'));
        expect(choiceWave, findsOneWidget);
        expect(choicePat, findsOneWidget);
        expect(tester.getSize(choicePat).height, greaterThanOrEqualTo(72));

        // Pick gentle pat branch (+15 bond) -> open_03b with celebrate expression
        await tester.tap(choicePat);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('story_actor_cmp.mili_fox_celebrate')),
          findsOneWidget,
        );

        // Continue to ending node open_04
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('完成故事'), findsOneWidget);

        // Complete ending -> unlocks storybook page modal
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('storybook_unlocked_modal')),
          findsOneWidget,
        );
        expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
        expect(find.textContaining('初遇小狐狸米粒'), findsOneWidget);

        // Confirm modal -> navigates to Acorn Forest Island map
        await tester.tap(
          find.byKey(const ValueKey<String>('storybook_modal_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // Verify persisted story progress, companion bond (+15), reward snack, and onboardingCompleted
        final profile = await storage.profiles.getPrimaryProfile();
        expect(profile!.onboardingCompleted, isTrue);

        final mili = await storage.companionInventory
            .getCompanion('profile_primary', 'cmp.mili_fox');
        expect(mili!.bondPoints, 15);

        final storyProg = await storage.stories
            .getStoryProgress('profile_primary', 'sty.g1s1.acorn_opening');
        expect(storyProg!.completed, isTrue);
        expect(storyProg.storybookPageId, 'pg.g1s1.acorn_arrival');

        final snack = await storage.companionInventory
            .getInventoryItem('profile_primary', 'rew.pet_snack.honey_pinecone');
        expect(snack, isNotNull);
        expect(snack!.quantity, 1);
      },
    );
  });
}
