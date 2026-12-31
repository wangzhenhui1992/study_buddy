import 'dart:convert';
import 'dart:typed_data';

import '../../domain/backup/backup.dart';
import '../../domain/repositories/repositories.dart';
import '../storage/web_local_game_store.dart';
import 'backup_service_contract.dart';

/// Pure-Dart `.sbk` backup service for [WebLocalGameStore] (JSON snapshot format).
///
/// Contains zero `dart:io` or `dart:js_interop` imports so it runs identically
/// on Flutter Web preview and in headless Dart VM unit tests.
class WebBackupService implements BackupService {
  WebBackupService({
    required this.store,
    BackupArchiveCodec? codec,
    BackupFileGateway? fileGateway,
    this.appVersion = BackupArchiveCodec.kDefaultAppVersion,
  })  : _codec = codec ?? const BackupArchiveCodec(),
        _fileGateway = fileGateway ?? InMemoryBackupFileGateway();

  final WebLocalGameStore store;
  final BackupArchiveCodec _codec;
  final BackupFileGateway _fileGateway;
  final String appVersion;

  @override
  GameStorageBundle get currentBundle => store;

  @override
  BackupStorageFormat get storageFormat => BackupStorageFormat.jsonSnapshot;

  @override
  BackupFileGateway get fileGateway => _fileGateway;

  @override
  Future<BackupExportResult> exportBackupBytes({
    DateTime? exportedAtUtc,
  }) async {
    final profile = await store.profiles.getPrimaryProfile();
    final summary = BackupProfileSummary.fromProfile(profile);
    final snapshotJson = store.exportSnapshotJson();
    final payloadBytes = Uint8List.fromList(utf8.encode(snapshotJson));

    final encoded = _codec.encodeBackup(
      payloadBytes: payloadBytes,
      format: BackupStorageFormat.jsonSnapshot,
      dbSchemaVersion: WebLocalGameStore.currentSchemaVersion,
      profileSummary: summary,
      appVersion: appVersion,
      exportedAtUtc: exportedAtUtc,
    );

    return BackupExportResult(
      bytes: encoded.bytes,
      manifest: encoded.manifest,
      suggestedFileName: encoded.suggestedFileName,
    );
  }

  @override
  Future<BackupExportResult> exportBackupToFile({
    String? destinationPath,
    DateTime? exportedAtUtc,
  }) async {
    final exported = await exportBackupBytes(exportedAtUtc: exportedAtUtc);
    final savedPath = await _fileGateway.writeBackupFile(
      fileName: exported.suggestedFileName,
      bytes: exported.bytes,
      customPath: destinationPath,
    );
    return BackupExportResult(
      bytes: exported.bytes,
      manifest: exported.manifest,
      suggestedFileName: exported.suggestedFileName,
      savedFilePath: savedPath,
    );
  }

  @override
  BackupManifest inspectBackupBytes(Uint8List bytes) {
    final verified = _codec.decodeAndVerifyBackup(
      bytes,
      expectedFormat: BackupStorageFormat.jsonSnapshot,
      maxSupportedDbSchemaVersion: WebLocalGameStore.currentSchemaVersion,
    );
    return verified.manifest;
  }

