import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

class _DelayedSettings extends DelegatingGameStorageBundle {
  _DelayedSettings(super.inner);

  Future<void> Function()? onWrite;

  @override
  Future<void> saveParentConfigTransaction(
    SaveParentConfigRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return super.saveParentConfigTransaction(
      request,
      beforeCommitHook: () async {
        await onWrite?.call();
        await beforeCommitHook?.call();
      },
    );
  }
}

void main() {
  for (final web in [false, true]) {
    group(web ? 'Web parent gate' : 'SQLite parent gate', () {
      late _DelayedSettings db;
      late ProviderContainer container;
      late GameSessionController controller;
      late ParentGateTokenNotifier gate;
      late AppGameState initial;
      var now = 1700000000000;
      Future<void> save() async {
        await controller.saveParentSettings(
          initial.settings!.copyWith(enabledGrades: [4], bgmEnabled: false),
          grade: 4,
          semester: 's2',
        );
      }

      Future<void> expectUnchanged() async {
        final profile = (await db.profiles.getPrimaryProfile())!;
        final stored = (await db.profiles.getParentSettings(profile.id))!;
        final current = container
            .read(gameSessionControllerProvider)
            .requireValue;
        expect(profile.grade, 3);
        expect(profile.semester, 's1');
        expect(stored.enabledGrades, [3]);
        expect(stored.bgmEnabled, initial.settings!.bgmEnabled);
        expect(current.profile!.grade, 3);
        expect(current.settings!.enabledGrades, [3]);
      }

      setUp(() async {
        now = 1700000000000;
        db = _DelayedSettings(
          web ? WebLocalGameStore() : createMemoryDriftBundle(),
        );
        addTearDown(db.close);
        await seedCompletedOnboardingProfile(db, grade: 3);
        container = ProviderContainer(
          overrides: buildTestOverrides(
            storage: db,
            voiceService: RecordingAudioVoiceService(),
            clock: () => now,
          ),
        );
        addTearDown(container.dispose);
        initial = await container.read(gameSessionControllerProvider.future);
        controller = container.read(gameSessionControllerProvider.notifier);
        gate = container.read(parentGateTokenProvider.notifier);
      });

      test('no session means no grade or settings write', () async {
        final denied = save();
        gate.grantAccess();
        await expectLater(denied, throwsStateError);
        await expectUnchanged();
      });

      test('a fresh login cannot authorize a queued change', () async {
        gate.grantAccess();
        final started = Completer<void>();
        final release = Completer<void>();
        db.onWrite = () async {
          if (!started.isCompleted) started.complete();
          await release.future;
        };
        final pending = controller.saveParentSettings(initial.settings!);
        await started.future;
        final queued = save();
        gate.revoke();
        gate.grantAccess();
        final old = expectLater(pending, throwsStateError);
        final stale = expectLater(queued, throwsStateError);
        release.complete();
        await Future.wait([old, stale]);
        await expectUnchanged();
        db.onWrite = null;
        await save();
        expect((await db.profiles.getPrimaryProfile())!.grade, 4);
      });

      test('expiry before commit rolls back both records', () async {
        gate.grantAccess(ttlMs: 500);
        db.onWrite = () async {
          now += 501;
        };
        await expectLater(save(), throwsStateError);
        await expectUnchanged();
      });
    });
  }
}
