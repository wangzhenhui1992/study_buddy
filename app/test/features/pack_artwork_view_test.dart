import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/pack_models/common_models.dart';
import 'package:study_buddy/features/shared/art/art.dart';

/// Valid 1x1 transparent PNG bytes for testing `Image.file` and `Image.memory`.
final Uint8List _kValid1x1PngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

void main() {
  group('PackArtworkView multi-source PackLocation rendering', () {
    testWidgets('first paint shows art while an extracted file is decoding', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('pack_first_paint_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final location = PackLocation(
        packId: 'sh-2026-theater',
        kind: PackLocationKind.localDirectory,
        rootPath: dir.path,
        source: 'external_sbp',
        assetSource: DirectoryPackAssetSource(directoryPath: dir.path),
      );
      await tester.runAsync(() async {
        final image = await createTestImage(
          width: 48,
          height: 24,
          cache: false,
        );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('${dir.path}/scene.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      Widget picture() => MaterialApp(
        home: Center(
          child: PackArtworkView(
            packLocation: location,
            mediaRef: const MediaRef(
              path: 'scene.png',
              altText: '画面',
              status: 'ready',
            ),
            fallbackKey: 'storybook',
            width: 240,
            height: 120,
          ),
        ),
      );
      final fallback = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is StorybookScenePainter,
      );
      await tester.pumpWidget(picture());
      expect(fallback, findsOneWidget);
      expect(tester.getSize(fallback), const Size(240, 120));
      for (var i = 0; i < 100 && fallback.evaluate().isNotEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(fallback, findsNothing);
      final raw = find.byType(RawImage);
      expect(tester.widget<RawImage>(raw).image?.width, 48);
      expect(tester.getSize(raw), const Size(240, 120));
      await tester.pumpWidget(picture());
      expect(fallback, findsNothing);
      expect(tester.widget<RawImage>(raw).image?.width, 48);
    });

    test(
      'memory frames retain their cache key across ticks but not pack upgrades',
      () {
        PackLocation load() => PackLocation(
          packId: 'sh-2026-web',
          kind: PackLocationKind.inMemoryBytes,
          rootPath: 'memory',
          source: 'external_sbp',
          assetSource: MemoryPackAssetSource(
            const {},
            binaryFiles: {
              'first.png': _kValid1x1PngBytes,
              'next.png': _kValid1x1PngBytes,
            },
          ),
        );
        final pack = load();
        final first = resolvePackImage(
          packLocation: pack,
          relativePath: 'first.png',
        );
        expect(first, isA<MemoryImage>());
        expect(
          resolvePackImage(packLocation: pack, relativePath: 'first.png'),
          first,
        );
        expect(
          resolvePackImage(packLocation: pack, relativePath: 'next.png'),
          isNot(first),
        );
        expect(
          resolvePackImage(packLocation: load(), relativePath: 'first.png'),
          isNot(first),
        );
      },
    );

    testWidgets('updates cached art after a same-path local pack upgrade', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('pack_art_upgrade_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/bay.png');
      PackLocation loadPack() => PackLocation(
        packId: 'sh-2026-bay',
        kind: PackLocationKind.localDirectory,
        rootPath: dir.path,
        source: 'external_sbp',
        assetSource: DirectoryPackAssetSource(directoryPath: dir.path),
      );
      Future<void> install(int width) async {
        await tester.runAsync(() async {
          final image = await createTestImage(width: width, cache: false);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          file.writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      Image picture(PackLocation location) => buildPackImageWidget(
        relativePath: 'bay.png',
        packLocation: location,
        fallback: const SizedBox.shrink(),
      ) as Image;
      Future<int> displayedWidth(Image widget) async {
        await precacheTestImage(widget.image);
        await tester.pumpWidget(MaterialApp(home: widget));
        return tester.widget<RawImage>(find.byType(RawImage)).image!.width;
      }

      await install(2);
      final original = loadPack();
      final first = picture(original);
      expect(await displayedWidth(first), 2);
      expect(picture(original).image, first.image);

      await install(3);
      final updated = picture(loadPack());
      expect(await displayedWidth(updated), 3);
      expect(updated.image, isNot(first.image));
    });

    testWidgets(
      'renders Image.file for PackLocationKind.localDirectory when file exists and falls back to vector art when missing',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('artwork_io_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final imageFile = File('${tempDir.path}/assets/images/scene_ok.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(_kValid1x1PngBytes);

        final dirSource = DirectoryPackAssetSource(directoryPath: tempDir.path);
        final location = PackLocation(
          packId: 'sh-2026-g2s1-ext',
          kind: PackLocationKind.localDirectory,
          rootPath: dirSource.rootPath,
          source: 'external_sbp',
          assetSource: dirSource,
        );

        // 1) Existing file -> Image.file (FileImage)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PackArtworkView(
                mediaRef: const MediaRef(
                  path: 'assets/images/scene_ok.png',
                  altText: '外置扩展包场景图',
                  status: 'ready',
                ),
                fallbackKey: 'scene_fallback',
                packLocation: location,
                width: 120,
                height: 80,
              ),
            ),
          ),
        );
        await tester.pump();

        final imageFinder = find.byType(Image);
        expect(imageFinder, findsOneWidget);
        final imageWidget = tester.widget<Image>(imageFinder);
        expect(imageWidget.image, isA<FileImage>());
        final fileImage = imageWidget.image as FileImage;
        expect(
          fileImage.file.resolveSymbolicLinksSync(),
          imageFile.resolveSymbolicLinksSync(),
        );

        // 2) Missing file -> seamlessly falls back to storybook CustomPainter
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PackArtworkView(
                mediaRef: const MediaRef(
                  path: 'assets/images/does_not_exist.png',
                  altText: '缺失场景图',
                  status: 'ready',
                ),
                fallbackKey: 'scene_missing_fallback',
                packLocation: location,
                width: 120,
                height: 80,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(Image), findsNothing);
        expect(
          find.descendant(
            of: find.byType(PackArtworkView),
            matching: find.byType(CustomPaint),
          ),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'renders Image.memory for PackLocationKind.inMemoryBytes when bytes exist and falls back cleanly when missing',
      (tester) async {
        final memSource = MemoryPackAssetSource(
          const <String, String>{},
          binaryFiles: <String, Uint8List>{
            'assets/images/mem_poster.png': _kValid1x1PngBytes,
          },
          rootPath: 'memory://ext_pack',
        );
        final location = PackLocation(
          packId: 'sh-2026-web-ext',
          kind: PackLocationKind.inMemoryBytes,
          rootPath: memSource.rootPath,
          source: 'external_sbp',
          assetSource: memSource,
        );

        // 1) Existing in-memory bytes -> Image.memory (MemoryImage)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PackArtworkView(
                mediaRef: const MediaRef(
                  path: 'assets/images/mem_poster.png',
                  altText: '内存扩展包插画',
                  status: 'ready',
                ),
                fallbackKey: 'scene_mem',
                packLocation: location,
                width: 100,
                height: 100,
              ),
            ),
          ),
        );
        await tester.pump();

        final imageFinder = find.byType(Image);
        expect(imageFinder, findsOneWidget);
        final imageWidget = tester.widget<Image>(imageFinder);
        expect(imageWidget.image, isA<MemoryImage>());

        // 2) Missing in-memory asset -> falls back to storybook vector artwork
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PackArtworkView(
                mediaRef: const MediaRef(
                  path: 'assets/images/missing_mem.png',
                  altText: '缺失内存图',
                  status: 'ready',
                ),
                fallbackKey: 'scene_mem_missing',
                packLocation: location,
                width: 100,
                height: 100,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(Image), findsNothing);
        expect(
          find.descendant(
            of: find.byType(PackArtworkView),
            matching: find.byType(CustomPaint),
          ),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'renders Image.asset for PackLocationKind.builtinAsset and preserves legacy packRootPath behavior',
      (tester) async {
        final assetSource = FlutterPackAssetSource();
        final builtinLocation = PackLocation(
          packId: 'sh-2026-g1s1-starter',
          kind: PackLocationKind.builtinAsset,
          rootPath: assetSource.rootPath,
          source: 'builtin',
          assetSource: assetSource,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PackArtworkView(
                mediaRef: const MediaRef(
                  path: 'assets/images/sample.png',
                  altText: '内置包插画',
                  status: 'ready',
                ),
                fallbackKey: 'scene_builtin',
                packLocation: builtinLocation,
                width: 100,
                height: 100,
              ),
            ),
          ),
        );

        final imageWidget = tester.widget<Image>(find.byType(Image));
        expect(imageWidget.image, isA<AssetImage>());
        final assetImg = imageWidget.image as AssetImage;
        expect(
          assetImg.assetName,
          '$kBuiltinStarterPackRoot/assets/images/sample.png',
        );

        // Legacy packRootPath without packLocation stays backward compatible.
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: PackArtworkView(
                mediaRef: MediaRef(
                  path: 'assets/images/legacy.png',
                  altText: '旧接口插画',
                  status: 'ready',
                ),
                fallbackKey: 'scene_legacy',
                packRootPath: kBuiltinStarterPackRoot,
                width: 100,
                height: 100,
              ),
            ),
          ),
        );
        final legacyImage = tester.widget<Image>(find.byType(Image));
        expect(legacyImage.image, isA<AssetImage>());
        expect(
          (legacyImage.image as AssetImage).assetName,
          '$kBuiltinStarterPackRoot/assets/images/legacy.png',
        );
      },
    );
  });
}
