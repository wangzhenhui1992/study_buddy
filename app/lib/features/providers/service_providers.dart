import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_ducking_controller.dart';
import '../../data/audio/audio_voice_impl.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../data/audio/bundled_voice_bank.dart';
import '../../data/audio/map_music.dart';
import '../../data/backup/backup_service.dart';
import '../../data/media/media.dart';
import '../../data/packs/external_pack_store.dart';
import '../../data/packs/grade_library.dart';
import '../../data/storage/storage_factory.dart';
import '../../domain/avatar/avatar_growth_calculator.dart';
import '../../domain/backup/backup.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/economy/economy.dart';
import '../../domain/equipment/equipment.dart';
import '../../domain/pacing/pacing.dart';
import '../../domain/parent/parent.dart';
import '../../domain/quests/quests.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/sbp/sbp.dart';
import '../../domain/srs/srs.dart';
import '../../domain/story/story_player_fsm.dart';
import '../../domain/video/video.dart';

/// Clock function provider (epoch milliseconds) for deterministic tests.
final clockProvider = Provider<int Function()>(
  (ref) => () => DateTime.now().millisecondsSinceEpoch,
);

/// Controls whether [PacingGuardOverlay] runs a live 1-second periodic timer.
/// Defaults to `true` in production; widget tests override this to `false` in
/// `test_harness.dart` so `pumpAndSettle()` never hangs while tests still drive
/// exact seconds via `pacingNotifierProvider.notifier.tick(...)`.
final pacingPeriodicTimerEnabledProvider = Provider<bool>((ref) => true);

/// Asset source for loading the bundled starter content pack.
final packAssetSourceProvider = Provider<PackAssetSource>(
  (ref) => FlutterPackAssetSource(),
);

final gradeLibraryProvider = Provider<GradeLibrary>((ref) => GradeLibrary());

final gradeEditionsProvider = FutureProvider<List<GradeEdition>>(
  (ref) => ref.watch(gradeLibraryProvider).readIndex(),
);

/// Content pack repository parsing and caching all 9 starter pack JSON files.
final packRepositoryProvider = Provider<PackRepository>(
  (ref) => PackRepository(assetSource: ref.watch(packAssetSourceProvider)),
);

/// Cross-platform local storage bundle:
/// - Android / VM -> Drift SQLite (`study_buddy.sqlite`)
/// - Web preview  -> Lightweight `WebLocalGameStore` (`localStorage`)
final storageBundleProvider = FutureProvider<GameStorageBundle>((ref) async {
  final bundle = await createGameStorageBundle();
  ref.onDispose(() async {
    await bundle.close();
  });
  return bundle;
});

/// Tracks a newly reopened [GameStorageBundle] produced when `.sbk` SQLite
/// restore closes and reopens the on-disk database, keeping test overrides on
/// [storageBundleProvider] 100% compatible.
class ReopenedStorageBundleNotifier extends Notifier<GameStorageBundle?> {
  GameStorageBundle? _ownedReopenedBundle;

  @override
  GameStorageBundle? build() {
    ref.onDispose(() {
      final owned = _ownedReopenedBundle;
      _ownedReopenedBundle = null;
      if (owned != null) {
        owned.close();
      }
    });
    return null;
  }

  void setReopenedBundle(GameStorageBundle bundle) {
    _ownedReopenedBundle = bundle;
    state = bundle;
  }

  void clear() {
    _ownedReopenedBundle = null;
    state = null;
  }
}

final reopenedStorageBundleProvider =
    NotifierProvider<ReopenedStorageBundleNotifier, GameStorageBundle?>(
  ReopenedStorageBundleNotifier.new,
);

/// Resolves the currently active [GameStorageBundle] (preferring a reopened
/// post-restore bundle if `.sbk` restore occurred during this session).
final activeStorageBundleProvider = FutureProvider<GameStorageBundle>((ref) async {
  final reopened = ref.watch(reopenedStorageBundleProvider);
  if (reopened != null) {
    return reopened;
  }
  return ref.watch(storageBundleProvider.future);
});

