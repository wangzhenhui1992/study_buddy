import 'dart:io';

import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../db/app_database.dart';
import '../db/drift_repositories.dart';
import 'game_storage_bundle.dart';

/// Native IO (Android / Linux VM) storage factory returning a Drift SQLite
/// [DriftGameStorageBundle].
Future<GameStorageBundle> createGameStorageBundle({
  String? databaseFilePath,
  bool inMemory = false,
}) async {
  if (inMemory) {
    final db = AppDatabase(NativeDatabase.memory());
    return DriftGameStorageBundle(db);
  }

  final String resolvedPath;
  if (databaseFilePath != null && databaseFilePath.isNotEmpty) {
    resolvedPath = databaseFilePath;
  } else {
    final docDir = await getApplicationDocumentsDirectory();
    resolvedPath = p.join(docDir.path, 'study_buddy.sqlite');
  }

  final dbFile = File(resolvedPath);
  if (!dbFile.parent.existsSync()) {
    dbFile.parent.createSync(recursive: true);
  }
  final db = AppDatabase(
    NativeDatabase(dbFile),
    databaseFilePath: resolvedPath,
  );
  return DriftGameStorageBundle(db);
}
