import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

const _pack = 'sh-2026-m4-fixture';
const _island = 'isl.g1.lantern_bay';
const _dungeon = 'dng.g1s1.math.u88_forest_bridge';
const _video = 'vid.g1s1.math.u88_add10_story';
const _question = 'q.g1s1.math.u88_kp02_001';
const _profile = 'profile_primary';

Finder _key(String id) => find.byKey(ValueKey<String>(id));

// Wait for actual disk IO without settling an animated loading indicator.
Future<void> _wait(WidgetTester t, String id) async {
  for (var i = 0; i < 120 && _key(id).evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 32));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
  }
  expect(_key(id), findsOneWidget, reason: 'Waiting for $id');
  await t.pump(const Duration(milliseconds: 420));
  expect(t.takeException(), isNull);
}

Future<void> _tap(WidgetTester t, String id) async {
  final target = _key(id);
  expect(target, findsOneWidget, reason: id);
  await t.ensureVisible(target);
  await t.pump();
  await t.tap(target);
  await t.pump();
  await t.pump(const Duration(milliseconds: 450));
  expect(t.takeException(), isNull);
}

Future<void> _openPacks(WidgetTester t) async {
  final gate = _key('island_parent_gate_btn');
  final gesture = await t.startGesture(t.getCenter(gate));
  await t.pump();
  await t.pump(const Duration(milliseconds: 2100));
  await gesture.up();
  await t.pumpAndSettle();
  final prompt = t.widget<Text>(_key('parent_gate_math_prompt')).data!;
  final operands = RegExp(r'\d+')
      .allMatches(prompt)
      .map((m) => int.parse(m[0]!))
      .toList();
  final answer = prompt.contains('×')
      ? operands.first * operands.last
      : operands.first ~/ operands.last;
  for (final digit in '$answer'.split('')) {
    await _tap(t, 'parent_gate_key_$digit');
  }
  await _tap(t, 'parent_gate_math_submit_btn');
  await _wait(t, 'parent_hub_tab_packs');
  await _tap(t, 'parent_hub_tab_packs');
  await _wait(t, 'parent_packs_scan_btn');
}

Future<Map<String, dynamic>> _progress(GameStorageBundle db) async {
  final dungeons = await db.dungeons.listDungeonProgress(_profile);
  final mastery = await db.dungeons.listKpMastery(_profile);
  final logs = await db.sessions.listSessionLogs(_profile);
  final mistakes = await db.dungeons.listMistakes(_profile);
  final profile = (await db.profiles.getProfileById(_profile))!;
  expect(
    dungeons.singleWhere((d) => d.dungeonId == _dungeon).isCleared,
    isTrue,
  );
  expect(
    mastery.any(
      (m) => m.kpId == 'sh54.g1.s1.math.u88.kp02' && m.masteryScore > 0,
    ),
    isTrue,
  );
  expect(
    logs.where(
      (s) => s.scenarioType == 'video_lesson' && s.dungeonId == _video,
    ),
    hasLength(1),
  );
  expect(logs.where((s) => s.dungeonId == _dungeon), hasLength(1));
  final watched = logs.singleWhere((log) => log.dungeonId == _video);
  expect(watched.correctCount, 0);
  expect(watched.correctRate, 0);
  expect(watched.totalCount, 1);
  expect(watched.hintsUsed, 1);
  expect(mistakes.any((m) => m.questionId == _question), isTrue);
  expect(profile.xp, greaterThan(0));
  return {
    'profile': profile.toJson(),
    'dungeons': [for (final d in dungeons) d.toJson()],
    'mastery': [for (final m in mastery) m.toJson()],
    'logs': [for (final s in logs) s.toJson()],
    'mistakes': [for (final m in mistakes) m.toJson()],
  };
}

