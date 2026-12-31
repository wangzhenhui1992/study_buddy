import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/backup/backup.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

class _ObservingRepository extends PackRepository {
  _ObservingRepository() : super(assetSource: createSyncedStarterPackSource());

  void Function()? onReload;

  @override
  Future<LoadedContentPack> loadBuiltinPack({bool forceReload = false}) {
    onReload?.call();
    return super.loadBuiltinPack(forceReload: forceReload);
  }
}

void main() {
  for (final sqlite in [true, false]) {
    test(
      'Restore in ${sqlite ? 'SQLite' : 'Web'} rejects a changed parent and discards only stale pacing writes',
      () async {
        final dir = Directory.systemTemp.createTempSync('sbk_pacing_');
        addTearDown(() => dir.deleteSync(recursive: true));
        GameStorageBundle open(String name) => sqlite
            ? createDiskDriftBundle(File('${dir.path}/$name.sqlite'))
            : WebLocalGameStore();
        final source = open('source');
        addTearDown(source.close);
        await seedCompletedOnboardingProfile(source, nickname: '恢复进度');
        final live = open('target');
        await seedCompletedOnboardingProfile(live, nickname: '先前档案');
        final repository = _ObservingRepository();
        final app = ProviderContainer(
          overrides: [
            ...buildTestOverrides(
              storage: live,
              voiceService: RecordingAudioVoiceService(),
            ),
            packRepositoryProvider.overrideWithValue(repository),
          ],
        );
        addTearDown(() async {
          final reopened = app.read(reopenedStorageBundleProvider);
          app.dispose();
          await (reopened ?? live).close();
        });
        final initial = await app.read(gameSessionControllerProvider.future);
        final controller = app.read(gameSessionControllerProvider.notifier);
        final gate = app.read(parentGateTokenProvider.notifier);
        final pacing = app.read(pacingNotifierProvider.notifier);
        final audio = app.read(audioDuckingControllerProvider);
        pacing.tick(elapsedSeconds: 12);
        final row = app.read(pacingNotifierProvider)!.toPersistenceRecord();
        final settings = initial.settings!.copyWith(bgmEnabled: false);
        await source.profiles.saveParentSettings(settings);
        await source.streakPacing.saveDailyPacingState(
          row.copyWith(accumulatedSec: 1212),
        );
        final bytes = (await createBackupService(
          bundle: source,
        ).exportBackupBytes()).bytes;
        Future<void> checkState(
          String name,
          int seconds,
          bool bgmEnabled,
        ) async {
          final game = app.read(gameSessionControllerProvider).requireValue;
          final db = await app.read(activeStorageBundleProvider.future);
          final stored = await db.streakPacing.getDailyPacingState(
            row.profileId,
            row.dateKey,
          );
          expect((await db.profiles.getPrimaryProfile())!.nickname, name);
          expect(game.profile!.nickname, name);
          expect(stored?.accumulatedSec, seconds);
          expect(game.todayPacingState?.accumulatedSec, seconds);
          expect(app.read(pacingNotifierProvider)?.accumulatedSec, seconds);
          expect(audio.bgmEnabled, bgmEnabled);
        }

        // Re-authentication while the candidate is being read must invalidate
        // the restore. The old counters and audio settings must remain live.
        gate.grantAccess();
        repository.onReload = () {
          gate.revoke();
          gate.grantAccess();
        };
        final aborted = expectLater(
          controller.restoreBackupBytes(bytes),
          throwsA(isA<BackupException>()),
        );
        final validWrite = pacing.persistNow();
        await Future.wait([aborted, validWrite]);
        await checkState('先前档案', 12, true);

        // Both children have the same local profile ID and calendar date.
        repository.onReload = null;
        final retry = controller.restoreBackupBytes(bytes);
        final staleWrite = pacing.persistNow();
        await retry;
        await staleWrite;
        await checkState('恢复进度', 1212, false);
        pacing.tick(elapsedSeconds: 1);
        await pacing.persistNow();
        await checkState('恢复进度', 1213, false);
      },
    );
  }
}