/// Shared pure-Dart BGM audio ducking controller (`1.0 <-> 0.25`, respects mute).
final audioDuckingControllerProvider = Provider<AudioDuckingController>(
  (ref) => AudioDuckingController(),
);

final mapMusicProvider = Provider<MapMusic>((ref) {
  final music = MapMusic(ref.watch(audioDuckingControllerProvider));
  ref.onDispose(music.dispose);
  return music;
});

/// One lazily loaded bank across the starter course and all grade libraries.
final audioVoiceServiceProvider = Provider<AudioVoiceService>((ref) {
  final service = AudioVoiceImpl(
    lookupReading: BundledVoiceBank().lookup,
    duckingController: ref.watch(audioDuckingControllerProvider),
  );
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

/// Pure-Dart domain calculators & FSMs.
final avatarGrowthCalculatorProvider = Provider<AvatarGrowthCalculator>(
  (ref) => const AvatarGrowthCalculator(),
);

final storyPlayerFsmProvider = Provider<StoryPlayerFsm>(
  (ref) => const StoryPlayerFsm(),
);

final questionEvaluatorProvider = Provider<QuestionEvaluator>(
  (ref) => const QuestionEvaluator(),
);

final bossBattleFsmProvider = Provider<BossBattleFsm>(
  (ref) => const BossBattleFsm(),
);

final adaptiveDirectorProvider = Provider<AdaptiveDirector>(
  (ref) => const AdaptiveDirector(),
);

final srsSchedulerProvider = Provider<SrsScheduler>(
  (ref) => const SrsScheduler(),
);

final mistakeDungeonAssemblerProvider = Provider<MistakeDungeonAssembler>(
  (ref) => MistakeDungeonAssembler(
    scheduler: ref.watch(srsSchedulerProvider),
  ),
);

final playSessionFsmProvider = Provider<PlaySessionFsm>(
  (ref) => PlaySessionFsm(
    evaluator: ref.watch(questionEvaluatorProvider),
    bossBattleFsm: ref.watch(bossBattleFsmProvider),
    adaptiveDirector: ref.watch(adaptiveDirectorProvider),
    srsScheduler: ref.watch(srsSchedulerProvider),
  ),
);

final dungeonUnlockEvaluatorProvider = Provider<DungeonUnlockEvaluator>(
  (ref) => const DungeonUnlockEvaluator(),
);

final dungeonCapabilityCheckerProvider = Provider<DungeonCapabilityChecker>(
  (ref) => const DungeonCapabilityChecker(),
);

/// M3 RPG equipment, forge, shop, quests, streak, pacing, parent, and backup services.
final equipmentBonusCalculatorProvider = Provider<EquipmentBonusCalculator>(
  (ref) => const EquipmentBonusCalculator(),
);

final forgeEngineProvider = Provider<ForgeEngine>(
  (ref) => const ForgeEngine(),
);

final starlightShopEngineProvider = Provider<StarlightShopEngine>(
  (ref) => const StarlightShopEngine(),
);

final questBoardEngineProvider = Provider<QuestBoardEngine>(
  (ref) => QuestBoardEngine(
    growthCalculator: ref.watch(avatarGrowthCalculatorProvider),
  ),
);

final streakEngineProvider = Provider<StreakEngine>(
  (ref) => StreakEngine(
    growthCalculator: ref.watch(avatarGrowthCalculatorProvider),
  ),
);

final pacingControllerProvider = Provider<PacingController>(
  (ref) => const PacingController(),
);

final parentGateServiceProvider = Provider<ParentGateService>(
  (ref) => ParentGateService(),
);

final learningReportAggregatorProvider = Provider<LearningReportAggregator>(
  (ref) => LearningReportAggregator(
    srsScheduler: ref.watch(srsSchedulerProvider),
  ),
);

final backupArchiveCodecProvider = Provider<BackupArchiveCodec>(
  (ref) => const BackupArchiveCodec(),
);

final backupFileGatewayProvider = Provider<BackupFileGateway>(
  (ref) => createDefaultBackupFileGateway(),
);

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final bundle = await ref.watch(activeStorageBundleProvider.future);
  final codec = ref.watch(backupArchiveCodecProvider);
  final fileGateway = ref.watch(backupFileGatewayProvider);
  return createBackupService(
    bundle: bundle,
    codec: codec,
    fileGateway: fileGateway,
    onBundleReopened: (newBundle) async {
      ref
          .read(reopenedStorageBundleProvider.notifier)
          .setReopenedBundle(newBundle);
    },
  );
});

