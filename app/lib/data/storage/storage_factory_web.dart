import 'dart:js_interop';

import 'game_storage_bundle.dart';
import 'web_local_game_store.dart';

@JS('window.localStorage')
external _JsLocalStorage? get _browserLocalStorage;

extension type _JsLocalStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
  external void removeItem(JSString key);
}

class _BrowserLocalStorageBackend implements KeyValueStoreBackend {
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
    try {
      _browserLocalStorage?.setItem(key.toJS, value.toJS);
    } catch (_) {
      // Ignore quota / restricted browser storage errors gracefully.
    }
  }

  @override
  void remove(String key) {
    try {
      _browserLocalStorage?.removeItem(key.toJS);
    } catch (_) {
      // Ignore storage errors gracefully.
    }
  }
}

/// Web platform storage factory: zero-WASM lightweight [WebLocalGameStore]
/// backed by `window.localStorage` under `study_buddy_preview_v1`.
Future<GameStorageBundle> createGameStorageBundle({
  String? databaseFilePath,
  bool inMemory = false,
}) async {
  if (inMemory) {
    return WebLocalGameStore(backend: InMemoryKeyValueBackend());
  }
  return WebLocalGameStore(backend: _BrowserLocalStorageBackend());
}
