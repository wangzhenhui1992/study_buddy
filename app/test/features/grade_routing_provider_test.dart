import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

void main() {
  test(
    'missing grade stays unselected across restart and a visit is temporary',
    () async {
      final db = createMemoryDriftBundle();
      addTearDown(db.close);
      await seedCompletedOnboardingProfile(db, grade: 3);
      final overrides = buildTestOverrides(
        storage: db,
        voiceService: RecordingAudioVoiceService(),
      );
      final providers = ProviderContainer(overrides: overrides);
      addTearDown(providers.dispose);
      AppGameState game() =>
          providers.read(gameSessionControllerProvider).requireValue;
      final initial = await providers.read(
        gameSessionControllerProvider.future,
      );
      final controller = providers.read(gameSessionControllerProvider.notifier);
      final starter = initial.allIslands.single;
      expect(starter.grade, 1);
      expect(initial.pack.islandForGrade(3), isNull);
      expect(initial.hasProfileGradeIsland, isFalse);
      expect(initial.currentIsland, isNull);
      expect(initial.preferredBook, (grade: 3, semester: 's1'));
      await controller.selectIsland('missing');
      expect(game().currentIsland, isNull);
      await controller.selectIsland(starter.islandId);
      expect(game().currentIsland, starter);
      expect(game().hasProfileGradeIsland, isFalse);
      expect(game().preferredBook, (grade: 1, semester: 's1'));
      providers.read(selectedCourseBookProvider.notifier).state = (
        grade: 1,
        semester: 's1',
      );
      await controller.returnToProfileGrade();
      expect(game().currentIsland, isNull);
      expect(game().selectedIslandId, isNull);
      expect(providers.read(selectedCourseBookProvider), isNull);
      await controller.selectIsland(starter.islandId);
      providers.dispose();
      final restarted = ProviderContainer(overrides: overrides);
      addTearDown(restarted.dispose);
      final restored = await restarted.read(
        gameSessionControllerProvider.future,
      );
      expect(restored.currentIsland, isNull);
      expect(restored.preferredBook, (grade: 3, semester: 's1'));
      expect(restored.profile!.id, initial.profile!.id);
    },
  );

  test(
    'only changes to the profile grade end an unrelated island visit',
    () async {
      final db = createMemoryDriftBundle();
      addTearDown(db.close);
      await seedCompletedOnboardingProfile(db, grade: 3);
      final providers = ProviderContainer(
        overrides: buildTestOverrides(
          storage: db,
          voiceService: RecordingAudioVoiceService(),
        ),
      );
      addTearDown(providers.dispose);
      AppGameState game() =>
          providers.read(gameSessionControllerProvider).requireValue;
      final initial = await providers.read(
        gameSessionControllerProvider.future,
      );
      final controller = providers.read(gameSessionControllerProvider.notifier);
      final first = initial.allIslands.single.islandId;
      providers.read(parentGateTokenProvider.notifier).grantAccess();
      await controller.saveParentSettings(initial.settings!, semester: 's2');
      await controller.selectIsland(first);
      Future<void> install(int grade) async {
        final file = File('assets/grade_library/sh-2026-g$grade-voyage.sbp');
        await controller.importExternalSbpBytes(file.readAsBytesSync());
      }

      await install(2);
      expect(game().selectedIslandId, first);
      expect(game().hasProfileGradeIsland, isFalse);
      expect(game().currentIsland!.grade, 1);
      providers.read(selectedCourseBookProvider.notifier).state = (
        grade: 1,
        semester: 's1',
      );
      await install(3);
      expect(game().hasProfileGradeIsland, isTrue);
      expect(game().selectedIslandId, isNull);
      expect(providers.read(selectedCourseBookProvider), isNull);
      expect(game().currentIsland!.grade, 3);
      expect(game().preferredBook, (grade: 3, semester: 's2'));
      await controller.selectIsland(first);
      await controller.uninstallExternalPack('sh-2026-g2-voyage');
      expect(game().selectedIslandId, first);
      expect(game().hasProfileGradeIsland, isTrue);
      await controller.returnToProfileGrade();
      expect(game().currentIsland!.grade, 3);
      await controller.uninstallExternalPack('sh-2026-g3-voyage');
      expect(game().hasProfileGradeIsland, isFalse);
      expect(game().currentIsland, isNull);
      expect(game().preferredBook, (grade: 3, semester: 's2'));
      await install(3);
      expect(game().currentIsland!.grade, 3);
      expect(game().preferredBook, (grade: 3, semester: 's2'));
    },
  );
}
