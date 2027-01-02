import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/audio/audio_voice_service.dart';
import 'theme/study_buddy_theme.dart';

/// A brief, non-interactive notice. Replaying or leaving clears it immediately.
class VoiceNotice extends StatefulWidget {
  const VoiceNotice({super.key, required this.service, required this.child});

  final AudioVoiceService service;
  final Widget child;

  @override
  State<VoiceNotice> createState() => _VoiceNoticeState();
}

class _VoiceNoticeState extends State<VoiceNotice> {
  late StreamSubscription<VoicePlaybackEvent> _events;
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _events = widget.service.playbackEvents.listen(_handle);
  }

  @override
  void didUpdateWidget(VoiceNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service == widget.service) return;
    unawaited(_events.cancel());
    _timer?.cancel();
    _visible = false;
    _events = widget.service.playbackEvents.listen(_handle);
  }

  void _handle(VoicePlaybackEvent event) {
    if (!mounted) return;
    _timer?.cancel();
    final show = event == VoicePlaybackEvent.unavailable;
    if (show != _visible) setState(() => _visible = show);
    if (show) {
      _timer = Timer(
        const Duration(seconds: 4),
        () => _handle(VoicePlaybackEvent.stopped),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_events.cancel());
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      if (_visible)
        IgnorePointer(
          key: const ValueKey('voice_unavailable_notice'),
          child: SafeArea(
            minimum: const EdgeInsets.all(10),
            child: Align(
              alignment: Alignment.topCenter,
              child: Semantics(
                liveRegion: true,
                child: Material(
                  elevation: 4,
                  color: StudyBuddyColors.inkPrimary,
                  borderRadius: BorderRadius.circular(20),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_off_rounded, color: Colors.white),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            '这次没能朗读。先看文字，或请家长帮忙试听。',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
