import 'dart:async';
import 'dart:js_interop';

import '../../domain/backup/backup.dart';
import 'backup_documents_contract.dart';
import 'backup_service_contract.dart';

@JS('document.createElement')
external _Element _element(String tag);

extension type _Element(JSObject _) implements JSObject {
  external set type(String type);
  external set accept(String accept);
  external set onchange(JSFunction? handler);
  external set oncancel(JSFunction? handler);
  external _Files? get files;
  external set href(String href);
  external set download(String download);
  external void click();
}

extension type _Files(JSObject _) implements JSObject {
  external _Document? item(int index);
}

extension type _Document(JSObject _) implements JSObject {
  external String get name;
  external int get size;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external _Blob(JSArray<JSUint8Array> parts);
}

@JS('URL.createObjectURL')
external String _objectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _release(String objectUrl);

/// Click synchronously from the button handler to retain transient activation.
Future<BackupDocument?> pickBackupDocument(bool Function() authorized) async {
  if (!authorized()) return null;
  final selected = Completer<_Document?>();
  final input = _element('input')
    ..type = 'file'
    ..accept = '.sbk';
  void finish(_Document? file) {
    if (!selected.isCompleted) selected.complete(file);
  }

  input.onchange = ((JSAny? _) => finish(input.files?.item(0))).toJS;
  input.oncancel = ((JSAny? _) => finish(null)).toJS;
  try {
    input.click();
    final file = await selected.future;
    if (file == null || !authorized()) return null;
    checkBackupDocument(file.name, file.size);
    final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
    return authorized() ? (name: file.name, bytes: bytes) : null;
  } on BackupException {
    rethrow;
  } catch (_) {
    throw const BackupException(
      code: BackupFailureCode.storageUnavailable,
      message: '浏览器无法读取所选文件，请重新选择本地 .sbk 备份。',
    );
  } finally {
    input.onchange = null;
    input.oncancel = null;
  }
}

/// The browser controls the final filename and can still cancel a download.
Future<String?> saveBackupDocument(
  BackupExportResult backup,
  bool Function() authorized,
) async {
  if (!authorized()) return null;
  final name = backup.suggestedFileName;
  checkBackupDocument(name, backup.bytes.length);
  final url = _objectUrl(_Blob([backup.bytes.toJS].toJS));
  try {
    _element('a')
      ..href = url
      ..download = name
      ..click();
    return name;
  } catch (_) {
    throw const BackupException(
      code: BackupFailureCode.storageUnavailable,
      message: '浏览器未能开始下载。请检查本地文件下载设置后重试。',
    );
  } finally {
    // Let the browser start the local download before releasing the Blob.
    Timer.run(() => _release(url));
  }
}
