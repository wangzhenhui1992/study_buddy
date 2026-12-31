import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';
import 'interaction_label_size.dart';

const _labelStyle = TextStyle(
  fontSize: 17.5,
  fontWeight: FontWeight.w900,
  color: StudyBuddyColors.inkPrimary,
  height: 1.25,
);

/// Renders `matching_pairs` with two columns of >= 72dp tactile cards and soft
/// colorful cubic Bezier connecting arcs drawn via [CustomPainter].
/// Supports tap-left-then-right (or right-then-left) pairing and tapping any
/// paired card to undo and reconnect cleanly.
class MatchingPairsRenderer extends StatefulWidget {
  const MatchingPairsRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.isLockedCorrect,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.onPairChanged,
    this.sideBySide = false,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool isLockedCorrect;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onPairChanged;
  final bool sideBySide;

  @override
  State<MatchingPairsRenderer> createState() => _MatchingPairsRendererState();
}

class _MatchingPairsRendererState extends State<MatchingPairsRenderer> {
  static const double _minCardHeight = 76.0;
  static const double _rowGap = 12.0;

  static const List<Color> _arcColors = <Color>[
    StudyBuddyColors.forestEmerald,
    StudyBuddyColors.skyDeep,
    StudyBuddyColors.warmCoral,
    StudyBuddyColors.lavenderDeep,
    StudyBuddyColors.starlightDeep,
  ];

  final Map<String, String> _connections = <String, String>{};
  String? _selectedLeftId;
  String? _selectedRightId;

