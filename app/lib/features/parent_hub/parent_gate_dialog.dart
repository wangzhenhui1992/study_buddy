import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/audio/audio_voice_service.dart';
import '../../domain/parent/parent.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

/// Subtle corner entry button requiring a continuous 2-second press with a
/// circular fill progress ring, preventing young children from accidentally
/// opening the Parent Gate.
class ParentGateLongPressButton extends StatefulWidget {
  const ParentGateLongPressButton({
    super.key,
    required this.onLongPressCompleted,
    this.holdDuration = const Duration(seconds: 2),
    this.label = '家长',
    this.tooltip = '长按 2 秒进入家长守护中心',
    this.prominent = false,
    this.minSize = StudyBuddyColors.minButtonHeight,
    this.backgroundColor,
    this.foregroundColor,
    this.progressColor = StudyBuddyColors.forestEmerald,
  });

  final VoidCallback onLongPressCompleted;
  final Duration holdDuration;
  final String label;
  final String tooltip;
  final bool prominent;
  final double minSize;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color progressColor;

  @override
  State<ParentGateLongPressButton> createState() =>
      _ParentGateLongPressButtonState();
}

class _ParentGateLongPressButtonState extends State<ParentGateLongPressButton>
    with SingleTickerProviderStateMixin {
  static const double _kMaxDragDrift = 56.0;

  late final AnimationController _holdController;
  Offset? _downPosition;
  bool _isHolding = false;
  bool _completedCurrentHold = false;

  @override
  void initState() {
    super.initState();
    _holdController = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )..addStatusListener(_handleAnimationStatus);
  }

  @override
  void didUpdateWidget(covariant ParentGateLongPressButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdDuration != widget.holdDuration) {
      _holdController.duration = widget.holdDuration;
    }
  }

  @override
  void dispose() {
    _holdController.removeStatusListener(_handleAnimationStatus);
    _holdController.dispose();
    super.dispose();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_completedCurrentHold) {
      _completedCurrentHold = true;
      setState(() {
        _isHolding = false;
      });
      unawaited(HapticFeedback.mediumImpact());
      _holdController.value = 0;
      widget.onLongPressCompleted();
    }
  }

  void _startHold(PointerDownEvent event) {
    _downPosition = event.position;
    _completedCurrentHold = false;
    setState(() {
      _isHolding = true;
    });
    unawaited(_holdController.forward(from: 0));
  }

  void _handleMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (!_isHolding || start == null) {
      return;
    }
    if ((event.position - start).distance > _kMaxDragDrift) {
      _cancelHold();
    }
  }

  void _cancelHold() {
    _downPosition = null;
    if (_holdController.isAnimating || _holdController.value > 0) {
      _holdController.stop();
      _holdController.value = 0;
    }
    if (_isHolding && mounted) {
      setState(() {
        _isHolding = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.backgroundColor ?? StudyBuddyColors.warmPaper.withAlpha(225);
    final fg = widget.foregroundColor ?? StudyBuddyColors.inkSecondary;

    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _startHold,
          onPointerMove: _handleMove,
          onPointerUp: (_) => _cancelHold(),
          onPointerCancel: (_) => _cancelHold(),
          child: AnimatedBuilder(
            animation: _holdController,
            builder: (context, _) {
              final progress = _holdController.value.clamp(0.0, 1.0);
              return Container(
                constraints: BoxConstraints(
                  minWidth: widget.minSize,
                  minHeight: widget.minSize,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _isHolding
                      ? StudyBuddyColors.forestSoft
                      : bg,
                  borderRadius: BorderRadius.circular(widget.minSize / 2),
                  border: Border.all(
                    color: _isHolding
                        ? widget.progressColor
                        : StudyBuddyColors.outlineWarm,
                    width: _isHolding ? 2.2 : 1.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CustomPaint(
                        painter: _HoldRingPainter(
                          progress: progress,
                          trackColor: StudyBuddyColors.warmSand,
                          progressColor: widget.progressColor,
                        ),
                        child: Center(
                          child: Icon(
                            Icons.shield_outlined,
                            size: 18,
                            color: _isHolding ? widget.progressColor : fg,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (widget.prominent)
                      Text(
                        widget.label,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _isHolding ? StudyBuddyColors.forestDeep : fg,
                        ),
                      )
                    else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: _isHolding
                                  ? StudyBuddyColors.forestDeep
                                  : fg,
                            ),
                          ),
                          Text(
                            _isHolding ? '请继续按住...' : '长按 2 秒',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _isHolding
                                  ? StudyBuddyColors.forestEmerald
                                  : StudyBuddyColors.inkSecondary.withAlpha(
                                      190,
                                    ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HoldRingPainter extends CustomPainter {
  const _HoldRingPainter({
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
    final radius = (math.min(size.width, size.height) - 4) / 2;
    const strokeWidth = 3.2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = progressColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HoldRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}

/// Offline Parent Gate verification modal supporting:
/// - 4-digit salted SHA-256 PIN verification when a PIN is configured
/// - Automatic random two-digit multiplication/exact-division math challenge
///   when no PIN is set or when the parent taps "Forgot PIN"
///
/// Works cleanly both via [ParentGateDialog.show] (inside a [Navigator]) and
/// inline with [onResult] (e.g. inside `MaterialApp.builder` overlays).
class ParentGateDialog extends ConsumerStatefulWidget {
  const ParentGateDialog({
    super.key,
    this.title = '家长身份验证',
    this.subtitle = '请由家长完成验证后继续操作',
    this.issueSessionToken = true,
    this.onResult,
  });

  final String title;
  final String subtitle;

  /// When `true`, grants a session-scoped [ParentGateToken] upon verification
  /// so `/parent` router guard permits access. Set to `false` for one-shot
  /// pacing actions (eye-rest skip / +15 min extension).
  final bool issueSessionToken;

  /// Optional result callback used when rendering inline outside a [Navigator].
  /// When null, closes the modal via `Navigator.of(context).pop(result)`.
  final ValueChanged<bool>? onResult;

  /// Opens [ParentGateDialog] using [showDialog] and resolves to `true` iff
  /// parent verification succeeded.
  static Future<bool> show(
    BuildContext context, {
    String title = '家长身份验证',
    String subtitle = '请由家长完成验证后继续操作',
    bool issueSessionToken = true,
    bool barrierDismissible = true,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => ParentGateDialog(
        title: title,
        subtitle: subtitle,
        issueSessionToken: issueSessionToken,
      ),
    );
    return result ?? false;
  }

  @override
  ConsumerState<ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends ConsumerState<ParentGateDialog> {
  final TextEditingController _mathController = TextEditingController();

  bool _forgotPin = false;
  String _pinInput = '';
  String? _errorMessage;
  late ParentMathChallenge _mathChallenge;

  @override
  void initState() {
    super.initState();
    _mathChallenge = ref.read(parentGateServiceProvider).generateMathChallenge();
  }

  @override
  void dispose() {
    _mathController.dispose();
    super.dispose();
  }

  void _complete(bool verified, {String? method}) {
    if (verified && widget.issueSessionToken) {
      ref.read(parentGateTokenProvider.notifier).grantAccess(
            verificationMethod: method ?? 'math',
          );
    }
    if (verified) {
      unawaited(ref.read(audioVoiceServiceProvider).playSfx(SfxCue.correct));
    }
    final callback = widget.onResult;
    if (callback != null) {
      callback(verified);
      return;
    }
    Navigator.of(context).pop(verified);
  }

  void _refreshMathChallenge({bool clearError = true}) {
    final gateService = ref.read(parentGateServiceProvider);
    final previousPrompt = _mathChallenge.promptText;
    ParentMathChallenge next = gateService.generateMathChallenge();
    for (var attempt = 0; attempt < 5 && next.promptText == previousPrompt; attempt++) {
      next = gateService.generateMathChallenge();
    }
    setState(() {
      _mathChallenge = next;
      _mathController.clear();
      if (clearError) {
        _errorMessage = null;
      }
    });
  }

  void _handleKeypadDigit(String digit, ParentGateChallengeMode mode) {
    if (mode == ParentGateChallengeMode.pin) {
      if (_pinInput.length >= 4) {
        return;
      }
      final nextPin = '$_pinInput$digit';
      setState(() {
        _pinInput = nextPin;
        _errorMessage = null;
      });
      if (nextPin.length == 4) {
        _verifyPin(nextPin);
      }
      return;
    }

    if (_mathController.text.length >= 5) {
      return;
    }
    final nextText = '${_mathController.text}$digit';
    setState(() {
      _mathController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
      );
      _errorMessage = null;
    });
  }

  void _handleBackspace(ParentGateChallengeMode mode) {
    if (mode == ParentGateChallengeMode.pin) {
      if (_pinInput.isEmpty) {
        return;
      }
      setState(() {
        _pinInput = _pinInput.substring(0, _pinInput.length - 1);
        _errorMessage = null;
      });
      return;
    }

    final text = _mathController.text;
    if (text.isEmpty) {
      return;
    }
    final nextText = text.substring(0, text.length - 1);
    setState(() {
      _mathController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
      );
      _errorMessage = null;
    });
  }

  void _handleClear(ParentGateChallengeMode mode) {
    setState(() {
      if (mode == ParentGateChallengeMode.pin) {
        _pinInput = '';
      } else {
        _mathController.clear();
      }
      _errorMessage = null;
    });
  }

  void _verifyPin(String candidatePin) {
    final gateService = ref.read(parentGateServiceProvider);
    final settings = ref.read(parentSettingsProvider);
    final ok = gateService.verifyPin(
      inputPin: candidatePin,
      storedPinHash: settings?.pinHash,
    );
    if (ok) {
      _complete(true, method: 'pin');
      return;
    }
    unawaited(ref.read(audioVoiceServiceProvider).playSfx(SfxCue.gentleRetry));
    setState(() {
      _pinInput = '';
      _errorMessage = 'PIN 码不正确，请重试或改用数学算式验证';
    });
  }

  void _verifyMath() {
    final gateService = ref.read(parentGateServiceProvider);
    final raw = _mathController.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _errorMessage = '请先输入算式答案哦';
      });
      return;
    }
    if (gateService.verifyMathChallenge(_mathChallenge, raw)) {
      _complete(true, method: 'math');
      return;
    }
    unawaited(ref.read(audioVoiceServiceProvider).playSfx(SfxCue.gentleRetry));
    _refreshMathChallenge(clearError: false);
    setState(() {
      _errorMessage = '答案不太对哦，已为您换了一道新算式，请再算一算';
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(parentSettingsProvider);
    final gateService = ref.watch(parentGateServiceProvider);
    final hasPin = gateService.hasConfiguredPin(settings?.pinHash);
    final mode = gateService.resolveChallengeMode(
      settings,
      forgotPin: _forgotPin,
    );

    return Dialog(
      key: const ValueKey<String>('parent_gate_dialog'),
      backgroundColor: StudyBuddyColors.warmPaper,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(
          color: StudyBuddyColors.outlineWarm,
          width: 2.5,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 540),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 560;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          flex: 11,
                          child: _buildChallengePanel(
                            mode: mode,
                            hasConfiguredPin: hasPin,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 10,
                          child: _buildKeypadPanel(mode: mode),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildChallengePanel(
                          mode: mode,
                          hasConfiguredPin: hasPin,
                        ),
                        const SizedBox(height: 16),
                        _buildKeypadPanel(mode: mode),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildChallengePanel({
    required ParentGateChallengeMode mode,
    required bool hasConfiguredPin,
  }) {
    final isPinMode = mode == ParentGateChallengeMode.pin;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: StudyBuddyColors.forestSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: StudyBuddyColors.forestLeaf,
                  width: 1.8,
                ),
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (isPinMode) ...<Widget>[
          const Text(
            '请输入 4 位家长 PIN 码',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: List<Widget>.generate(4, (index) {
              final filled = index < _pinInput.length;
              return Expanded(
                child: Container(
                  key: ValueKey<String>('parent_gate_pin_slot_$index'),
                  height: 60,
                  margin: EdgeInsets.only(right: index < 3 ? 10 : 0),
                  decoration: BoxDecoration(
                    color: filled
                        ? StudyBuddyColors.forestSoft
                        : StudyBuddyColors.creamCanvas,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: filled
                          ? StudyBuddyColors.forestEmerald
                          : StudyBuddyColors.outlineWarm,
                      width: 2.2,
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: filled ? 16 : 10,
                      height: filled ? 16 : 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? StudyBuddyColors.forestDeep
                            : StudyBuddyColors.warmSand,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey<String>('parent_gate_forgot_pin_btn'),
              onPressed: () {
                setState(() {
                  _forgotPin = true;
                  _pinInput = '';
                  _errorMessage = null;
                });
                _refreshMathChallenge();
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 56),
                side: const BorderSide(
                  color: StudyBuddyColors.outlineWarm,
                  width: 1.8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                foregroundColor: StudyBuddyColors.inkSecondary,
              ),
              icon: const Icon(Icons.calculate_rounded, size: 20),
              label: const Text(
                '忘记 PIN？改用数学算式验证',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ] else ...<Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: StudyBuddyColors.creamCanvas,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: StudyBuddyColors.outlineWarm,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '请计算下面算式的结果',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: StudyBuddyColors.inkSecondary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      key: const ValueKey<String>('parent_gate_refresh_math_btn'),
                      onPressed: _refreshMathChallenge,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        foregroundColor: StudyBuddyColors.forestEmerald,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text(
                        '换一题',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _mathChallenge.promptText,
                    key: const ValueKey<String>('parent_gate_math_prompt'),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('parent_gate_math_input'),
            controller: _mathController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(5),
            ],
            onChanged: (_) {
              if (_errorMessage != null) {
                setState(() {
                  _errorMessage = null;
                });
              }
            },
            onSubmitted: (_) => _verifyMath(),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
            ),
            decoration: const InputDecoration(
              labelText: '输入答案',
              hintText: '用右侧数字键或键盘输入',
            ),
          ),
          if (hasConfiguredPin) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey<String>('parent_gate_back_to_pin_btn'),
                onPressed: () {
                  setState(() {
                    _forgotPin = false;
                    _mathController.clear();
                    _errorMessage = null;
                  });
                },
                icon: const Icon(Icons.dialpad_rounded, size: 18),
                label: const Text(
                  '返回 4 位 PIN 验证',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
        if (_errorMessage != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: StudyBuddyColors.gentleRetryBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: StudyBuddyColors.gentleRetryBorder,
                width: 1.6,
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: StudyBuddyColors.gentleRetryText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    key: const ValueKey<String>('parent_gate_error_text'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.gentleRetryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: TactileGameButton(
            key: const ValueKey<String>('parent_gate_cancel_btn'),
            onPressed: () => _complete(false),
            backgroundColor: StudyBuddyColors.softParchment,
            shadowColor: StudyBuddyColors.outlineWarm,
            foregroundColor: StudyBuddyColors.inkSecondary,
            child: const Text('暂不验证，返回'),
          ),
        ),
      ],
    );
  }

  Widget _buildKeypadPanel({required ParentGateChallengeMode mode}) {
    const rows = <List<String>>[
      <String>['1', '2', '3'],
      <String>['4', '5', '6'],
      <String>['7', '8', '9'],
      <String>['C', '0', '⌫'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var r = 0; r < rows.length; r++) ...<Widget>[
          Row(
            children: <Widget>[
              for (var c = 0; c < rows[r].length; c++) ...<Widget>[
                Expanded(
                  child: _buildKeypadKey(rows[r][c], mode),
                ),
                if (c < rows[r].length - 1) const SizedBox(width: 10),
              ],
            ],
          ),
          if (r < rows.length - 1) const SizedBox(height: 10),
        ],
        if (mode == ParentGateChallengeMode.mathFallback) ...<Widget>[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TactileGameButton(
              key: const ValueKey<String>('parent_gate_math_submit_btn'),
              onPressed: _verifyMath,
              debounceDuration: Duration.zero,
              backgroundColor: StudyBuddyColors.forestEmerald,
              shadowColor: StudyBuddyColors.forestDeep,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.check_circle_rounded, size: 22),
                  SizedBox(width: 8),
                  Text('确认验证'),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildKeypadKey(String token, ParentGateChallengeMode mode) {
    if (token == 'C') {
      return TactileGameButton(
        key: const ValueKey<String>('parent_gate_key_clear'),
        onPressed: () => _handleClear(mode),
        debounceDuration: Duration.zero,
        minHeight: StudyBuddyColors.minButtonHeight,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        backgroundColor: StudyBuddyColors.softParchment,
        shadowColor: StudyBuddyColors.outlineWarm,
        foregroundColor: StudyBuddyColors.inkSecondary,
        child: const Text('清空', style: TextStyle(fontSize: 16)),
      );
    }
    if (token == '⌫') {
      return TactileGameButton(
        key: const ValueKey<String>('parent_gate_key_backspace'),
        onPressed: () => _handleBackspace(mode),
        debounceDuration: Duration.zero,
        minHeight: StudyBuddyColors.minButtonHeight,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        backgroundColor: StudyBuddyColors.coralSoft,
        shadowColor: StudyBuddyColors.warmCoral,
        foregroundColor: StudyBuddyColors.coralDeep,
        semanticLabel: '退格',
        child: const Icon(Icons.backspace_outlined, size: 22),
      );
    }
    return TactileGameButton(
      key: ValueKey<String>('parent_gate_key_$token'),
      onPressed: () => _handleKeypadDigit(token, mode),
      debounceDuration: Duration.zero,
      minHeight: StudyBuddyColors.minButtonHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      backgroundColor: StudyBuddyColors.creamCanvas,
      shadowColor: StudyBuddyColors.outlineWarm,
      foregroundColor: StudyBuddyColors.inkPrimary,
      child: Text(
        token,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
      ),
    );
  }
}
