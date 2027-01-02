import 'dart:convert';
import 'dart:typed_data' show Endian;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../../domain/pack_models/common_models.dart';

/// Read a single short local clip. No caller-supplied path or network source.
/// See scripts/voice/bank.py for the little-endian SBV1 layout.
class BundledVoiceBank {
  BundledVoiceBank({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const _root = 'assets/voice';
  static const _headerSize = 40;
  static const _entrySize = 60;
  static const _maxPart = 2 * 1024 * 1024;
  static const _maxClip = 128 * 1024;
  static const _wait = Duration(seconds: 3);

  final AssetBundle _bundle;
  Future<ByteData>? _index;
  final _parts = <int, Future<ByteData>>{};

  Future<ByteData> _readIndex() async {
    final data = await _bundle.load('$_root/index.bin').timeout(_wait);
    if (data.lengthInBytes < _headerSize || data.getUint32(0) != 0x53425631) {
      throw const FormatException('Unknown voice index');
    }
    final count = data.getUint32(4, Endian.little);
    if (count == 0 ||
        count > 100000 ||
        data.lengthInBytes != _headerSize + count * _entrySize) {
      throw const FormatException('Invalid voice index size');
    }
    final body = Uint8List.sublistView(data, _headerSize);
    if (_compare(data, 8, sha256.convert(body).bytes) != 0) {
      throw const FormatException('Damaged voice index');
    }
    return data;
  }

  Future<ByteData> _part(int part) async {
    final name = part.toRadixString(16).padLeft(2, '0');
    final pending =
        _parts.remove(part) ?? _bundle.load('$_root/$name.bin').timeout(_wait);
    _parts[part] = pending;
    if (_parts.length > 4) _parts.remove(_parts.keys.first)?.ignore();
    try {
      return await pending;
    } catch (_) {
      if (identical(_parts[part], pending)) _parts.remove(part)?.ignore();
      rethrow;
    }
  }

  static int _compare(ByteData data, int start, List<int> key) {
    for (var i = 0; i < key.length; i++) {
      final delta = data.getUint8(start + i) - key[i];
      if (delta != 0) return delta;
    }
    return 0;
  }

  Future<UriData?> lookup(VoiceScript script) async {
    final text = script.text.trim();
    if (text.isEmpty ||
        !const {'zh-CN', 'zh-en', 'en-US'}.contains(script.locale) ||
        !const {'normal', 'slow'}.contains(script.speed)) {
      return null;
    }
    final key = sha256
        .convert(utf8.encode('${script.locale}\n${script.speed}\n$text'))
        .bytes;
    final pending = _index ??= _readIndex();
    late final ByteData data;
    try {
      data = await pending;
    } catch (_) {
      if (identical(_index, pending)) _index = null;
      rethrow;
    }
    var low = 0;
    var high = data.getUint32(4, Endian.little);
    while (low < high) {
      final mid = (low + high) ~/ 2;
      final row = _headerSize + mid * _entrySize;
      final delta = _compare(data, row, key);
      if (delta > 0) {
        high = mid;
      } else if (delta < 0) {
        low = mid + 1;
      } else {
        final part = data.getUint32(row + 32, Endian.little);
        final start = data.getUint32(row + 36, Endian.little);
        final length = data.getUint32(row + 40, Endian.little);
        final end = start + length;
        if (part > 255 || length < 47 || length > _maxClip || end > _maxPart) {
          throw const FormatException('Invalid voice entry');
        }
        final bytes = await _part(part);
        if (bytes.lengthInBytes > _maxPart ||
            end > bytes.lengthInBytes ||
            bytes.getUint32(start) != 0x4f676753 ||
            _compare(bytes, start + 28, 'OpusHead'.codeUnits) != 0) {
          _parts.remove(part)?.ignore();
          throw const FormatException('Invalid voice recording');
        }
        final clip = Uint8List.sublistView(bytes, start, end);
        final code = sha256.convert(clip).bytes.sublist(0, 16);
        if (_compare(data, row + 44, code) != 0) {
          _parts.remove(part)?.ignore();
          throw const FormatException('Damaged voice recording');
        }
        return UriData.fromBytes(clip, mimeType: 'audio/ogg');
      }
    }
    return null;
  }
}