  @override
  void didUpdateWidget(covariant MatchingPairsRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _connections.clear();
      _selectedLeftId = null;
      _selectedRightId = null;
    }
  }

  List<MatchingPair> _displayRightOrder(List<MatchingPair> pairs) {
    if (pairs.length <= 2) {
      return pairs;
    }
    // Deterministic non-trivial permutation so matching arcs visually cross.
    final result = <MatchingPair>[];
    for (var i = 1; i < pairs.length; i += 2) {
      result.add(pairs[i]);
    }
    for (var i = 0; i < pairs.length; i += 2) {
      result.add(pairs[i]);
    }
    return result;
  }

  Color _colorForLeftId(String leftId, List<MatchingPair> pairs) {
    final idx = pairs.indexWhere((p) => p.leftId == leftId);
    final safeIdx = idx < 0 ? 0 : idx;
    return _arcColors[safeIdx % _arcColors.length];
  }

  String? _pairedLeftForRight(String rightId) {
    for (final entry in _connections.entries) {
      if (entry.value == rightId) {
        return entry.key;
      }
    }
    return null;
  }

  void _tapLeft(String leftId) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      if (_selectedRightId != null) {
        final rightId = _selectedRightId!;
        _connections.removeWhere((_, r) => r == rightId);
        _connections[leftId] = rightId;
        _selectedLeftId = null;
        _selectedRightId = null;
      } else if (_connections.containsKey(leftId) && _selectedLeftId == null) {
        // Tapping an already-connected card disconnects it so the child can redo.
        _connections.remove(leftId);
      } else if (_selectedLeftId == leftId) {
        _selectedLeftId = null;
      } else {
        _selectedLeftId = leftId;
      }
    });
    widget.onPairChanged?.call();
  }

  void _tapRight(String rightId) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      if (_selectedLeftId != null) {
        final leftId = _selectedLeftId!;
        _connections.removeWhere((_, r) => r == rightId);
        _connections[leftId] = rightId;
        _selectedLeftId = null;
        _selectedRightId = null;
      } else {
        final existingLeft = _pairedLeftForRight(rightId);
        if (existingLeft != null && _selectedRightId == null) {
          _connections.remove(existingLeft);
        } else if (_selectedRightId == rightId) {
          _selectedRightId = null;
        } else {
          _selectedRightId = rightId;
        }
      }
    });
    widget.onPairChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final pairs = widget.question.interaction.pairs;
    final rightPairs = _displayRightOrder(pairs);
    final allConnected =
        pairs.isNotEmpty && _connections.length == pairs.length;

    final instruction = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: StudyBuddyColors.lavenderTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StudyBuddyColors.lavenderSoft, width: 1.5),
      ),
      child: Text(
        widget.sideBySide
            ? widget.isLockedCorrect
                  ? '全部连好啦！'
                  : '左右各点一张卡片\n再点一次可撤回\n已连 ${_connections.length}/${pairs.length} 对'
            : '点左边再点右边连成好朋友（点已连卡片可撤销）· 已连 ${_connections.length}/${pairs.length} 对',
        textAlign: widget.sideBySide ? TextAlign.center : TextAlign.start,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: StudyBuddyColors.lavenderDeep,
        ),
      ),
    );
    final board = LayoutBuilder(
      builder: (context, constraints) {
        final laneWidth = math.min(
          96.0,
          math.max(52.0, constraints.maxWidth * 0.14),
        );
        final colWidth = (constraints.maxWidth - laneWidth) / 2;
        // The painter connects row centres. Measure both columns and keep
        // a shared row height even after shuffling or selecting a card.
        var cardHeight = widget.sideBySide
            ? StudyBuddyColors.minAnswerCardHeight
            : _minCardHeight;
        for (final pair in pairs) {
          for (final (label, media) in [
            (pair.leftLabel, pair.leftMedia),
            (pair.rightLabel, pair.rightMedia),
          ]) {
            // Horizontal padding, selected border, dot and gap use 61dp.
            final available = colWidth - 61 - (media == null ? 0 : 58);
            final size = interactionLabelSize(
              context,
              label,
              _labelStyle,
              maxWidth: math.max(1, available),
            );
            final contentHeight = math.max(
              size.height,
              media == null ? 0.0 : 48.0,
            );
            cardHeight = math.max(
              cardHeight,
              contentHeight.ceilToDouble() + 28,
            );
          }
        }
        final totalHeight = pairs.isEmpty
            ? cardHeight
            : pairs.length * cardHeight + (pairs.length - 1) * _rowGap;
        return SizedBox(
          height: totalHeight,
          child: Stack(
            children: <Widget>[
              // Center Bezier rainbow arc layer
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: ValueKey<String>(
                      'match_arcs_${widget.question.questionId}',
                    ),
                    painter: _MatchingArcsPainter(
                      leftPairs: pairs,
                      rightPairs: rightPairs,
                      connections: Map<String, String>.from(_connections),
                      leftColumnRightX: colWidth,
                      rightColumnLeftX: colWidth + laneWidth,
                      cardHeight: cardHeight,
                      rowGap: _rowGap,
                      colors: _arcColors,
                      isSolved: widget.isLockedCorrect,
                    ),
                  ),
                ),
              ),
              // Left & Right columns
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: colWidth,
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < pairs.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(height: _rowGap),
                          _buildLeftCard(pairs[i], pairs, cardHeight),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: laneWidth),
                  SizedBox(
                    width: colWidth,
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < rightPairs.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(height: _rowGap),
                          _buildRightCard(rightPairs[i], pairs, cardHeight),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    final actions = <Widget>[
      if ((widget.sideBySide || _connections.isNotEmpty) &&
          !widget.isLockedCorrect) ...<Widget>[
        TactileGameButton(
          key: ValueKey<String>(
            'match_clear_btn_${widget.question.questionId}',
          ),
          onPressed: _connections.isEmpty
              ? null
              : () {
                  setState(() {
                    _connections.clear();
                    _selectedLeftId = null;
                    _selectedRightId = null;
                  });
                },
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          debounceDuration: Duration.zero,
          child: const Text('全部重连'),
        ),
        const SizedBox(width: 12, height: 12),
      ],
      TactileGameButton(
        key: ValueKey<String>('match_submit_btn_${widget.question.questionId}'),
        onPressed: (!widget.isLockedCorrect && allConnected)
            ? () =>
                  widget.onSubmitAnswer(Map<String, String>.from(_connections))
            : null,
        minHeight: StudyBuddyColors.minButtonHeight,
        minWidth: 164,
        padding: widget.sideBySide
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        backgroundColor: StudyBuddyColors.forestEmerald,
        shadowColor: StudyBuddyColors.forestDeep,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.link_rounded, size: 22),
            SizedBox(width: 6),
            Text('连好确认'),
          ],
        ),
      ),
    ];
    if (widget.sideBySide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: board),
          const SizedBox(width: StudyBuddyColors.minTouchSpacing),
          SizedBox(
            width: 166,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                instruction,
                if (!widget.isLockedCorrect) ...[
                  const SizedBox(height: 12),
                  ...actions,
                ],
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: Alignment.centerLeft, child: instruction),
        const SizedBox(height: 12),
        board,
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
      ],
    );
  }

  Widget _buildLeftCard(
    MatchingPair pair,
    List<MatchingPair> allPairs,
    double height,
  ) {
    final isSelected = _selectedLeftId == pair.leftId;
    final isConnected = _connections.containsKey(pair.leftId);
    final accent = _colorForLeftId(pair.leftId, allPairs);

    return SizedBox(
      height: height,
      child: _MatchEndpointCard(
        cardKey: ValueKey<String>(
          'match_left_${widget.question.questionId}_${pair.leftId}',
        ),
        label: pair.leftLabel,
        media: pair.leftMedia,
        packRootPath: widget.packRootPath,
        packLocation: widget.packLocation,
        isSelected: isSelected,
        isConnected: isConnected,
        isLockedCorrect: widget.isLockedCorrect,
        accentColor: accent,
        dotOnRight: true,
        onTap: () => _tapLeft(pair.leftId),
      ),
    );
  }

  Widget _buildRightCard(
    MatchingPair pair,
    List<MatchingPair> allPairs,
    double height,
  ) {
    final pairedLeft = _pairedLeftForRight(pair.rightId);
    final isSelected = _selectedRightId == pair.rightId;
    final isConnected = pairedLeft != null;
    final accent = pairedLeft != null
        ? _colorForLeftId(pairedLeft, allPairs)
        : StudyBuddyColors.skyDeep;

    return SizedBox(
      height: height,
      child: _MatchEndpointCard(
        cardKey: ValueKey<String>(
          'match_right_${widget.question.questionId}_${pair.rightId}',
        ),
        label: pair.rightLabel,
        media: pair.rightMedia,
        packRootPath: widget.packRootPath,
        packLocation: widget.packLocation,
        isSelected: isSelected,
        isConnected: isConnected,
        isLockedCorrect: widget.isLockedCorrect,
        accentColor: accent,
        dotOnRight: false,
        onTap: () => _tapRight(pair.rightId),
      ),
    );
  }
}

