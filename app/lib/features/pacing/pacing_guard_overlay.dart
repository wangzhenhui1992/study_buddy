import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/pacing/pacing.dart';
import '../../domain/pack_models/common_models.dart';
import '../parent_hub/parent_gate_dialog.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'daily_completed_screen.dart';

/// Global eye-care & daily playtime pacing shell wrapping the active route tree.
///
/// Responsibilities:
/// - Observes app foreground/background transitions (`WidgetsBindingObserver`),
///   pausing timing and persisting `daily_pacing_states` when backgrounded and
///   resuming cleanly on return (with automatic local-day reset).
/// - Drives periodic 1-second ticks when [enablePeriodicTimer] is `true`
///   (tests can pass `enablePeriodicTimer: false` and advance deterministically
///   via `pacingNotifierProvider.notifier.tick(...)`).
/// - Displays a gentle non-blocking top banner when daily limit hits mid-stage
///   (`dailyCapGracefulFinish`), allowing the child to finish and claim rewards.
/// - Displays a warm companion eye-rest overlay when `isEyeRestOverlayVisible`
///   (with guided 20s stretch countdown, voice narration, completion button, and
///   Parent Gate skip).
/// - Transitions smoothly to [DailyCompletedScreen] when `isDailyLimitReached`.
class PacingGuardOverlay extends ConsumerStatefulWidget {
  const PacingGuardOverlay({
    super.key,
    required this.child,
    this.enablePeriodicTimer = true,
    this.tickInterval = const Duration(seconds: 1),
  });

  final Widget child;

  /// Enables the periodic foreground timer. Set to `false` in widget tests to
  /// prevent open periodic timers and drive exact seconds via `tick(...)`.
  final bool enablePeriodicTimer;

  final Duration tickInterval;

  @override
  ConsumerState<PacingGuardOverlay> createState() => _PacingGuardOverlayState();
}

