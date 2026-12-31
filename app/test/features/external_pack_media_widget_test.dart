import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/features/island_map/island_map_screen.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

const _external = 'sh-2026-bay-media';
const _question = 'q.g1s1.math.u01_bay_001';
const _material = 'mat.g1s1.math.u01_bay';
const _story = 'sty.g1s1.bay';
const _dungeon = 'dng.g1s1.math.u01_bay';
const _picture = {
  'path': 'assets/images/bay.png',
  'alt_text': '海湾',
  'status': 'ready',
};
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// The same external slide deck references both its own illustrated question
/// and a question owned by the starter pack. Resolve each by the entity ID.
Future<Uint8List> _mediaPack() async {
  final source = createSyncedStarterPackSource();
  Future<Map<String, dynamic>> read(String path) async =>
      jsonDecode(await source.readString(path)) as Map<String, dynamic>;
  final manifest = await read('pack.manifest.json');
  final files = manifest['files'] as Map<String, dynamic>;
  manifest['dependencies'] = [manifest['pack_id']];
  files['videos'] = [];
  final documents = {
    'pack.manifest.json': manifest,
    files['curriculum'] as String: await read(files['curriculum']),
    for (final section in [
      'questions',
      'materials',
      'stories',
      'dungeons',
      'gamification',
      'shop_forge',
    ])
      files[section].single as String: await read(files[section].single),
  };
  for (final doc in documents.values) {
    doc['pack_id'] = _external;
  }
  documents[files['curriculum']]!['units'] = [];
  Map<String, dynamic> doc(String section) => documents[files[section].single]!;
  final q = doc('questions')['questions'][1];
  final borrowed = q['question_id'];
  q['question_id'] = _question;
  q['prompt']['media'] = _picture;
  q['interaction']['options'][0]['media'] = _picture;
  doc('questions')['questions'] = [q];

  final card = doc('materials')['materials'][0];
  card['material_id'] = _material;
  final slide = card['slides'][0];
  slide['visual'] = _picture;
  card['slides'] = [slide];
  card['quick_check_question_ids'] = [_question, borrowed];
  doc('materials')['materials'] = [card];

  final boss = doc('dungeons')['dungeons'][1];
  boss['dungeon_id'] = _dungeon;
  boss['challenge_source']['question_ids'] = [_question];
  boss['boss_config']['boss_visual'] = _picture;
  boss['boss_config']['shield_points'] = 1;
  boss.remove('story_triggers');
  doc('dungeons')['dungeons'] = [boss];

  final story = doc('stories')['stories'][0];
  story['story_id'] = _story;
  story['trigger_type'] = 'dungeon_pre';
  story['trigger_target_id'] = _dungeon;
  final node = story['nodes'][0];
  node['background'] = _picture;
  node['is_ending'] = true;
  node.remove('next_node_id');
  story['nodes'] = [node];
  story['storybook_page']['page_id'] = 'pg.g1s1.bay';
  story['storybook_page']['visual'] = _picture;
  doc('stories')['stories'] = [story];
  doc('stories')['islands'] = [];

  final rewards = doc('gamification');
  final snack = rewards['rewards'][0];
  snack['reward_id'] = 'rew.pet_snack.bay';
  snack['visual'] = _picture;
  rewards['rewards'] = [snack];
  for (final section in ['growth_stages', 'companions', 'quest_templates']) {
    rewards[section] = [];
  }
  final forge = doc('shop_forge')['forge'];
  final recipe = forge['recipes'][0];
  recipe['recipe_id'] = 'rec.g1s1.bay';
  recipe['output']['reward_id'] = snack['reward_id'];
  forge['recipes'] = [recipe];
  final shop = doc('shop_forge')['shop'];
  final item = shop['items'][0];
  item['shop_item_id'] = 'shp.g1s1.bay';
  item['reward_id'] = snack['reward_id'];
  shop['items'] = [item];
  shop['daily_rotation_pool'] = [];

  return const SbpArchiveCodec()
      .encodeSbpFromUtf8Files(
        packId: _external,
        packVersion: manifest['version'],
        textFiles: documents.map((key, doc) => MapEntry(key, jsonEncode(doc))),
        binaryFiles: {_picture['path']!: _png},
      )
      .bytes;
}