void main() {
  testWidgets(
    'M4 | Node package → parent gate → lesson + dungeon → cold boot → uninstall with history',
    (t) async {
      setTabletViewport(t);
      final root = Directory.systemTemp.createTempSync('sb_m4_');
      addTearDown(() => root.deleteSync(recursive: true));
      final inbox = Directory('${root.path}/inbox');
      final payloads = Directory('${root.path}/installed');
      final database = File('${root.path}/progress.sqlite');
      final packaged = Process.runSync('node', [
        'test/fixtures/build_m4_pack.mjs',
        inbox.path,
      ]);
      expect(
        packaged.exitCode,
        0,
        reason: '${packaged.stdout}\n${packaged.stderr}',
      );
      final input = File('${inbox.path}/bay.sbp');
      final decoded = const SbpArchiveCodec().decodeAndVerify(
        input.readAsBytesSync(),
      );
      expect(decoded.packId, _pack);

      var now = DateTime(2026, 12, 31, 10).millisecondsSinceEpoch;
      late ProviderContainer providers;
      late GameStorageBundle db;
      var open = false;
      Future<void> boot({bool first = false}) async {
        db = createDiskDriftBundle(database);
        if (first) await seedCompletedOnboardingProfile(db);
        final gateway = LocalDirectorySbpFileGateway(
          inboxDirectoryPath: inbox.path,
        );
        providers = ProviderContainer(
          overrides: buildTestOverrides(
            storage: db,
            voiceService: RecordingAudioVoiceService(),
            clock: () => now += 100,
            sbpFileGateway: gateway,
            externalPackStore: ExternalPackStoreIo(
              installedPacksRootPath: payloads.path,
              fileGateway: gateway,
            ),
          ),
        );
        open = true;
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: providers,
            child: const StudyBuddyApp(),
          ),
        );
        await _wait(t, 'island_parent_gate_btn');
      }

      Future<void> close() async {
        if (!open) return;
        providers.dispose();
        await db.close();
        open = false;
      }

      addTearDown(close);
      AppGameState state() =>
          providers.read(gameSessionControllerProvider).requireValue;
      await boot(first: true);
      expect(_key('island_switch_btn'), findsNothing);
      await _openPacks(t);
      await _wait(t, 'parent_packs_import_entry_0');
      await _tap(t, 'parent_packs_import_entry_0');
      await _wait(t, 'parent_packs_status_banner');
      expect(state().pack.dungeonsById, contains(_dungeon));
      expect(state().isVideoCompleted(_video), isFalse);
      expect(
        File('${payloads.path}/$_pack/pack.manifest.json').existsSync(),
        isTrue,
      );

      // Alter one payload byte and rebuild the container with a valid ZIP CRC.
      // The original SHA-256 manifest must still block this attempted upgrade.
      final tampered = Archive();
      for (final entry in decoded.filesByPath.entries) {
        final bytes = Uint8List.fromList(entry.value);
        if (entry.key == 'curriculum.json') bytes[2] ^= 1;
        tampered.addFile(ArchiveFile.bytes(entry.key, bytes));
      }
      tampered.addFile(
        ArchiveFile.bytes('sbp.checksums.json', decoded.rawChecksumsBytes),
      );
      final bad = File('${inbox.path}/altered.sbp')
        ..writeAsBytesSync(ZipEncoder().encodeBytes(tampered));
      final field = _key('parent_packs_manual_path_input');
      await t.ensureVisible(field);
      await t.enterText(field, bad.path);
      await _tap(t, 'parent_packs_manual_import_btn');
      await _wait(t, 'parent_packs_error_banner');
      expect(state().pack.dungeonsById, contains(_dungeon));
      await _tap(t, 'parent_hub_back_btn');
      await _wait(t, 'island_switch_btn');
      expect(providers.read(parentGateTokenProvider), isNull);

      await _tap(t, 'island_switch_btn');
      await _tap(t, 'island_option_$_island');
      expect(_key('map_node_$_dungeon'), findsOneWidget);
      await _tap(t, 'island_dock_videos_btn');
      await _wait(t, 'video_card_$_video');
      await _tap(t, 'video_card_$_video');
      await _wait(t, 'video_next_btn');
      await _tap(t, 'video_next_btn');
      await _tap(t, 'video_next_btn');
      await _wait(t, 'video_pause_check');
      await _tap(t, 'video_hint_btn');
      await _tap(t, 'answer_opt_${_question}_A');
      expect(_key('video_pause_check'), findsOneWidget);
      await _tap(t, 'answer_opt_${_question}_B');
      await t.pump(const Duration(seconds: 1));
      await _tap(t, 'video_next_btn');
      await _wait(t, 'video_completion');
      await _tap(t, 'video_to_island_btn');
      await _wait(t, 'map_node_$_dungeon');
      await _tap(t, 'map_node_$_dungeon');
      await _wait(t, 'answer_opt_${_question}_B');
      await _tap(t, 'answer_opt_${_question}_B');
      await _tap(t, 'bridge_next_question_btn');
      await _wait(t, 'settlement_continue_btn');
      await _tap(t, 'settlement_continue_btn');
      await _wait(t, 'island_switch_btn');
      final history = await _progress(db);

      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await close();
      await boot();
      expect(state().isVideoCompleted(_video), isTrue);
      expect(state().allIslands.any((i) => i.islandId == _island), isTrue);
      expect(await _progress(db), history);
      await _tap(t, 'island_switch_btn');
      await _tap(t, 'island_option_$_island');
      await _openPacks(t);
      await _wait(t, 'parent_packs_uninstall_$_pack');
      await _tap(t, 'parent_packs_uninstall_$_pack');
      await _tap(t, 'parent_packs_confirm_ok_btn');
      await _wait(t, 'parent_packs_status_banner');
      expect(Directory('${payloads.path}/$_pack').existsSync(), isFalse);
      expect(
        (await db.profiles.listInstalledPacks()).any((p) => p.packId == _pack),
        isFalse,
      );
      await _tap(t, 'parent_hub_back_btn');
      await _wait(t, 'island_parent_gate_btn');
      expect(_key('island_switch_btn'), findsNothing);
      expect(state().pack.dungeonsById, isNot(contains(_dungeon)));
      expect(state().mistakes.any((m) => m.questionId == _question), isTrue);
      expect(
        state().activeMistakes.any((m) => m.questionId == _question),
        isFalse,
      );
      expect(
        state().offShelfMistakes.any((m) => m.questionId == _question),
        isTrue,
      );
      expect(state().playableVideos.any((v) => v.videoId == _video), isFalse);
      expect(await _progress(db), history);
      expect(t.takeException(), isNull);
    },
  );
}