class _PacingGuardOverlayState extends ConsumerState<PacingGuardOverlay>
    with WidgetsBindingObserver {
  Timer? _periodicTimer;
  PacingPhase? _lastSpokenPhase;
  bool _showInlineSkipGate = false;
  bool _isMutatingPacing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncPeriodicTimer();
  }

  @override
  void didUpdateWidget(covariant PacingGuardOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enablePeriodicTimer != widget.enablePeriodicTimer ||
        oldWidget.tickInterval != widget.tickInterval) {
      _syncPeriodicTimer();
    }
  }

  void _syncPeriodicTimer() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    if (!widget.enablePeriodicTimer) {
      return;
    }
    final stepSec = math.max(1, widget.tickInterval.inSeconds);
    _periodicTimer = Timer.periodic(widget.tickInterval, (_) {
      if (!mounted) {
        return;
      }
      ref.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: stepSec);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(pacingNotifierProvider.notifier);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        notifier.setPaused(true);
        unawaited(notifier.persistNow());
      case AppLifecycleState.resumed:
        notifier.setPaused(false);
    }
  }

  @override
  void dispose() {
    _periodicTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _speakEyeRestGuide(PacingState pacingState) {
    final companionName = ref.read(activeCompanionDefProvider)?.name ?? '小伙伴';
    final minutes = pacingState.eyeRestIntervalMinutes;
    final text =
        '已经认真学习 $minutes 分钟啦！快和$companionName一起伸个懒腰，向远处看看绿色风景休息 20 秒吧！';
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            VoiceScript(
              text: text,
              locale: 'zh-CN',
              speed: 'slow',
            ),
          ),
    );
  }

  void _maybeAutoSpeakForPhase(PacingState? pacingState) {
    final phase = pacingState?.phase;
    if (phase == null) {
      _lastSpokenPhase = null;
      return;
    }
    if (phase == PacingPhase.eyeRestDue && _lastSpokenPhase != phase) {
      _lastSpokenPhase = phase;
      final autoPlay = ref.read(parentSettingsProvider)?.voiceAutoPlay ?? true;
      if (autoPlay) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _speakEyeRestGuide(pacingState!);
          }
        });
      }
    } else if (!pacingState!.isEyeRestOverlayVisible) {
      _lastSpokenPhase = phase;
    }
  }

  Future<void> _handleCompleteEyeRest() async {
    if (_isMutatingPacing) {
      return;
    }
    setState(() {
      _isMutatingPacing = true;
    });
    try {
      await ref.read(pacingNotifierProvider.notifier).completeEyeRest();
    } finally {
      if (mounted) {
        setState(() {
          _isMutatingPacing = false;
        });
      }
    }
  }

  Future<void> _handleParentSkipRequest() async {
    if (_isMutatingPacing) {
      return;
    }
    final hasNavigator = Navigator.maybeOf(context) != null;
    if (!hasNavigator) {
      setState(() {
        _showInlineSkipGate = true;
      });
      return;
    }

    final verified = await ParentGateDialog.show(
      context,
      title: '家长提前跳过护眼休息',
      subtitle: '验证通过后将重置本段护眼计时并继续冒险',
      issueSessionToken: false,
    );
    if (!verified || !mounted) {
      return;
    }
    await _applyParentSkip();
  }

  Future<void> _applyParentSkip() async {
    if (_isMutatingPacing) {
      return;
    }
    setState(() {
      _isMutatingPacing = true;
    });
    try {
      await ref.read(pacingNotifierProvider.notifier).skipEyeRestByParent();
    } finally {
      if (mounted) {
        setState(() {
          _isMutatingPacing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep session controller alive so PacingNotifier syncs profile/settings.
    final gameState = ref.watch(gameSessionControllerProvider).valueOrNull;
    final pacingState = ref.watch(pacingNotifierProvider);

    _maybeAutoSpeakForPhase(pacingState);

    if (pacingState == null) {
      return widget.child;
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (pacingState.isGracefulFinishBannerVisible)
          _buildGracefulFinishBanner(),
        if (pacingState.isEyeRestOverlayVisible)
          Positioned.fill(
            child: _buildEyeRestOverlay(
              pacingState: pacingState,
              gameState: gameState,
            ),
          ),
        if (pacingState.isDailyLimitReached)
          const Positioned.fill(
            child: DailyCompletedScreen(),
          ),
        if (_showInlineSkipGate && pacingState.isEyeRestOverlayVisible)
          Positioned.fill(
            child: ColoredBox(
              color: const Color(0x9926231F),
              child: Center(
                child: ParentGateDialog(
                  title: '家长提前跳过护眼休息',
                  subtitle: '验证通过后将重置本段护眼计时并继续冒险',
                  issueSessionToken: false,
                  onResult: (verified) {
                    if (!mounted) {
                      return;
                    }
                    setState(() {
                      _showInlineSkipGate = false;
                    });
                    if (verified) {
                      unawaited(_applyParentSkip());
                    }
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGracefulFinishBanner() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, left: 20, right: 20),
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  key: const ValueKey<String>('pacing_graceful_finish_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.starlightSoft,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: StudyBuddyColors.starlightGold,
                      width: 2,
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x262F2A24),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.nights_stay_rounded,
                        size: 20,
                        color: StudyBuddyColors.starlightDeep,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '本关打完就休息哦，奖励一颗都不会少！',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: StudyBuddyColors.inkPrimary,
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
    );
  }

  Widget _buildEyeRestOverlay({
    required PacingState pacingState,
    required AppGameState? gameState,
  }) {
    final companionId =
        gameState?.profile?.activeCompanionId ?? 'cmp.mili_fox';
    final companionName = gameState?.activeCompanionDef?.name ?? '星光小伙伴';
    final evolutionStage = gameState?.activeCompanionState?.evolutionStage ?? 1;
    final equippedPetGearId = gameState?.activePetGearId;
    final showPinyin = gameState?.showPinyinByDefault ?? true;

    const totalBreakSec = PacingController.kDefaultEyeRestBreakSeconds;
    final remainingSec = pacingState.eyeRestCountdownRemainingSec
        .clamp(0, totalBreakSec);
    final isCountingDown = pacingState.phase == PacingPhase.eyeRestBreak;
    final progress = isCountingDown
        ? ((totalBreakSec - remainingSec) / totalBreakSec).clamp(0.0, 1.0)
        : 0.0;

    return Material(
      key: const ValueKey<String>('pacing_eye_rest_overlay'),
      color: const Color(0xF5EBF6EC),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Positioned.fill(
            child: CustomPaint(
              painter: _EyeRestMeadowBackdropPainter(),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isLandscape = constraints.maxWidth >= 720;
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: Column(
                    children: <Widget>[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const ValueKey<String>(
                            'pacing_eye_rest_parent_skip_btn',
                          ),
                          onPressed: _isMutatingPacing
                              ? null
                              : _handleParentSkipRequest,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(
                              0,
                              StudyBuddyColors.minButtonHeight,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            foregroundColor: StudyBuddyColors.inkSecondary,
                            backgroundColor:
                                StudyBuddyColors.warmPaper.withAlpha(200),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(
                                color: StudyBuddyColors.outlineWarm,
                                width: 1.5,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.shield_outlined, size: 18),
                          label: const Text(
                            '家长门禁提前跳过',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 920),
                              child: isLandscape
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: <Widget>[
                                        Expanded(
                                          flex: 5,
                                          child: _buildEyeRestCompanionPanel(
                                            companionId: companionId,
                                            companionName: companionName,
                                            evolutionStage: evolutionStage,
                                            equippedPetGearId:
                                                equippedPetGearId,
                                            remainingSec: remainingSec,
                                            progress: progress,
                                            isCountingDown: isCountingDown,
                                          ),
                                        ),
                                        const SizedBox(width: 24),
                                        Expanded(
                                          flex: 7,
                                          child: _buildEyeRestGuideCard(
                                            pacingState: pacingState,
                                            showPinyin: showPinyin,
                                            isCountingDown: isCountingDown,
                                            remainingSec: remainingSec,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        _buildEyeRestCompanionPanel(
                                          companionId: companionId,
                                          companionName: companionName,
                                          evolutionStage: evolutionStage,
                                          equippedPetGearId: equippedPetGearId,
                                          remainingSec: remainingSec,
                                          progress: progress,
                                          isCountingDown: isCountingDown,
                                        ),
                                        const SizedBox(height: 16),
                                        _buildEyeRestGuideCard(
                                          pacingState: pacingState,
                                          showPinyin: showPinyin,
                                          isCountingDown: isCountingDown,
                                          remainingSec: remainingSec,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEyeRestCompanionPanel({
    required String companionId,
    required String companionName,
    required int evolutionStage,
    required String? equippedPetGearId,
    required int remainingSec,
    required double progress,
    required bool isCountingDown,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 210,
          height: 210,
          child: CustomPaint(
            painter: _EyeRestCountdownRingPainter(
              progress: progress,
              trackColor: StudyBuddyColors.warmPaper,
              progressColor: StudyBuddyColors.forestEmerald,
            ),
            child: Center(
              child: CompanionIllustration(
                key: const ValueKey<String>('pacing_eye_rest_companion'),
                companionId: companionId,
                expression: CompanionExpression.restStretch,
                evolutionStage: evolutionStage,
                equippedPetGearId: equippedPetGearId,
                size: 158,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          key: const ValueKey<String>('pacing_eye_rest_countdown_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: StudyBuddyColors.warmPaper,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.forestLeaf,
              width: 2,
            ),
          ),
          child: Text(
            isCountingDown
                ? '远眺倒计时：还剩 $remainingSec 秒'
                : '$companionName正在伸懒腰 · 远眺 $remainingSec 秒',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.forestDeep,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEyeRestGuideCard({
    required PacingState pacingState,
    required bool showPinyin,
    required bool isCountingDown,
    required int remainingSec,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: StudyBuddyColors.forestLeaf,
          width: 2.5,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1E1F633E),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.forestSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.visibility_rounded,
                      size: 18,
                      color: StudyBuddyColors.forestEmerald,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '护眼远眺小休息 · 已专注 ${pacingState.eyeRestIntervalMinutes} 分钟',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              VoiceSpeakerButton(
                key: const ValueKey<String>('pacing_eye_rest_speak_btn'),
                onPressed: () => _speakEyeRestGuide(pacingState),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PinyinTextDisplay(
            text: '眼睛累啦，一起望向远处放松 20 秒吧！',
            pinyinText: 'yǎn jing lèi la，yì qǐ wàng xiàng yuǎn chù fàng sōng 20 miǎo ba！',
            showPinyin: showPinyin,
            textStyle: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          const _EyeRestStepRow(
            stepNumber: '1',
            text: '抬头看看窗外的绿树或远处的风景',
          ),
          const SizedBox(height: 8),
          const _EyeRestStepRow(
            stepNumber: '2',
            text: '轻轻眨眨眼睛，伸一个大大的懒腰',
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              if (!isCountingDown)
                TactileGameButton(
                  key: const ValueKey<String>('pacing_eye_rest_start_btn'),
                  onPressed: () => ref
                      .read(pacingNotifierProvider.notifier)
                      .startEyeRestBreak(),
                  backgroundColor: StudyBuddyColors.skyBlue,
                  shadowColor: StudyBuddyColors.skyDeep,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.timer_rounded, size: 22),
                      SizedBox(width: 8),
                      Text('开始 20 秒远眺倒计时'),
                    ],
                  ),
                ),
              TactileGameButton(
                key: const ValueKey<String>('pacing_eye_rest_complete_btn'),
                onPressed: _isMutatingPacing ? null : _handleCompleteEyeRest,
                backgroundColor: StudyBuddyColors.forestEmerald,
                shadowColor: StudyBuddyColors.forestDeep,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.check_circle_rounded, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      isCountingDown
                          ? '休息好啦，继续冒险（$remainingSec秒）'
                          : '休息好啦，继续冒险',
                    ),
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

class _EyeRestStepRow extends StatelessWidget {
  const _EyeRestStepRow({
    required this.stepNumber,
    required this.text,
  });

  final String stepNumber;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: StudyBuddyColors.forestSoft,
          ),
          child: Center(
            child: Text(
              stepNumber,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _EyeRestCountdownRingPainter extends CustomPainter {
  const _EyeRestCountdownRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 16) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = trackColor.withAlpha(220),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = StudyBuddyColors.forestSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = progressColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EyeRestCountdownRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}

class _EyeRestMeadowBackdropPainter extends CustomPainter {
  const _EyeRestMeadowBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFFEAF7EE),
          Color(0xFFF6FAF0),
          Color(0xFFFFF9EE),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Gentle pastel green distant hills to relax eye muscles
    final farHill = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.30, h * 0.66, w * 0.62, h * 0.78)
      ..quadraticBezierTo(w * 0.85, h * 0.86, w, h * 0.74)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(farHill, Paint()..color = const Color(0xFFD3EED9));

    final nearHill = Path()
      ..moveTo(0, h * 0.86)
      ..quadraticBezierTo(w * 0.40, h * 0.78, w * 0.78, h * 0.88)
      ..quadraticBezierTo(w * 0.92, h * 0.91, w, h * 0.85)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(nearHill, Paint()..color = const Color(0xFFBCE4C6));
  }

  @override
  bool shouldRepaint(covariant _EyeRestMeadowBackdropPainter oldDelegate) =>
      false;
}
