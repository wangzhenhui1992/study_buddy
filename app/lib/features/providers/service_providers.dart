import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_ducking_controller.dart';
import '../../data/audio/audio_voice_impl.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../data/storage/storage_factory.dart';
import '../../domain/avatar/avatar_growth_calculator.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/srs/srs.dart';
import '../../domain/story/story_player_fsm.dart';

/// Clock function provider (epoch milliseconds) for deterministic tests.
final clockProvider = Provider<int Function()>(
  (ref) => () => DateTime.now().millisecondsSinceEpoch,
);

/// Asset source for loading the bundled starter content pack.
final packAssetSourceProvider = Provider<PackAssetSource>(
  (ref) => FlutterPackAssetSource(),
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

/// Shared pure-Dart BGM audio ducking controller (`1.0 <-> 0.25`, respects mute).
final audioDuckingControllerProvider = Provider<AudioDuckingController>(
  (ref) => AudioDuckingController(),
);

/// Dual-track offline voice + SFX service (`just_audio` -> `flutter_tts` -> silent fallback).
final audioVoiceServiceProvider = Provider<AudioVoiceService>((ref) {
  final service = AudioVoiceImpl(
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
