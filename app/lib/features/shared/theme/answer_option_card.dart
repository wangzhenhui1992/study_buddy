import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'study_buddy_theme.dart';

enum AnswerCardVisualState {
  idle,
  selected,
  correct,
  gentleRetry,
}

/// Large tactile answer card (>= 72dp tall) with 300ms rapid-tap debounce,
/// spring press feedback, and gentle +/-6dp horizontal wiggle on retry.
class AnswerOptionCard extends StatefulWidget {
  const AnswerOptionCard({
    super.key,
    required this.onTap,
    required this.child,
    this.visualState = AnswerCardVisualState.idle,
    this.badgeText,
    this.minHeight = StudyBuddyColors.minAnswerCardHeight,
    this.enabled = true,
    this.shakeNonce = 0,
    this.debounceDuration = const Duration(milliseconds: 300),
  });

  final VoidCallback? onTap;
  final Widget child;
  final AnswerCardVisualState visualState;
  final String? badgeText;
  final double minHeight;
  final bool enabled;
  final int shakeNonce;
  final Duration debounceDuration;

  @override
  State<AnswerOptionCard> createState() => _AnswerOptionCardState();
}

class _AnswerOptionCardState extends State<AnswerOptionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeController;
  bool _isPressed = false;
  bool _isDebouncing = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant AnswerOptionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeNonce != oldWidget.shakeNonce && widget.shakeNonce > 0) {
      unawaited(_shakeController.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _shakeController.dispose();
    super.dispose();
  }

  void _handleTap() {
    final cb = widget.onTap;
    if (!widget.enabled || cb == null || _isDebouncing) {
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    if (widget.debounceDuration > Duration.zero) {
      _isDebouncing = true;
      _debounceTimer?.cancel();
      _debounceTimer = Timer(widget.debounceDuration, () {
        _isDebouncing = false;
      });
    }
    cb();
  }

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color border;
    final Color shadow;
    final Color badgeBg;
    final Color badgeFg;

    switch (widget.visualState) {
      case AnswerCardVisualState.idle:
        bg = StudyBuddyColors.warmPaper;
        border = StudyBuddyColors.outlineWarm;
        shadow = StudyBuddyColors.warmSand;
        badgeBg = StudyBuddyColors.softParchment;
        badgeFg = StudyBuddyColors.inkPrimary;
      case AnswerCardVisualState.selected:
        bg = StudyBuddyColors.skySoft;
        border = StudyBuddyColors.skyBlue;
        shadow = StudyBuddyColors.skyDeep;
        badgeBg = StudyBuddyColors.skyBlue;
        badgeFg = Colors.white;
      case AnswerCardVisualState.correct:
        bg = StudyBuddyColors.forestSoft;
        border = StudyBuddyColors.forestEmerald;
        shadow = StudyBuddyColors.forestDeep;
        badgeBg = StudyBuddyColors.forestEmerald;
        badgeFg = Colors.white;
      case AnswerCardVisualState.gentleRetry:
        bg = StudyBuddyColors.gentleRetryBg;
        border = StudyBuddyColors.gentleRetryBorder;
        shadow = const Color(0xFFD98A42);
        badgeBg = StudyBuddyColors.gentleRetryBorder;
        badgeFg = Colors.white;
    }

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        final double t = _shakeController.value;
        final double dx = t == 0 || t == 1
            ? 0
            : math.sin(t * math.pi * 4) * 6.0 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (widget.enabled && widget.onTap != null) {
            setState(() => _isPressed = true);
          }
        },
        onTapUp: (_) {
          if (_isPressed) {
            setState(() => _isPressed = false);
          }
        },
        onTapCancel: () {
          if (_isPressed) {
            setState(() => _isPressed = false);
          }
        },
        onTap: widget.enabled ? _handleTap : null,
        child: AnimatedScale(
          scale: _isPressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.minHeight),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border, width: 2.5),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: shadow,
                    offset: Offset(0, _isPressed ? 2 : 4),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  if (widget.badgeText != null) ...<Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        widget.badgeText!,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: badgeFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: widget.child),
                  if (widget.visualState == AnswerCardVisualState.correct)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(
                        Icons.star_rounded,
                        color: StudyBuddyColors.starlightGold,
                        size: 28,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
