import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/domain/backup/backup_archive_codec.dart';

void main() {
  final appRoot = Directory.current;

  test('Backup metadata records this build version', () {
    final version = File('pubspec.yaml')
        .readAsLinesSync()
        .singleWhere((line) => line.startsWith('version:'))
        .split(':')
        .last
        .trim();
    expect(BackupArchiveCodec.kDefaultAppVersion, version);
  });

  Map<String, List<String>> parsePubspecDependencySections(String yaml) {
    final sections = <String, List<String>>{
      'dependencies': <String>[],
      'dev_dependencies': <String>[],
    };
    String? currentSection;
    for (final rawLine in yaml.split('\n')) {
      final line = rawLine.replaceAll('\r', '');
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }
      if (!line.startsWith(' ')) {
        if (trimmed == 'dependencies:') {
          currentSection = 'dependencies';
        } else if (trimmed == 'dev_dependencies:') {
          currentSection = 'dev_dependencies';
        } else {
          currentSection = null;
        }
        continue;
      }
      if (currentSection != null &&
          line.startsWith('  ') &&
          !line.startsWith('    ')) {
        final colonIdx = trimmed.indexOf(':');
        if (colonIdx > 0) {
          sections[currentSection]!.add(trimmed.substring(0, colonIdx).trim());
        }
      }
    }
    return sections;
  }

  test('Web boots with local engine and fonts, blocking third-party resources', () {
    final html = File('web/index.html').readAsStringSync();
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(html, contains('Content-Security-Policy'));
    expect(html, contains("connect-src 'self' blob:;"));
    expect(bootstrap, contains("canvasKitBaseUrl: new URL('canvaskit/'"));
    expect(bootstrap, contains("fontFallbackBaseUrl: new URL('assets/"));
    expect(bootstrap, isNot(contains('https://')));
    expect(pubspec, contains('family: Roboto'));
    expect(pubspec, contains('family: Noto Sans SC'));
    for (final asset in [
      'Roboto-Regular.ttf',
      'NotoSansSC-Regular.otf',
      'Roboto_LICENSE.txt',
      'Noto_LICENSE.txt',
    ]) {
      expect(File('assets/fonts/$asset').lengthSync(), greaterThan(0));
    }
  });

  List<File> listDartFiles(Directory dir) {
    if (!dir.existsSync()) {
      return const <File>[];
    }
    return dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
  }

  group('Child-safety dependency & static guard', () {
    for (final mode in ['debug', 'profile']) {
      test('Android $mode overlay cannot add network or microphone access', () {
        final overlay = File(
          '${appRoot.path}/android/app/src/$mode/AndroidManifest.xml',
        );
        for (final tag in RegExp(
          r'<uses-permission\b[^>]*>',
        ).allMatches(overlay.readAsStringSync())) {
          final permission = tag[0]!;
          if (RegExp(
            r'android\.permission\.(INTERNET|RECORD_AUDIO|ACCESS_NETWORK_STATE)',
          ).hasMatch(permission)) {
            expect(permission, contains('tools:node="remove"'));
          }
        }
      });
    }
    test('pubspec.yaml contains zero forbidden packages and stays in allowlist',
        () {
      final pubspecFile = File('${appRoot.path}/pubspec.yaml');
      expect(pubspecFile.existsSync(), isTrue);

      final sections =
          parsePubspecDependencySections(pubspecFile.readAsStringSync());
      final runtimeDeps = sections['dependencies']!;
      final devDeps = sections['dev_dependencies']!;
      final allDeps = <String>[...runtimeDeps, ...devDeps];

      const allowedRuntimeDeps = <String>{
        'flutter',
        'material_ui',
        'flutter_riverpod',
        'go_router',
        'drift',
        'sqlite3_flutter_libs',
        'path_provider',
        'path',
        'just_audio',
        'flutter_tts',
        'video_player',
        'collection',
        'archive',
        'crypto',
        'web',
      };

      const forbiddenExact = <String>{
        'http',
        'dio',
        'webview_flutter',
        'url_launcher',
        'google_mobile_ads',
        'in_app_purchase',
        'purchases_flutter',
        'connectivity_plus',
        'shared_preferences',
      };

      for (final dep in allDeps) {
        expect(
          forbiddenExact.contains(dep) || dep.startsWith('firebase_'),
          isFalse,
          reason: 'Forbidden child-safety/network/monetization dependency: $dep',
        );
      }

      for (final dep in runtimeDeps) {
        expect(
          allowedRuntimeDeps.contains(dep),
          isTrue,
          reason: 'Unexpected runtime dependency outside whitelist: $dep',
        );
      }
    });

    test(
        'lib/ contains zero external URLs, zero network video calls, and zero deprecated dart:html',
        () {
      final libDir = Directory('${appRoot.path}/lib');
      expect(libDir.existsSync(), isTrue);

      final urlPattern = RegExp(
        r'[Hh][Tt][Tt][Pp][Ss]?://|[Ww][Ww][Ww]\.',
      );
      final dartHtmlPattern = RegExp(r'''import\s+['"]dart:html['"]''');
      final networkVideoPattern = RegExp(
        r'\bVideoPlayerController\s*\.\s*(network|networkUrl)\b',
      );

      for (final file in listDartFiles(libDir)) {
        final content = file.readAsStringSync();
        expect(
          urlPattern.hasMatch(content),
          isFalse,
          reason: 'Found forbidden external URL literal in ${file.path}',
        );
        expect(
          networkVideoPattern.hasMatch(content),
          isFalse,
          reason:
              'Found forbidden online VideoPlayerController.network/networkUrl call in ${file.path}',
        );
        expect(
          dartHtmlPattern.hasMatch(content),
          isFalse,
          reason: 'Found deprecated dart:html import in ${file.path}',
        );
      }
    });

    test('lib/domain/ has zero Flutter, Drift, platform, or dart:io imports',
        () {
      final domainDir = Directory('${appRoot.path}/lib/domain');
      if (!domainDir.existsSync()) {
        return;
      }

      final forbiddenImportPattern = RegExp(
        r'''^\s*(import|export)\s+['"](package:(flutter|material_ui|drift|flutter_riverpod|go_router|just_audio|flutter_tts|video_player|path_provider|sqlite3)|dart:(io|ui|html|js_interop))''',
        multiLine: true,
      );

      for (final file in listDartFiles(domainDir)) {
        final content = file.readAsStringSync();
        expect(
          forbiddenImportPattern.hasMatch(content),
          isFalse,
          reason:
              'Domain layer file ${file.path} must remain 100% pure Dart without UI/Drift/IO imports',
        );
      }
    });

    test('lib/features/ never imports Drift or sqlite3 directly', () {
      final featuresDir = Directory('${appRoot.path}/lib/features');
      if (!featuresDir.existsSync()) {
        return;
      }

      final directDbImportPattern = RegExp(
        r'''^\s*import\s+['"]package:(drift|sqlite3)/''',
        multiLine: true,
      );

      for (final file in listDartFiles(featuresDir)) {
        final content = file.readAsStringSync();
        expect(
          directDbImportPattern.hasMatch(content),
          isFalse,
          reason:
              'Features file ${file.path} must not import Drift/SQLite directly',
        );
      }
    });

    test(
        'Android main manifest enforces sensorLandscape, zero active network/audio permissions, and strips ACCESS_NETWORK_STATE',
        () {
      final manifestFile =
          File('${appRoot.path}/android/app/src/main/AndroidManifest.xml');
      expect(manifestFile.existsSync(), isTrue);

      final content = manifestFile.readAsStringSync();
      expect(content, contains('android:screenOrientation="sensorLandscape"'));
      expect(
        content,
        contains('xmlns:tools="http://schemas.android.com/tools"'),
      );
      expect(content, isNot(contains('android.permission.INTERNET')));
      expect(content, isNot(contains('android.permission.RECORD_AUDIO')));

      final permissionTagPattern = RegExp(
        r'<uses-permission\b[^>]*>',
        dotAll: true,
      );
      final permissionTags = permissionTagPattern
          .allMatches(content)
          .map((match) => match.group(0)!)
          .toList();

      final networkStateTags = permissionTags
          .where((tag) => tag.contains('android.permission.ACCESS_NETWORK_STATE'))
          .toList();
      expect(
        networkStateTags,
        isNotEmpty,
        reason:
            'Main manifest must explicitly strip transitive ACCESS_NETWORK_STATE via tools:node="remove"',
      );

      final toolsRemovePattern = RegExp(r'''tools:node\s*=\s*["']remove["']''');
      for (final tag in networkStateTags) {
        expect(
          toolsRemovePattern.hasMatch(tag),
          isTrue,
          reason:
              'Every ACCESS_NETWORK_STATE declaration in AndroidManifest.xml must carry tools:node="remove": $tag',
        );
      }

      // Ensure no stray ACCESS_NETWORK_STATE reference exists outside validated removal tags.
      final totalOccurrences =
          'android.permission.ACCESS_NETWORK_STATE'.allMatches(content).length;
      expect(
        totalOccurrences,
        networkStateTags.length,
        reason:
            'Unexpected ACCESS_NETWORK_STATE occurrence outside <uses-permission ... tools:node="remove">',
      );
    });
  });
}