void main() {
  testWidgets(
    'resolves external illustrations, narration and borrowed questions by owner',
    (tester) async {
      setTabletViewport(tester, size: const Size(1280, 800));
      final storage = createMemoryDriftBundle();
      addTearDown(storage.close);
      await seedCompletedOnboardingProfile(storage);
      final voice = RecordingAudioVoiceService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: buildTestOverrides(storage: storage, voiceService: voice),
          child: const StudyBuddyApp(),
        ),
      );
      await tester.pumpAndSettle();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(IslandMapScreen)),
      );
      final session = scope.read(gameSessionControllerProvider.notifier);
      final router = scope.read(appRouterProvider);
      scope.read(parentGateTokenProvider.notifier).grantAccess();
      await session.importExternalSbpBytes(await _mediaPack());
      await tester.pumpAndSettle();
      final pack = scope.read(gameSessionControllerProvider).requireValue.pack;
      expect(pack.locationForQuestion(_question)?.packId, _external);

      void expectMedia(int count, {bool narration = true}) {
        final pictures = tester
            .widgetList<Image>(find.byType(Image))
            .where((image) => image.semanticLabel == '海湾');
        expect(pictures.length, count);
        for (final image in pictures) {
          expect(image.image, isA<MemoryImage>());
          expect((image.image as MemoryImage).bytes, _png);
        }
        if (narration) {
          expect(voice.spokenPackLocations.last?.packId, _external);
        }
        expect(tester.takeException(), isNull);
      }

      Future<void> tap(String key) async {
        final button = find.byKey(ValueKey(key));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      router.go(AppRoutes.story(_story));
      await tester.pumpAndSettle();
      expectMedia(1);
      await tap('story_continue_btn');
      expectMedia(2);
      await tap('storybook_modal_continue_btn');
      expectMedia(3); // Boss, prompt and first choice.
      await tap('hint_ladder_trigger_btn');
      expectMedia(3);
      expect(voice.playedSfxPackLocations.last?.packId, _external);

      router.go('/preview/$_material');
      await tester.pumpAndSettle();
      expectMedia(1);
      await tap('preview_next_slide_btn');
      expectMedia(2);
      expect(voice.playedSfxPackLocations.last?.packId, _external);
      await tap('answer_opt_${_question}_B');
      expectMedia(2);
      await tap('preview_qc_next_btn');
      expect(voice.spokenPackLocations.last?.packId, pack.packId);
      await tap('preview_qc_voice_btn');
      expect(voice.spokenPackLocations.last?.packId, pack.packId);

      router.go('${AppRoutes.homework}?subject=math');
      await tester.pumpAndSettle();
      await tap('homework_q_item_$_question');
      expectMedia(2);
      await tap('homework_prompt_voice_btn');
      expectMedia(2);

      router.go(AppRoutes.treehouse);
      await tester.pumpAndSettle();
      await tap('treehouse_tab_gallery');
      await tap('treehouse_page_voice_pg.g1s1.bay');
      expectMedia(1);
      await tap('treehouse_storybook_card_pg.g1s1.bay');
      expectMedia(2);
      await tap('treehouse_dialog_voice_pg.g1s1.bay');
      expectMedia(2);
      await tester.tap(find.text('合上绘本'));
      await tester.pumpAndSettle();

      for (final (route, list) in [
        (AppRoutes.shop, 'shop_shelf_list_pet_supplies'),
        (AppRoutes.forge, 'forge_recipe_list_craft'),
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        await tester.drag(find.byKey(ValueKey(list)), const Offset(0, -900));
        await tester.pumpAndSettle();
        expectMedia(1, narration: false);
      }
    },
  );
}
