import 'dart:typed_data';

import 'backup_service_contract.dart';

typedef BackupDocument = ({String name, Uint8List bytes});
typedef PickBackupDocument = Future<BackupDocument?> Function(
  bool Function() authorized,
);
typedef SaveBackupDocument = Future<String?> Function(
  BackupExportResult backup,
  bool Function() authorized,
);