class _MatchEndpointCard extends StatelessWidget {
  const _MatchEndpointCard({
    required this.cardKey,
    required this.label,
    required this.media,
    required this.packRootPath,
    this.packLocation,
    required this.isSelected,
    required this.isConnected,
    required this.isLockedCorrect,
    required this.accentColor,
    required this.dotOnRight,
    required this.onTap,
  });

  final Key cardKey;
  final String label;
  final MediaRef? media;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool isSelected;
  final bool isConnected;
  final bool isLockedCorrect;
  final Color accentColor;
  final bool dotOnRight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color borderColor;
    if (isLockedCorrect && isConnected) {
      bgColor = StudyBuddyColors.forestSoft;
      borderColor = StudyBuddyColors.forestEmerald;
    } else if (isSelected) {
      bgColor = StudyBuddyColors.starlightSoft;
      borderColor = StudyBuddyColors.starlightGold;
    } else if (isConnected) {
      bgColor = accentColor.withAlpha(28);
      borderColor = accentColor;
    } else {
      bgColor = StudyBuddyColors.warmPaper;
      borderColor = StudyBuddyColors.outlineWarm;
    }

    final dot = Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: isConnected || isSelected
            ? accentColor
            : StudyBuddyColors.softParchment,
        shape: BoxShape.circle,
        border: Border.all(
          color: isConnected || isSelected
              ? Colors.white
              : StudyBuddyColors.outlineWarm,
          width: 2.5,
        ),
      ),
    );

    return GestureDetector(
      key: cardKey,
      behavior: HitTestBehavior.opaque,
      onTap: isLockedCorrect ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: isSelected ? 3.2 : 2.5),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: isConnected
                  ? accentColor.withAlpha(70)
                  : StudyBuddyColors.warmSand,
              offset: const Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            if (!dotOnRight) ...<Widget>[dot, const SizedBox(width: 10)],
            if (media != null) ...<Widget>[
              PackArtworkView(
                mediaRef: media,
                fallbackKey: media!.path,
                packRootPath: packRootPath,
                packLocation: packLocation,
                width: 48,
                height: 48,
                borderRadius: 10,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(label, style: _labelStyle)),
            if (dotOnRight) ...<Widget>[const SizedBox(width: 10), dot],
          ],
        ),
      ),
    );
  }
}

