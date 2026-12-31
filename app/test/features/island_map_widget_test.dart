import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

class _FutureModeFixturePackSource implements PackAssetSource {
  _FutureModeFixturePackSource(this._delegate);

  final PackAssetSource _delegate;

  @override
  String get rootPath => _delegate.rootPath;

  @override
  PackLocationKind get locationKind => _delegate.locationKind;

  @override
  String resolveAssetKey(String packRelativePath) =>
      _delegate.resolveAssetKey(packRelativePath);

  @override
  Future<bool> exists(String packRelativePath) =>
      _delegate.exists(packRelativePath);

  @override
  Future<bool> assetExists(String packRelativePath) =>
      _delegate.assetExists(packRelativePath);

  @override
  Future<Uint8List> readBytes(String packRelativePath) =>
      _delegate.readBytes(packRelativePath);

  @override
  Future<String> readString(String packRelativePath) async {
    final content = await _delegate.readString(packRelativePath);
    if (packRelativePath.endsWith('g1s1-starter-dungeons.json')) {
      return content.replaceFirst(
        '"kind": "bubble_sorting"',
        '"kind": "future_rhythm_stage"',
      );
    }
    return content;
  }
}

void main() {
  group('Task 5.3 - Acorn Forest Island Map, 4 Playable Nodes & Exploration Dock',
      () {
    for (final viewport in <Size>[
      const Size(1024, 600),
      const Size(1280, 800),
    ]) {
      testWidgets(
        'renders all 4 map nodes and 4 bottom >=56dp dock entries (with dynamic mistake badge) with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          setTabletViewport(tester, size: viewport);
          final storage = createMemoryDriftBundle();
          final voice = RecordingAudioVoiceService();
          addTearDown(storage.close);

          await seedCompletedOnboardingProfile(
            storage,
            nickname: '果果',
            stardust: 25,
          );
          await storage.dungeons.upsertMistakeOnWrong(
            const MistakeRecord(
              profileId: 'profile_primary',
              questionId: 'q.g1s1.math.u01_kp01_001',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              wrongAnswerJson: '["T3"]',
              errorTags: <String>['counting_off_by_one'],
              srsStage: 0,
              nextReviewAt: 1700086400000,
              createdAt: 1700000000000,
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

          // Top HUD bar & island title rendered from pack
          expect(find.text('果果'), findsOneWidget);
          expect(find.text('星尘 25'), findsOneWidget);
          expect(find.text('橡果森林岛'), findsOneWidget);

          // All 4 declarative map nodes rendered from g1s1-starter-dungeons.json
          const nodeIds = <String>[
            'dng.g1s1.math.u01_forest_bridge',
            'dng.g1s1.math.u01_pinecone_boss',
            'dng.g1s1.math.u01_mistake_mist',
            'dng.g1s1.literacy.u01_green_island',
          ];
          for (final id in nodeIds) {
            final nodeFinder = find.byKey(ValueKey<String>('map_node_$id'));
            expect(nodeFinder, findsOneWidget);
            final size = tester.getSize(nodeFinder);
            expect(size.width, greaterThanOrEqualTo(56));
            expect(size.height, greaterThanOrEqualTo(56));
          }

          // All 3 open starter nodes are playable; Pinecone boss is locked behind fog
          expect(find.text('可挑战'), findsNWidgets(3));
          expect(find.text('待解锁'), findsOneWidget);
          expect(
            find.byKey(
              const ValueKey<String>(
                'map_fog_dng.g1s1.math.u01_pinecone_boss',
              ),
            ),
            findsOneWidget,
          );

          // Bottom Exploration Dock with 4 >= 56dp buttons + dynamic mistake count badge
          expect(
            find.byKey(const ValueKey<String>('island_exploration_dock')),
            findsOneWidget,
          );
          const dockKeys = <String>[
            'island_dock_preview_btn',
            'island_dock_homework_btn',
            'island_dock_mistakes_btn',
            'island_dock_literacy_btn',
          ];
          for (final key in dockKeys) {
            final btn = find.byKey(ValueKey<String>(key));
            expect(btn, findsOneWidget);
            final size = tester.getSize(btn);
            expect(size.height, greaterThanOrEqualTo(56));
          }
          expect(
            find.byKey(const ValueKey<String>('island_dock_mistakes_badge')),
            findsOneWidget,
          );
          expect(find.text('1'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'navigates through all 4 Exploration Dock entries (/preview, /homework, /mistakes, /literacy) and returns cleanly to map at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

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

        // No mistakes yet -> badge hidden
        expect(
          find.byKey(const ValueKey<String>('island_dock_mistakes_badge')),
          findsNothing,
        );

        // 1. Preview Guide Hub
        await tester.tap(
          find.byKey(const ValueKey<String>('island_dock_preview_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('预习侦察 · 绘本导学卡'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('preview_hub_back_map_btn')),
        );
        await tester.pumpAndSettle();

        // 2. Homework Lab
        await tester.tap(
          find.byKey(const ValueKey<String>('island_dock_homework_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('学伴实验室 · 作业辅导'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('homework_back_map_btn')),
        );
        await tester.pumpAndSettle();

        // 3. Mistake Station
        await tester.tap(
          find.byKey(const ValueKey<String>('island_dock_mistakes_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('错题清雾站 · SRS 智能间隔复习'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('mistake_station_back_map_btn')),
        );
        await tester.pumpAndSettle();

        // 4. Literacy Explore Island
        await tester.tap(
          find.byKey(const ValueKey<String>('island_dock_literacy_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('综合素养探索岛 · 七大成长领域'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('literacy_back_map_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);
      },
    );

    testWidgets(
      'all 4 starter pack nodes are playable once boss prereq is met (Forest Bridge pre-story, Pinecone Boss, Mist Valley, Green Island)',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(
          storage,
          initialDungeons: const <DungeonProgressRecord>[
            DungeonProgressRecord(
              profileId: 'profile_primary',
              dungeonId: 'dng.g1s1.math.u01_forest_bridge',
              bestStars: 3,
              clearCount: 1,
              unlocked: true,
              lastClearedAt: 1700000005000,
            ),
          ],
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

        // All 4 nodes unlocked & playable!
        expect(find.text('待解锁'), findsNothing);
        expect(find.text('新玩法预告'), findsNothing);

        // Tap Pinecone Boss node -> enters boss battle directly!
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_pinecone_boss'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('顽皮松果大王的考场'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping locked boss shows locked notice and tapping unknown future mode node shows data-driven companion teaser with voice',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...buildTestOverrides(
                storage: storage,
                voiceService: voice,
              ),
              packAssetSourceProvider.overrideWithValue(
                _FutureModeFixturePackSource(createSyncedStarterPackSource()),
              ),
            ],
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tap locked boss node -> gentle locked notice
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_pinecone_boss'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('map_locked_dialog')),
          findsOneWidget,
        );
        expect(voice.spokenScripts, isNotEmpty);

        await tester.tap(
          find.byKey(const ValueKey<String>('map_dialog_close_btn')),
        );
        await tester.pumpAndSettle();

        // 2. Tap unregistered future game_mode node -> gentle teaser with dynamic CTA
        final spokenBeforeTeaser = voice.spokenScripts.length;
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'map_node_dng.g1s1.literacy.u01_green_island',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('map_teaser_dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('map_teaser_go_playable_btn')),
          findsOneWidget,
        );
        expect(find.text('去森林数字桥'), findsOneWidget);
        expect(voice.spokenScripts.length, greaterThan(spokenBeforeTeaser));
      },
    );
  });
}
