import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'study_buddy_theme.dart';

/// Candy-block tactile 3D button with thick bottom lip, bouncy press feedback,
/// >= 56dp kid-safe touch target, and built-in 300ms rapid-tap debounce.
class TactileGameButton extends StatefulWidget {
  const TactileGameButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.backgroundColor = StudyBuddyColors.forestEmerald,
    this.shadowColor = StudyBuddyColors.forestDeep,
    this.foregroundColor = Colors.white,
    this.borderColor,
    this.minHeight = StudyBuddyColors.minButtonHeight,
    this.minWidth = StudyBuddyColors.minButtonHeight,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    this.debounceDuration = const Duration(milliseconds: 300),
    this.enableHaptic = true,
    this.semanticLabel,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Color backgroundColor;
  final Color shadowColor;
  final Color foregroundColor;
  final Color? borderColor;
  final double minHeight;
  final double minWidth;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Duration debounceDuration;
  final bool enableHaptic;
  final String? semanticLabel;

  @override
  State<TactileGameButton> createState() => _TactileGameButtonState();
}

class _TactileGameButtonState extends State<TactileGameButton> {
  bool _isPressed = false;
  bool _isDebouncing = false;
  Timer? _debounceTimer;

  bool get _isInteractive => widget.onPressed != null;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails _) {
    if (!_isInteractive) {
      return;
    }
    setState(() {
      _isPressed = true;
    });
  }

  void _handleTapCancel() {
    if (_isPressed) {
      setState(() {
        _isPressed = false;
      });
    }
  }

  void _handleTapUp(TapUpDetails _) {
    if (_isPressed) {
      setState(() {
        _isPressed = false;
      });
    }
  }

  void _handleTap() {
    final callback = widget.onPressed;
    if (callback == null || _isDebouncing) {
      return;
    }

    if (widget.enableHaptic) {
      unawaited(HapticFeedback.lightImpact());
    }

    if (widget.debounceDuration > Duration.zero) {
      _isDebouncing = true;
      _debounceTimer?.cancel();
      _debounceTimer = Timer(widget.debounceDuration, () {
        _isDebouncing = false;
      });
    }

    callback();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBg = _isInteractive
        ? widget.backgroundColor
        : StudyBuddyColors.warmSand;
    final effectiveShadow = _isInteractive
        ? widget.shadowColor
        : StudyBuddyColors.outlineWarm;
    final effectiveFg = _isInteractive
        ? widget.foregroundColor
        : StudyBuddyColors.inkSecondary;

    final double pressDepth = _isPressed ? 3.0 : 0.0;
    final double lipThickness = _isPressed ? 2.0 : 5.0;

    final buttonBody = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      onTap: _isInteractive ? _handleTap : null,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutBack,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: widget.minHeight,
            minWidth: widget.minWidth,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            margin: EdgeInsets.only(top: pressDepth, bottom: 5.0 - pressDepth),
            padding: widget.padding,
            decoration: BoxDecoration(
              color: effectiveBg,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: widget.borderColor ?? effectiveShadow.withAlpha(110),
                width: 2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: effectiveShadow,
                  offset: Offset(0, lipThickness),
                  blurRadius: 0,
                ),
              ],
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: effectiveFg,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
              child: IconTheme.merge(
                data: IconThemeData(color: effectiveFg, size: 22),
                child: Center(
                  widthFactor: 1.0,
                  heightFactor: 1.0,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.semanticLabel,
      child: buttonBody,
    );
  }
}