  @override
  Future<BackupRestoreResult> importBackupBytes(
    Uint8List bytes, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
    Future<void> Function(GameStorageBundle bundle)? verifyRestoredBundle,
  }) async {
    // Steps 1–3: Zip-Slip, manifest, SHA-256, and schema version validation.
    final verified = _codec.decodeAndVerifyBackup(
      bytes,
      expectedFormat: BackupStorageFormat.jsonSnapshot,
      maxSupportedDbSchemaVersion: WebLocalGameStore.currentSchemaVersion,
    );

    // Step 4: Decode UTF-8 JSON and validate payload schema before swapping state.
    late final String rawJson;
    late final Map<String, dynamic> decodedMap;
    try {
      rawJson = utf8.decode(verified.payloadBytes);
      final parsed = jsonDecode(rawJson);
      if (parsed is! Map<String, dynamic>) {
        throw const FormatException('Root JSON snapshot must be an object');
      }
      decodedMap = parsed;
    } catch (error) {
      throw BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: '备份中的 JSON 快照格式损坏，已安全取消恢复，原数据未受影响。',
        technicalDetail: '$error',
      );
    }

    final payloadVersion = decodedMap['schema_version'];
    if (payloadVersion is! int ||
        payloadVersion < 1 ||
        payloadVersion > WebLocalGameStore.currentSchemaVersion) {
      throw BackupException(
        code: BackupFailureCode.unsupportedDbSchemaVersion,
        message: '快照数据结构版本（v$payloadVersion）不兼容当前应用，原数据未受影响。',
      );
    }

    if (payloadVersion != verified.manifest.dbSchemaVersion) {
      throw const BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: '备份清单中的数据版本与快照不符。',
      );
    }

    // Steps 5–6: Reload the draft in isolation. Browser setItem is atomic,
    // including on quota errors, so a failed write needs no rollback write.
    try {
      await store.restoreFromSnapshotMap(
        decodedMap,
        beforeCommitHook: beforeReplaceHook,
        verifyDraft: () async {
          await verifyBackupProfile(store, verified.manifest);
          await afterReplaceBeforeVerifyHook?.call();
          await verifyRestoredBundle?.call(store);
        },
      );
    } on BackupException {
      rethrow;
    } on FormatException catch (error) {
      throw BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: '备份中的学习档案不完整，请选择其他备份。',
        technicalDetail: '$error',
      );
    } catch (error) {
      throw BackupException(
        code: BackupFailureCode.restoreCommitFailed,
        message: '恢复备份未完成，请检查浏览器可用空间。原有学习记录已保留。',
        technicalDetail: '$error',
        rolledBack: true,
      );
    }

    return BackupRestoreResult(
      manifest: verified.manifest,
      restoredBundle: store,
      migratedFromDbVersion: payloadVersion,
      currentDbVersion: WebLocalGameStore.currentSchemaVersion,
    );
  }

  @override
  Future<BackupRestoreResult> importBackupFromFile(
    String filePath, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
    Future<void> Function(GameStorageBundle bundle)? verifyRestoredBundle,
  }) async {
    final bytes = await _fileGateway.readBackupFile(filePath);
    return importBackupBytes(
      bytes,
      beforeReplaceHook: beforeReplaceHook,
      afterReplaceBeforeVerifyHook: afterReplaceBeforeVerifyHook,
      verifyRestoredBundle: verifyRestoredBundle,
    );
  }

  @override
  Future<List<BackupFileEntry>> listLocalBackups() =>
      _fileGateway.listBackupFiles();
}

/// Web platform factory for default [BackupFileGateway].
BackupFileGateway createDefaultBackupFileGateway({
  String? customDirectoryPath,
}) {
  return InMemoryBackupFileGateway(
    namespace: customDirectoryPath ?? 'memory://study_buddy/backups',
  );
}

/// Web platform factory creating a [WebBackupService] for [bundle].
BackupService createBackupService({
  required GameStorageBundle bundle,
  BackupFileGateway? fileGateway,
  BackupArchiveCodec? codec,
  String appVersion = BackupArchiveCodec.kDefaultAppVersion,
  Future<void> Function(GameStorageBundle newBundle)? onBundleReopened,
}) {
  if (bundle is! WebLocalGameStore) {
    throw const BackupException(
      code: BackupFailureCode.storageUnavailable,
      message: '当前 Web 预览存储不支持此备份服务类型。',
    );
  }
  return WebBackupService(
    store: bundle,
    codec: codec,
    fileGateway: fileGateway ?? createDefaultBackupFileGateway(),
    appVersion: appVersion,
  );
}