class _MatchingArcsPainter extends CustomPainter {
  const _MatchingArcsPainter({
    required this.leftPairs,
    required this.rightPairs,
    required this.connections,
    required this.leftColumnRightX,
    required this.rightColumnLeftX,
    required this.cardHeight,
    required this.rowGap,
    required this.colors,
    required this.isSolved,
  });

  final List<MatchingPair> leftPairs;
  final List<MatchingPair> rightPairs;
  final Map<String, String> connections;
  final double leftColumnRightX;
  final double rightColumnLeftX;
  final double cardHeight;
  final double rowGap;
  final List<Color> colors;
  final bool isSolved;

  @override
  void paint(Canvas canvas, Size size) {
    final stride = cardHeight + rowGap;
    final dx = (rightColumnLeftX - leftColumnRightX) * 0.55;

    for (var i = 0; i < leftPairs.length; i++) {
      final leftId = leftPairs[i].leftId;
      final rightId = connections[leftId];
      if (rightId == null) {
        continue;
      }
      final rightIdx = rightPairs.indexWhere((p) => p.rightId == rightId);
      if (rightIdx < 0) {
        continue;
      }

      final start = Offset(leftColumnRightX - 2, i * stride + cardHeight * 0.5);
      final end = Offset(
        rightColumnLeftX + 2,
        rightIdx * stride + cardHeight * 0.5,
      );
      final color = isSolved
          ? StudyBuddyColors.forestEmerald
          : colors[i % colors.length];

      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(start.dx + dx, start.dy, end.dx - dx, end.dy, end.dx, end.dy);

      // Soft cream halo underneath arc
      canvas.drawPath(
        path,
        Paint()
          ..color = StudyBuddyColors.warmPaper.withAlpha(220)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9.0
          ..strokeCap = StrokeCap.round,
      );

      // Vibrant pastel ribbon curve
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.8
          ..strokeCap = StrokeCap.round,
      );

      // Sparkle midpoint dot
      final midX = (start.dx + end.dx) * 0.5;
      final midY = (start.dy + end.dy) * 0.5;
      canvas.drawCircle(
        Offset(midX, midY),
        4.5,
        Paint()..color = StudyBuddyColors.starlightGold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MatchingArcsPainter oldDelegate) {
    return oldDelegate.connections.length != connections.length ||
        oldDelegate.cardHeight != cardHeight ||
        oldDelegate.isSolved != isSolved ||
        oldDelegate.leftColumnRightX != leftColumnRightX ||
        oldDelegate.rightColumnLeftX != rightColumnLeftX ||
        !_mapsEqual(oldDelegate.connections, connections);
  }

  bool _mapsEqual(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }
}
