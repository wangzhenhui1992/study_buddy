import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/audio/map_music.dart';
import '../providers/providers.dart';

/// The map is silent behind a dialog (including the parent gate), another
/// route or the pacing overlay. Pacing also forwards lifecycle changes, even
/// when the app has stopped scheduling frames.
class MapMusicScope extends ConsumerStatefulWidget {
  const MapMusicScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<MapMusicScope> createState() => _MapMusicScopeState();
}

class _MapMusicScopeState extends ConsumerState<MapMusicScope> {
  late final MapMusic _music;
  bool _current = false;
  bool _blocked = true;

  @override
  void initState() {
    super.initState();
    _music = ref.read(mapMusicProvider);
    ref.listenManual(
      pacingNotifierProvider.select(
        (state) =>
            state == null ||
            state.isPaused ||
            state.isEyeRestOverlayVisible ||
            state.isDailyLimitReached,
      ),
      (_, blocked) {
        _blocked = blocked;
        _sync();
      },
      fireImmediately: true,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _sync();
  }

  void _sync() => _music.setVisible(this, _current && !_blocked);

  @override
  void dispose() {
    _music.leave(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerUp: (_) => _music.userGesture(),
      child: widget.child,
    );
  }
}
