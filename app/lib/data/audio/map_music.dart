import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_ducking_controller.dart';

/// One local looping source, separate from both speech and short effects.
class MapMusicDriver {
  final _player = AudioPlayer();

  Future<void> prepare() async {
    await _player.setVolume(0);
    await _player.setLoopMode(LoopMode.one);
    await _player.setAsset('assets/sound/map.mp3');
  }

  Future<void> play() => _player.play();
  Future<void> pause() => _player.pause();
  Future<void> setVolume(double volume) => _player.setVolume(volume);
  Future<void> dispose() => _player.dispose();
}

class MapMusic {
  MapMusic(
    this._ducking, {
    this.createDriver = MapMusicDriver.new,
    bool waitForGesture = kIsWeb,
  }) : _unlocked = !waitForGesture {
    _ducking.addVolumeListener(_onVolume);
  }

  static const baseVolume = 0.16;
  final AudioDuckingController _ducking;
  final MapMusicDriver Function() createDriver;
  MapMusicDriver? _driver;
  Future<void>? _loading;
  Object? _owner;
  bool _unlocked;
  bool _visible = false;
  bool _playing = false;
  bool _disposed = false;
  int _revision = 0;

  void userGesture() {
    if (_unlocked) return;
    _unlocked = true;
    _onVolume(_ducking.currentBgmVolume);
  }

  // Outgoing map routes can be disposed after a new map is already visible.
  void setVisible(Object owner, bool visible) {
    if (visible) _owner = owner;
    if (!identical(owner, _owner) || visible == _visible) return;
    _visible = visible;
    _onVolume(_ducking.currentBgmVolume);
  }

  void leave(Object owner) {
    if (!identical(owner, _owner)) return;
    _owner = null;
    _visible = false;
    _release();
  }

  void _onVolume(double gain) {
    if (_disposed || !_unlocked) return;
    final revision = ++_revision;
    if (!_visible || gain == 0) {
      final player = _driver;
      if (player != null && _playing) {
        _playing = false;
        _loading = _pause(player, revision);
      }
      return;
    }
    unawaited(_play(gain * baseVolume, revision));
  }

  Future<void> _play(double volume, int revision) async {
    try {
      final player = _driver ??= createDriver();
      await (_loading ??= player.prepare());
      if (revision != _revision) return;
      await player.setVolume(volume);
      if (revision != _revision || _playing) return;
      _playing = true;
      // just_audio's play future can last the entire loop. Pausing must
      // never wait for it, and a late result must not restart this player.
      await player.play();
    } catch (_) {
      if (revision == _revision) _release();
    }
  }

  Future<void> _pause(MapMusicDriver player, int revision) async {
    try {
      await Future.wait([player.setVolume(0), player.pause()]);
    } catch (_) {
      if (revision == _revision) _release();
    }
  }

  void _release() {
    _revision++;
    _loading = null;
    _playing = false;
    final player = _driver;
    _driver = null;
    if (player != null) Future<void>.sync(player.dispose).ignore();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _ducking.removeVolumeListener(_onVolume);
    _owner = null;
    _release();
  }
}
