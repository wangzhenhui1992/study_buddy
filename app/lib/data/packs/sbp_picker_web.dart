import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import '../../domain/sbp/sbp.dart';

@JS('document.createElement')
external _Input _createInput(String tag);

extension type _Input(JSObject _) implements JSObject {
  external set type(String type);
  external set accept(String accept);
  external set onchange(JSFunction handler);
  external set oncancel(JSFunction handler);
  external _Files? get files;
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

/// Must be called from the tap itself so the browser retains user activation.
Future<Uint8List?> pickLocalSbp() async {
  final selection = Completer<_Document?>();
  final input = _createInput('input')
    ..type = 'file'
    ..accept = '.sbp';
  void finish(_Document? file) {
    if (!selection.isCompleted) selection.complete(file);
  }

  input.onchange = ((JSAny? _) => finish(input.files?.item(0))).toJS;
  input.oncancel = ((JSAny? _) => finish(null)).toJS;
  try {
    input.click();
    final file = await selection.future;
    if (file == null) return null;
    if (!file.name.toLowerCase().endsWith('.sbp')) {
      throw const SbpPackException(
        code: SbpFailureCode.invalidArchive,
        message: '请选择扩展名为 .sbp 的内容包。',
      );
    }
    if (file.size > SbpArchiveCodec.kMaxTotalUncompressedBytes) {
      throw const SbpPackException(
        code: SbpFailureCode.archiveLimitExceeded,
        message: '内容包超过 256 MiB，请选择较小的分包。',
      );
    }
    return (await file.arrayBuffer().toDart).toDart.asUint8List();
  } on SbpPackException {
    rethrow;
  } catch (_) {
    throw const SbpPackException(
      code: SbpFailureCode.storageUnavailable,
      message: '浏览器无法读取所选文件，请重新选择本地 .sbp 内容包。',
    );
  }
}