/// Factory signature producing an offline-only [VideoPlaybackDriver] per
/// micro-lesson playback lifecycle (override in tests with [FakeVideoPlaybackDriver]).
typedef VideoPlaybackDriverFactory = VideoPlaybackDriver Function();

/// M4 offline micro-lesson video parser, FSM, and testable playback driver factory.
final webVttParserProvider = Provider<WebVttParser>(
  (ref) => const WebVttParser(),
);

final videoLessonSessionFsmProvider = Provider<VideoLessonSessionFsm>(
  (ref) => VideoLessonSessionFsm(
    vttParser: ref.watch(webVttParserProvider),
  ),
);

final videoPlaybackDriverFactoryProvider = Provider<VideoPlaybackDriverFactory>(
  (ref) => createVideoPlayerPlaybackDriver,
);

/// M4 offline external `.sbp` content pack codec, local inbox gateway, and store.
final sbpArchiveCodecProvider = Provider<SbpArchiveCodec>(
  (ref) => const SbpArchiveCodec(),
);

final sbpFileGatewayProvider = Provider<SbpFileGateway>(
  (ref) => createDefaultSbpFileGateway(),
);

final externalPackStoreProvider = Provider<ExternalPackStore>(
  (ref) => createExternalPackStore(
    fileGateway: ref.watch(sbpFileGatewayProvider),
    codec: ref.watch(sbpArchiveCodecProvider),
  ),
);

/// Short-lived parent authorization token granted after passing Parent Gate
/// (4-digit PIN or two-digit math challenge), consumed by the `/parent` router
/// guard and parent-only pacing overrides.
class ParentGateToken {
  const ParentGateToken({
    required this.tokenId,
    required this.grantedAtMs,
    required this.expiresAtMs,
    required this.verificationMethod,
  });

  final String tokenId;
  final int grantedAtMs;
  final int expiresAtMs;
  final String verificationMethod;

  bool isValidAt(int nowMs) => nowMs >= grantedAtMs && nowMs <= expiresAtMs;
}

/// Manages one-shot and session-scoped Parent Gate authorization tokens.
class ParentGateTokenNotifier extends Notifier<ParentGateToken?> {
  static const int kDefaultSessionTtlMs = 15 * 60 * 1000;

  int _sequence = 0;
  Timer? _expiry;

  @override
  ParentGateToken? build() {
    ref.onDispose(() => _expiry?.cancel());
    return null;
  }

  bool hasValidToken({int? nowMs}) {
    final token = state;
    if (token == null) {
      return false;
    }
    final currentMs = nowMs ?? ref.read(clockProvider)();
    return token.isValidAt(currentMs);
  }

  ParentGateToken grantAccess({
    String verificationMethod = 'pin',
    int ttlMs = kDefaultSessionTtlMs,
  }) {
    final nowMs = ref.read(clockProvider)();
    final safeTtl = ttlMs <= 0 ? kDefaultSessionTtlMs : ttlMs;
    _sequence += 1;
    final token = ParentGateToken(
      tokenId: 'pgt_${nowMs}_$_sequence',
      grantedAtMs: nowMs,
      expiresAtMs: nowMs + safeTtl,
      verificationMethod: verificationMethod,
    );
    _expiry?.cancel();
    _expiry = Timer(Duration(milliseconds: safeTtl), revoke);
    state = token;
    return token;
  }

  /// Validates and immediately revokes the token for one-shot parent actions
  /// (such as eye-rest skip or +15m daily extension).
  bool consumeOneShotToken({int? nowMs}) {
    final valid = hasValidToken(nowMs: nowMs);
    revoke();
    return valid;
  }

  void revoke() {
    _expiry?.cancel();
    _expiry = null;
    state = null;
  }
}

final parentGateTokenProvider =
    NotifierProvider<ParentGateTokenNotifier, ParentGateToken?>(
  ParentGateTokenNotifier.new,
);

