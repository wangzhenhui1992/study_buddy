import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/audio/map_music.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/providers/providers.dart';

import '../data/fake_map_music_driver.dart';

Map<String, String>? _cachedStarterFiles;

/// Loads the real synced starter pack JSON files from `app/assets/packs/sh-2026-g1s1-starter`
/// into a fresh [MemoryPackAssetSource], avoiding Flutter's global `rootBundle`
/// cross-zone `CachingAssetBundle` leak across sequential `testWidgets` runs.
MemoryPackAssetSource createSyncedStarterPackSource() {
  _cachedStarterFiles ??= _readStarterPackFiles();
  return MemoryPackAssetSource(_cachedStarterFiles!);
}

Map<String, String> _readStarterPackFiles() {
  final rootDir = Directory('assets/packs/sh-2026-g1s1-starter');
  expect(
    rootDir.existsSync(),
    isTrue,
    reason: 'Synced starter pack must exist at app/assets/packs/sh-2026-g1s1-starter',
  );
  final files = <String, String>{};
  for (final entity in rootDir.listSync(recursive: true).whereType<File>()) {
    final relative = entity.path
        .substring(rootDir.path.length + 1)
        .replaceAll(r'\', '/');
    files[relative] = entity.readAsStringSync();
  }
  return Map<String, String>.unmodifiable(files);
}

/// Configures the test viewport to an exact landscape tablet size in logical dp.
void setTabletViewport(
  WidgetTester tester, {
  Size size = const Size(1024, 600),
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Creates a real in-memory Drift SQLite [DriftGameStorageBundle] for widget tests.
DriftGameStorageBundle createMemoryDriftBundle() {
  final db = AppDatabase(NativeDatabase.memory());
  return DriftGameStorageBundle(db);
}

/// Creates a disk-backed Drift SQLite [DriftGameStorageBundle] for cold-restart
/// and real `.sbk` backup/restore tests.
DriftGameStorageBundle createDiskDriftBundle(File sqliteFile) {
  final db = AppDatabase(
    NativeDatabase(sqliteFile),
    databaseFilePath: sqliteFile.path,
  );
  return DriftGameStorageBundle(db);
}

/// Builds standard Riverpod overrides injecting real bundled starter pack,
/// controllable Drift storage, recording voice service, isolated in-memory
/// external `.sbp` store/gateway (preventing host filesystem pollution), and
/// deterministic clock.
List<Override> buildTestOverrides({
  required GameStorageBundle storage,
  required AudioVoiceService voiceService,
  PackAssetSource? packAssetSource,
  int Function()? clock,
  bool enablePacingTimer = false,
  bool waitForMusicGesture = false,
  MapMusicDriver Function() createMusicDriver = FakeMapMusicDriver.new,
  SbpFileGateway? sbpFileGateway,
  ExternalPackStore? externalPackStore,
  VideoPlaybackDriverFactory? videoPlaybackDriverFactory,
}) {
  final effectiveGateway = sbpFileGateway ?? InMemorySbpFileGateway();
  final effectiveExternalPackStore = externalPackStore ??
      ExternalPackStoreWeb(
        kvBackend: InMemoryKeyValueBackend(),
        fileGateway: effectiveGateway,
      );
  return <Override>[
    packAssetSourceProvider.overrideWithValue(
      packAssetSource ?? createSyncedStarterPackSource(),
    ),
    storageBundleProvider.overrideWith((ref) async => storage),
    audioVoiceServiceProvider.overrideWithValue(voiceService),
    mapMusicProvider.overrideWith((ref) {
      final music = MapMusic(
        ref.watch(audioDuckingControllerProvider),
        createDriver: createMusicDriver,
        waitForGesture: waitForMusicGesture,
      );
      ref.onDispose(music.dispose);
      return music;
    }),
    clockProvider.overrideWithValue(clock ?? () => 1700000000000),
    pacingPeriodicTimerEnabledProvider.overrideWithValue(enablePacingTimer),
    sbpFileGatewayProvider.overrideWithValue(effectiveGateway),
    externalPackStoreProvider.overrideWithValue(effectiveExternalPackStore),
    if (videoPlaybackDriverFactory != null)
      videoPlaybackDriverFactoryProvider
          .overrideWithValue(videoPlaybackDriverFactory),
  ];
}

/// Seeds a ready-to-play child profile + companion directly into [storage].
Future<void> seedCompletedOnboardingProfile(
  GameStorageBundle storage, {
  String nickname = '星光小果',
  int grade = 1,
  String companionId = 'cmp.mili_fox',
  int level = 1,
  int xp = 0,
  int stardust = 0,
  int bondPoints = 15,
  bool voiceAutoPlay = true,
  bool includeOpeningStoryPage = true,
  List<DungeonProgressRecord> initialDungeons = const <DungeonProgressRecord>[],
}) async {
  const nowMs = 1700000000000;
  await storage.createProfileTransaction(
    CreateProfileRequest(
      profile: ChildProfile(
        id: 'profile_primary',
        nickname: nickname,
        avatarId: 'avatar_leaf',
        grade: grade,
        semester: 's1',
        level: level,
        xp: xp,
        stardust: stardust,
        activeCompanionId: companionId,
        onboardingCompleted: true,
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
      starterCompanion: CompanionStateRecord(
        profileId: 'profile_primary',
        companionId: companionId,
        bondPoints: bondPoints,
        evolutionStage: 1,
        unlockedAt: nowMs,
        updatedAt: nowMs,
      ),
      initialSettings: ParentSettingsRecord(
        profileId: 'profile_primary',
        enabledGrades: <int>[grade],
        voiceAutoPlay: voiceAutoPlay,
        updatedAt: nowMs,
      ),
      initialDungeons: initialDungeons,
    ),
  );

  if (includeOpeningStoryPage) {
    await storage.completeStoryTransaction(
      const StoryCompletionWriteRequest(
        profileId: 'profile_primary',
        storyProgress: StoryProgressRecord(
          profileId: 'profile_primary',
          storyId: 'sty.g1s1.acorn_opening',
          storybookPageId: 'pg.g1s1.acorn_arrival',
          completed: true,
          lastChoiceIds: <String>['ch_pat'],
          completedAt: nowMs + 1000,
        ),
        markOnboardingCompleted: true,
        nowMs: nowMs + 1000,
      ),
    );
  }
}
