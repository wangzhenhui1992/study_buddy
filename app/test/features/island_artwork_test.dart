import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/features/shared/art/art.dart';

const _library = String.fromEnvironment(
  'STUDY_BUDDY_GRADE_LIBRARY',
  defaultValue: 'assets/grade_library',
);

void main() {
  test('each installed guide and its film share the island and four views', () {
    final themes = <IslandLandscape>{};
    for (var grade = 1; grade <= 5; grade++) {
      final file = File('$_library/sh-2026-g$grade-voyage.sbp');
      final archive = const SbpArchiveCodec().decodeAndVerify(
        file.readAsBytesSync(),
      );
      Map<String, dynamic> document(String folder) =>
          jsonDecode(archive.readUtf8File('$folder/voyage.json')!)
              as Map<String, dynamic>;
      final maps = StoriesDocument.fromJson(document('stories')).islands;
      // The first grade extends the starter island.
      final landscape = maps.isEmpty
          ? IslandLandscape.forest
          : IslandLandscape.fromKey(maps.single.islandId)!;
      if (maps.isNotEmpty) {
        expect(
          IslandLandscape.fromKey(maps.single.backgroundVisual.path),
          landscape,
        );
      }
      themes.add(landscape);
      final lessons = VideosDocument.fromJson(document('videos')).videos;
      final guides = MaterialsDocument.fromJson(document('materials'))
          .materials;
      expect(guides, isNotEmpty);
      for (final guide in guides) {
        final video = lessons.singleWhere(
          (v) => v.videoId == guide.relatedVideoId,
        );
        final beats = video.scenes
            .where((s) => s.beatType != 'pause_check')
            .toList();
        expect(beats, hasLength(4));
        expect(guide.slides, hasLength(4));
        for (final (i, slide) in guide.slides.indexed) {
          final card = IslandPagePainter.fromArtKey(slide.visual!.path)!;
          final scene = IslandPagePainter.fromArtKey(
            video.mediaOutput.posterPath,
            beat: beats[i].beatType,
          )!;
          expect(
            (card.landscape, card.page, card.withHost),
            (landscape, i, false),
          );
          expect(
            (scene.landscape, scene.page, scene.withHost),
            (landscape, i, true),
          );
          expect(scene.variant, card.variant);
        }
      }
    }
    expect(themes, hasLength(5));
  });

  test(
    'same trail values stay cached, scenery and framing changes repaint',
    () {
      IslandMapBackdropPainter copy(double x) => IslandMapBackdropPainter(
        trailSegments: [(Offset(x, .5), const Offset(.7, .4))],
      );
      expect(copy(.3).shouldRepaint(copy(.3)), isFalse);
      expect(copy(.3).shouldRepaint(copy(.31)), isTrue);
      expect(copy(.3).shouldRepaint(const IslandMapBackdropPainter()), isTrue);
      const forest = IslandMapBackdropPainter();
      expect(
        forest.shouldRepaint(const IslandMapBackdropPainter(courseShelf: true)),
        isTrue,
      );
      expect(
        forest.shouldRepaint(
          const IslandMapBackdropPainter(islandKey: 'isl.g4.cloud_academy'),
        ),
        isTrue,
      );
      expect(
        forest.shouldRepaint(
          const IslandMapBackdropPainter(themeColor: Colors.amber),
        ),
        isTrue,
      );
      const key = 'assets/images/cloud_academy_math_s2_u11_0.webp';
      final page = IslandPagePainter.fromArtKey(key)!;
      expect(page.shouldRepaint(IslandPagePainter.fromArtKey(key)!), isFalse);
      expect(
        page.shouldRepaint(IslandPagePainter.fromArtKey(key, beat: 'hook')!),
        isTrue,
      );
      expect(
        IslandPagePainter.fromArtKey('assets/images/cloud_academy_boss.webp'),
        isNull,
      );
      expect(
        IslandPagePainter.fromArtKey(
          'assets/images/unknown_math_s2_u11_0.webp',
        ),
        isNull,
      );
    },
  );

  testWidgets('the exposed area beside map filters differs on both tablets', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final size in [const Size(998, 412), const Size(1246, 588)]) {
        final signatures = <String>{};
        for (final landscape in IslandLandscape.values) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          // Rasterize only the unobstructed 150x80 dp of the map header.
          canvas.translate(75 - size.width * .765, -5);
          IslandMapBackdropPainter(
            islandKey: landscape.key,
            courseShelf: true,
          ).paint(canvas, size);
          final picture = recorder.endRecording();
          final image = await picture.toImage(150, 80);
          final pixels = (await image.toByteData())!;
          final samples = [
            for (var y = 0; y < 80; y += 4)
              for (var x = 0; x < 150; x += 4)
                pixels.getUint32(4 * (y * 150 + x)),
          ];
          expect(
            samples.toSet().length,
            greaterThan(50),
            reason: landscape.key,
          );
          signatures.add(samples.join(','));
          image.dispose();
          picture.dispose();
        }
        expect(signatures, hasLength(5));
      }
    });
  });

  testWidgets(
    'ready local image always wins, absent bytes use its own island',
    (tester) async {
      const key = 'assets/images/white_sail.webp';
      const style = 'assets/images/cloud_academy_english_s1_u19_2.webp';
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      Future<void> draw(bool present) async {
        final source = MemoryPackAssetSource(
          const {},
          binaryFiles: {if (present) key: png},
        );
        await tester.pumpWidget(
          MaterialApp(
            home: PackArtworkView(
              mediaRef: const MediaRef(
                path: key,
                altText: '帆船',
                status: 'ready',
              ),
              fallbackKey: style,
              packLocation: PackLocation(
                packId: 'sh-2026-sail',
                kind: PackLocationKind.inMemoryBytes,
                rootPath: source.rootPath,
                source: 'external_sbp',
                assetSource: source,
              ),
            ),
          ),
        );
      }

      final themed = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is IslandPagePainter,
      );
      await draw(true);
      final image = find.byType(Image);
      final provider = tester.widget<Image>(image).image;
      expect(provider, isA<MemoryImage>());
      // The vector page covers the native decoder's first asynchronous
      // frame. Wait for the actual image, not a fixed number of pumps.
      await tester.runAsync(
        () => precacheImage(provider, tester.element(image)),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
      expect(themed, findsNothing);
      await draw(false);
      expect(find.byType(Image), findsNothing);
      final page =
          tester.widget<CustomPaint>(themed).painter! as IslandPagePainter;
      expect(page.landscape, IslandLandscape.academy);
      expect(page.page, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
