import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/backup/backup.dart';
import 'backup_documents_contract.dart';
import 'backup_service_contract.dart';

const _channel = MethodChannel('local.studybuddy.study_buddy/pack_picker');
const _limit = BackupArchiveCodec.kMaxTotalUncompressedBytes;

Future<T?> _transfer<T>(Future<T?> Function() run) async {
  try {
    return await run();
  } on MissingPluginException {
    throw const BackupException(
      code: BackupFailureCode.storageUnavailable,
      message: '此设备无法打开系统文件选择器，请使用应用内快速备份。',
    );
  } on PlatformException catch (error) {
    throw BackupException(
      code: BackupFailureCode.storageUnavailable,
      message: switch (error.code) {
        'too_large' => '备份文件超过 256 MiB，请选择其他备份。',
        'wrong_type' => '请选择扩展名为 .sbk 的本地备份文件。',
        'exists' => '目标文件已有内容。请另选名称，保留原有备份。',
        'busy' => '已有文件正在处理，请稍后重试。',
        _ => '无法处理备份，请选择本机文件夹并检查剩余空间。',
      },
    );
  } on FileSystemException {
    throw const BackupException(
      code: BackupFailureCode.storageUnavailable,
      message: '设备无法读写备份。请检查本机文件和可用空间。',
    );
  }
}

/// The host exposes a temporary private copy, never the original document.
Future<BackupDocument?> pickBackupDocument(bool Function() authorized) =>
    _transfer<BackupDocument>(() async {
      if (!authorized()) return null;
      final selected = await _channel.invokeMapMethod<String, String>(
        'pickSbk',
        _limit,
      );
      if (selected == null) return null;
      final cache = File(selected['path']!);
      try {
        if (!authorized()) return null;
        final name = selected['name']!;
        checkBackupDocument(name, await cache.length());
        final bytes = await cache.readAsBytes();
        return authorized() ? (name: name, bytes: bytes) : null;
      } finally {
        if (await cache.exists()) await cache.delete();
      }
    });

/// A system picker can remain open past the current parent session. Authorize
/// once before picking and again before committing the private staging file.
/// No raw document URI or persistent storage grant crosses the channel.
Future<String?> saveBackupDocument(
  BackupExportResult backup,
  bool Function() authorized,
) => _transfer<String>(() async {
  if (!authorized()) return null;
  checkBackupDocument(backup.suggestedFileName, backup.bytes.length);
  final target = await _channel.invokeMapMethod<String, String>('createSbk', {
    'name': backup.suggestedFileName,
    'limit': _limit,
  });
  if (target == null) return null;
  final cache = File(target['path']!);
  var commit = false;
  try {
    if (!authorized()) return null;
    await cache.writeAsBytes(backup.bytes, flush: true);
    commit = authorized();
  } finally {
    try {
      await _channel.invokeMethod<void>('finishSbk', {
        'path': cache.path,
        'commit': commit,
      });
    } finally {
      if (await cache.exists()) await cache.delete();
    }
  }
  return commit ? target['name'] : null;
});
