import 'dart:js_interop';

import '../../content_engine/content_engine.dart';
import '../../domain/sbp/sbp.dart';
import '../storage/web_local_game_store.dart';
import 'external_pack_store_contract.dart';
import 'external_pack_store_web.dart';

export 'external_pack_store_web.dart';

@JS('window.localStorage')
external _JsExternalPackStorage? get _browserLocalStorage;

extension type _JsExternalPackStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
  external void removeItem(JSString key);
}

class _BrowserExternalPackKvBackend implements KeyValueStoreBackend {
  @override
  String? read(String key) {
    try {
      return _browserLocalStorage?.getItem(key.toJS)?.toDart;
    } catch (_) {
      return null;
    }
  }

  @override
  void write(String key, String value) {
    final storage = _browserLocalStorage;
    if (storage == null) {
      throw StateError('window.localStorage is unavailable');
    }
    storage.setItem(key.toJS, value.toJS);
  }

  @override
  void remove(String key) {
    final storage = _browserLocalStorage;
    if (storage == null) throw StateError('浏览器未提供本地存储空间。');
    storage.removeItem(key.toJS);
  }
}

/// Web platform factory creating the default in-memory `.sbp` inbox gateway.
SbpFileGateway createDefaultSbpFileGateway({
  String? customInboxPath,
}) {
  return InMemorySbpFileGateway(
    namespace: customInboxPath ?? 'memory://study_buddy/sbp_inbox',
  );
}

/// Web platform factory creating [ExternalPackStoreWeb] backed by browser
/// `window.localStorage` under `study_buddy_external_packs_v1`.
ExternalPackStore createExternalPackStore({
  SbpFileGateway? fileGateway,
  String? installedPacksRootPath,
  KeyValueStoreBackend? webKvBackend,
  SbpArchiveCodec? codec,
  PackParser? parser,
}) {
  return ExternalPackStoreWeb(
    kvBackend: webKvBackend ?? _BrowserExternalPackKvBackend(),
    fileGateway: fileGateway ?? createDefaultSbpFileGateway(),
    codec: codec,
    parser: parser,
  );
}
