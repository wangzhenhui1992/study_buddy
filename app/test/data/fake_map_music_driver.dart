import 'dart:async';

import 'package:study_buddy/data/audio/map_music.dart';

class FakeMapMusicDriver implements MapMusicDriver {
  Completer<void>? loading;
  Completer<void>? pausing;
  Completer<void>? _loop;
  int preparations = 0;
  int starts = 0;
  int pauses = 0;
  int disposals = 0;
  double? volume;

  bool get playing => _loop != null;
  bool get stopped => !playing && volume == 0;

  @override
  Future<void> prepare() async {
    preparations++;
    await loading?.future;
  }

  @override
  Future<void> play() {
    starts++;
    _loop = Completer<void>();
    return _loop!.future;
  }

  @override
  Future<void> setVolume(double volume) async {
    this.volume = volume;
  }

  @override
  Future<void> pause() async {
    pauses++;
    await pausing?.future;
    _stop();
  }

  @override
  Future<void> dispose() async {
    disposals++;
    _stop();
  }

  void _stop() {
    _loop?.complete();
    _loop = null;
  }
}
