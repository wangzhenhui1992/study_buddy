import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/pack_models.dart';
import '../../shared/theme/theme.dart';

/// 100% OFFLINE `speak_repeat` stage — ZERO cloud speech API and ZERO
/// `RECORD_AUDIO` permission required:
/// 1. Plays slow demo narration of `target_utterance` via offline Audio/TTS.
/// 2. Provides a >= 72dp circular microphone practice button triggering a gentle
///    finite-duration (1100ms) rhythmic sound-wave animation (safely settles in
///    tests without infinite loops).
/// 3. Offers child-friendly self-assessment buttons: 「再听示范」 and 「我读好啦」.
class SpeakRepeatRenderer extends StatefulWidget {
  const SpeakRepeatRenderer({
    super.key,
    required this.question,
    required this.isLockedCorrect,
    required this.onSubmitAnswer,
    this.onSpeakUtterance,
    this.onMicTap,
  });

  final QuestionItem question;
  final bool isLockedCorrect;
  final ValueChanged<Object?> onSubmitAnswer;
  final ValueChanged<VoiceScript>? onSpeakUtterance;
  final VoidCallback? onMicTap;

  @override
  State<SpeakRepeatRenderer> createState() => _SpeakRepeatRendererState();
}

class _SpeakRepeatRendererState extends State<SpeakRepeatRenderer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  bool _hasPlayedDemo = false;
  bool _hasPracticedMic = false;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didUpdateWidget(covariant SpeakRepeatRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _waveController.reset();
      _hasPlayedDemo = false;
      _hasPracticedMic = false;
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  VoiceScript get _utterance =>
      widget.question.interaction.targetUtterance ??
      widget.question.prompt.voiceScript;

  void _playDemo() {
    setState(() {
      _hasPlayedDemo = true;
    });
    widget.onSpeakUtterance?.call(_utterance);
  }

  void _triggerPracticeWave() {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      _hasPracticedMic = true;
    });
    widget.onMicTap?.call();
    unawaited(_waveController.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) {
    final utterance = _utterance;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.softParchment,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: widget.isLockedCorrect
              ? StudyBuddyColors.forestEmerald
              : StudyBuddyColors.skyBlue,
          width: 2.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Target utterance speech banner + demo speaker button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: StudyBuddyColors.warmPaper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: StudyBuddyColors.outlineWarm,
                width: 2,
              ),
            ),
            child: Row(
              children: <Widget>[
                VoiceSpeakerButton(
                  key: ValueKey<String>(
                    'speak_demo_btn_${widget.question.questionId}',
                  ),
                  size: StudyBuddyColors.minButtonHeight,
                  isActive: _hasPlayedDemo,
                  onPressed: _playDemo,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '大声跟读这句话：',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        utterance.text,
                        key: ValueKey<String>(
                          'speak_utterance_text_${widget.question.questionId}',
                        ),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Big >= 72dp mic practice stage with gentle rhythmic wave animation
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 96,
                height: 60,
                child: AnimatedBuilder(
                  animation: _waveController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _GentleSoundWavePainter(
                        progress: _waveController.value,
                        isPracticed: _hasPracticedMic,
                        mirrored: true,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              TactileGameButton(
                key: ValueKey<String>(
                  'speak_mic_btn_${widget.question.questionId}',
                ),
                onPressed: widget.isLockedCorrect ? null : _triggerPracticeWave,
                minWidth: 84,
                minHeight: 84,
                borderRadius: 42,
                padding: const EdgeInsets.all(14),
                backgroundColor: _hasPracticedMic
                    ? StudyBuddyColors.starlightGold
                    : StudyBuddyColors.warmCoral,
                shadowColor: _hasPracticedMic
                    ? StudyBuddyColors.starlightDeep
                    : StudyBuddyColors.coralDeep,
                foregroundColor: _hasPracticedMic
                    ? StudyBuddyColors.inkPrimary
                    : Colors.white,
                debounceDuration: Duration.zero,
                semanticLabel: '点击大麦克风大声跟读',
                child: const Icon(Icons.mic_rounded, size: 38),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 96,
                height: 60,
                child: AnimatedBuilder(
                  animation: _waveController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _GentleSoundWavePainter(
                        progress: _waveController.value,
                        isPracticed: _hasPracticedMic,
                        mirrored: false,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _hasPracticedMic
                ? '太棒啦！跟读声波亮起来了，可以再听示范或点「我读好啦」打卡！'
                : '点小喇叭先听示范，再点大麦克风跟着节奏大声读出来哦！',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 12),
          // Self-assessment buttons (>= 56dp)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: <Widget>[
              TactileGameButton(
                key: ValueKey<String>(
                  'speak_replay_demo_btn_${widget.question.questionId}',
                ),
                onPressed: _playDemo,
                minHeight: StudyBuddyColors.minButtonHeight,
                minWidth: 150,
                backgroundColor: StudyBuddyColors.skyBlue,
                shadowColor: StudyBuddyColors.skyDeep,
                debounceDuration: Duration.zero,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.replay_rounded, size: 22),
                    SizedBox(width: 6),
                    Text('再听示范'),
                  ],
                ),
              ),
              TactileGameButton(
                key: ValueKey<String>(
                  'speak_confirm_btn_${widget.question.questionId}',
                ),
                onPressed: widget.isLockedCorrect
                    ? null
                    : () => widget.onSubmitAnswer(utterance.text),
                minHeight: StudyBuddyColors.minButtonHeight,
                minWidth: 168,
                backgroundColor: StudyBuddyColors.forestEmerald,
                shadowColor: StudyBuddyColors.forestDeep,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.record_voice_over_rounded, size: 22),
                    SizedBox(width: 6),
                    Text('我读好啦'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GentleSoundWavePainter extends CustomPainter {
  const _GentleSoundWavePainter({
    required this.progress,
    required this.isPracticed,
    required this.mirrored,
  });

  final double progress;
  final bool isPracticed;
  final bool mirrored;

  static const List<Color> _barColors = <Color>[
    StudyBuddyColors.warmCoral,
    StudyBuddyColors.starlightGold,
    StudyBuddyColors.forestLeaf,
    StudyBuddyColors.skyBlue,
    StudyBuddyColors.lavenderSoft,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const barCount = 5;
    final spacing = size.width / barCount;
    final centerY = size.height * 0.5;
    final active = progress > 0 && progress < 1;

    for (var i = 0; i < barCount; i++) {
      final idx = mirrored ? (barCount - 1 - i) : i;
      final phase = progress * math.pi * 4 - idx * 0.55;
      final double heightFactor;
      if (active) {
        heightFactor = 0.25 + 0.65 * ((math.sin(phase) + 1) * 0.5);
      } else if (isPracticed) {
        heightFactor = 0.26 + 0.14 * ((idx % 2 == 0) ? 1.0 : 0.4);
      } else {
        heightFactor = 0.18;
      }

      final barHeight = (size.height * heightFactor).clamp(8.0, size.height - 6);
      final x = spacing * (i + 0.5);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, centerY),
          width: 9,
          height: barHeight,
        ),
        const Radius.circular(5),
      );

      final color = active || isPracticed
          ? _barColors[idx % _barColors.length]
          : StudyBuddyColors.outlineWarm;
      canvas.drawRRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _GentleSoundWavePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isPracticed != isPracticed;
  }
}
