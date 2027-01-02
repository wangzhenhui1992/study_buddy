import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/audio/audio_voice_service.dart';
import '../../domain/pack_models/common_models.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

/// Only a verified, current parent session owns a pair of sample buttons.
class ParentVoiceCheck extends ConsumerWidget {
  const ParentVoiceCheck({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(parentGateTokenProvider);
    if (session == null || !session.isValidAt(ref.read(clockProvider)())) {
      return const SizedBox.shrink();
    }
    return _Samples(
      key: ObjectKey(session),
      voice: ref.watch(audioVoiceServiceProvider),
      canPlay: () {
        final gate = ref.read(parentGateTokenProvider.notifier);
        if (!gate.hasValidToken()) {
          gate.revoke();
          return false;
        }
        return identical(ref.read(parentGateTokenProvider), session);
      },
    );
  }
}

class _Samples extends StatefulWidget {
  const _Samples({super.key, required this.voice, required this.canPlay});

  final AudioVoiceService voice;
  final bool Function() canPlay;

  @override
  State<_Samples> createState() => _SamplesState();
}

class _SamplesState extends State<_Samples> {
  static const _chinese = VoiceScript(
    text: '你好！我们一起读故事吧。',
    locale: 'zh-CN',
    speed: 'slow',
  );
  static const _english = VoiceScript(
    text: 'Hello! Let us read a story together.',
    locale: 'en-US',
    speed: 'slow',
  );
  VoiceScript? _playing;
  int _request = 0;
  String _status = '点击试听，检查孩子点小喇叭时使用的声音。';
  bool _error = false;

  @override
  void dispose() {
    _request++;
    if (_playing != null) unawaited(widget.voice.stop());
    super.dispose();
  }

  Future<void> _toggle(VoiceScript sample) async {
    if (!widget.canPlay()) return;
    final request = ++_request;
    if (_playing == sample) {
      setState(() {
        _playing = null;
        _error = false;
        _status = '已停止试听';
      });
      await widget.voice.stop();
      return;
    }
    setState(() {
      _playing = sample;
      _error = false;
      _status = '正在试听「${sample.text}」';
    });
    VoicePlaybackResult? result;
    try {
      result = await widget.voice.speak(sample, notifyUnavailable: false);
    } catch (_) {
      // Keep native diagnostics off this shared screen.
    }
    if (!mounted || request != _request || !widget.canPlay()) return;
    final source = switch (result?.channel) {
      VoicePlaybackChannel.bundledAudio => '内置语音',
      VoicePlaybackChannel.assetAudio ||
      VoicePlaybackChannel.localFileAudio => '课件录音',
      VoicePlaybackChannel.tts => '系统离线语音',
      VoicePlaybackChannel.silentFallback || null => null,
    };
    final language = sample == _chinese ? '中文' : '英语';
    setState(() {
      _playing = null;
      _error = source == null && result?.interrupted != true;
      _status = result?.interrupted == true
          ? '已停止试听'
          : source != null
          ? '$language · $source播放完成'
          : '$language试听未能播放。请重试，或检查系统的离线语音设置。';
    });
  }

  Widget _button(VoiceScript sample, String label, Color color) {
    final playing = _playing == sample;
    return FilledButton.icon(
      key: ValueKey(sample == _chinese ? 'parent_try_zh' : 'parent_try_en'),
      onPressed: () => _toggle(sample),
      icon: Icon(playing ? Icons.stop_rounded : Icons.volume_up_rounded),
      label: Text(playing ? '停止$label' : '试听$label'),
      style: FilledButton.styleFrom(
        backgroundColor: playing ? StudyBuddyColors.barkDeep : color,
        foregroundColor: Colors.white,
        visualDensity: VisualDensity.standard,
        minimumSize: const Size(142, 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 24, color: StudyBuddyColors.outlineWarm),
      Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          _button(_chinese, '中文', StudyBuddyColors.forestDeep),
          _button(_english, '英语', StudyBuddyColors.lavenderDeep),
        ],
      ),
      const SizedBox(height: 10),
      Semantics(
        liveRegion: true,
        child: Text(
          _status,
          key: const ValueKey('parent_voice_status'),
          style: TextStyle(
            color: _error
                ? StudyBuddyColors.gentleRetryText
                : StudyBuddyColors.inkPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 4),
      const Text(
        '听不到时，请在播放中调节媒体音量，并检查声音是否传到了蓝牙耳机或音箱。',
        style: TextStyle(
          color: StudyBuddyColors.inkSecondary,
          fontSize: 13,
          height: 1.45,
        ),
      ),
    ],
  );
}
