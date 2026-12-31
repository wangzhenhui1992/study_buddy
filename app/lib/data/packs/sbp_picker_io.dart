import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/sbp/sbp.dart';

const _channel = MethodChannel('local.studybuddy.study_buddy/pack_picker');

/// The host streams the selected content URI into a private, bounded cache
/// file. A path to the original document is never exposed or deleted.
Future<Uint8List?> pickLocalSbp() async {
  try {
    final path = await _channel.invokeMethod<String>(
      'pickSbp',
      SbpArchiveCodec.kMaxTotalUncompressedBytes,
    );
    if (path == null) return null;
    final cache = File(path);
    try {
      return await cache.readAsBytes();
    } finally {
      if (await cache.exists()) await cache.delete();
    }
  } on MissingPluginException {
    throw const SbpPackException(
      code: SbpFailureCode.storageUnavailable,
      message: '当前设备无法打开文件选择器，请从本地目录导入。',
    );
  } on PlatformException catch (error) {
    if (error.code == 'too_large') {
      throw const SbpPackException(
        code: SbpFailureCode.archiveLimitExceeded,
        message: '内容包超过 256 MiB，请选择较小的分包。',
      );
    }
    throw const SbpPackException(
      code: SbpFailureCode.storageUnavailable,
      message: '无法读取所选文件，请选择已保存在本机的 .sbp 内容包。',
    );
  } on FileSystemException {
    throw const SbpPackException(
      code: SbpFailureCode.storageUnavailable,
      message: '本机文件读取失败，请检查剩余空间后重试。',
    );
  }
}
