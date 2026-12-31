import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/dungeon/dungeon.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';
import 'interaction_label_size.dart';

/// Renders `spot_and_tap` on an interactive picture-book scene canvas.
/// Converts tap local positions into `(x_pct, y_pct)` percentages and resolves
/// hits via [QuestionEvaluator.hitTestHotspot], displaying soft glowing rings
/// and label badges with zero overflow on `1024x600`.
class SpotAndTapRenderer extends StatefulWidget {
  const SpotAndTapRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.isLockedCorrect,
    required this.lastWasWrong,
    required this.onSubmitAnswer,
    this.onHotspotTap,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool isLockedCorrect;
  final bool lastWasWrong;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onHotspotTap;

  @override
  State<SpotAndTapRenderer> createState() => _SpotAndTapRendererState();
}

class _SpotAndTapRendererState extends State<SpotAndTapRenderer> {
  static const _caption = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w900,
    height: 1.25,
    color: StudyBuddyColors.inkPrimary,
  );
  final QuestionEvaluator _evaluator = const QuestionEvaluator();
  final Set<String> _selectedHotspotIds = <String>{};
  String? _statusMessage;

  @override
  void didUpdateWidget(covariant SpotAndTapRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _selectedHotspotIds.clear();
      _statusMessage = null;
    }
  }

  void _toggleHotspot(TapHotspot hotspot) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      if (_selectedHotspotIds.contains(hotspot.hotspotId)) {
        _selectedHotspotIds.remove(hotspot.hotspotId);
        _statusMessage = '取消了「${hotspot.label}」，还可以继续点选。';
      } else {
        _selectedHotspotIds.add(hotspot.hotspotId);
        _statusMessage = '找到啦：「${hotspot.label}」！';
      }
    });
    widget.onHotspotTap?.call();
  }

  void _handleCanvasTap(TapUpDetails details, Size canvasSize) {
    if (widget.isLockedCorrect ||
        canvasSize.width <= 0 ||
        canvasSize.height <= 0) {
      return;
    }
    final xPct = (details.localPosition.dx / canvasSize.width * 100.0).clamp(
      0.0,
      100.0,
    );
    final yPct = (details.localPosition.dy / canvasSize.height * 100.0).clamp(
      0.0,
      100.0,
    );
    final hit = _evaluator.hitTestHotspot(
      widget.question,
      tapXPct: xPct,
      tapYPct: yPct,
    );
    if (hit != null) {
      _toggleHotspot(hit);
    } else {
      setState(() {
        _statusMessage = '这里空空的哦，再仔细点一点图画里发亮的小圈吧！';
      });
    }
  }

  Rect _targetBounds(TapHotspot hotspot, Size size) {
    final radius = (size.shortestSide * hotspot.radiusPct / 100).clamp(
      32.0,
      56.0,
    );
    double centre(double extent, double pct) => (extent * pct / 100).clamp(
      radius + 4,
      math.max(radius + 4, extent - radius - 4),
    );
    return Rect.fromCircle(
      center: Offset(
        centre(size.width, hotspot.xPct),
        centre(size.height, hotspot.yPct),
      ),
      radius: radius,
    );
  }

  /// Keep short labels at their authored coordinates. When text or targets
  /// would collide, switch the entire set to a readable, equally weighted grid.
  bool _needsGrid(List<TapHotspot> spots, List<Rect> bounds) {
    for (var i = 0; i < spots.length; i++) {
      final size = interactionLabelSize(context, spots[i].label, _caption);
      // Padding and selected border use 15dp. The star takes another 22dp.
      if (size.width > bounds[i].width - 15 ||
          size.height > bounds[i].height - 37 ||
          bounds
              .take(i)
              .any(
                bounds[i].inflate(StudyBuddyColors.minTouchSpacing).overlaps,
              )) {
        return true;
      }
    }
    return false;
  }

  Widget _buildGrid(List<TapHotspot> spots, double width) {
    const gap = StudyBuddyColors.minTouchSpacing;
    final columns = width >= 460 && spots.length > 1 ? 2 : 1;
    final tileWidth = ((width - gap * (columns - 1)) / columns).floorToDouble();
    return Wrap(
      key: ValueKey('spot_grid_${widget.question.questionId}'),
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final spot in spots)
          SizedBox(width: tileWidth, child: _buildGridCard(spot)),
      ],
    );
  }

  Widget _buildGridCard(TapHotspot spot) {
    final selected = _selectedHotspotIds.contains(spot.hotspotId);
    return Semantics(
      selected: selected,
      child: AnswerOptionCard(
        key: ValueKey(
          'spot_hotspot_${widget.question.questionId}_${spot.hotspotId}',
        ),
        visualState: !selected
            ? AnswerCardVisualState.idle
            : widget.isLockedCorrect
            ? AnswerCardVisualState.correct
            : AnswerCardVisualState.selected,
        enabled: !widget.isLockedCorrect,
        debounceDuration: Duration.zero,
        onTap: () => _toggleHotspot(spot),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.star_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 28,
              color: selected
                  ? StudyBuddyColors.starlightDeep
                  : StudyBuddyColors.skyDeep,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                spot.label,
                style: const TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hotspots = widget.question.interaction.hotspots;
    final canSubmit = !widget.isLockedCorrect && _selectedHotspotIds.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Interactive picture-book canvas
        LayoutBuilder(
          builder: (context, constraints) {
            final canvasWidth = constraints.maxWidth;
            const canvasHeight = 200.0;
            final size = Size(canvasWidth, canvasHeight);
            final bounds = [
              for (final spot in hotspots) _targetBounds(spot, size),
            ];
            final grid = _needsGrid(hotspots, bounds);
            final picture = PackArtworkView(
              mediaRef: widget.question.prompt.media,
              fallbackKey:
                  widget.question.prompt.media?.path ??
                  widget.question.questionId,
              packRootPath: widget.packRootPath,
              packLocation: widget.packLocation,
              borderRadius: 0,
            );
            if (grid) {
              return Column(
                key: ValueKey('spot_canvas_${widget.question.questionId}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.question.prompt.media?.isReady ?? false) ...[
                    SizedBox(height: canvasHeight, child: picture),
                    const SizedBox(height: 12),
                  ],
                  _buildGrid(hotspots, canvasWidth),
                ],
              );
            }

            return Container(
              height: canvasHeight,
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: widget.isLockedCorrect
                      ? StudyBuddyColors.forestEmerald
                      : StudyBuddyColors.outlineWarm,
                  width: 2.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19.5),
                child: GestureDetector(
                  key: ValueKey<String>(
                    'spot_canvas_${widget.question.questionId}',
                  ),
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => _handleCanvasTap(
                    details,
                    Size(canvasWidth, canvasHeight),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      picture,
                      // Subtle hotspot rings & selected highlight badges
                      for (var i = 0; i < hotspots.length; i++)
                        _buildHotspotOverlay(
                          hotspot: hotspots[i],
                          bounds: bounds[i],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.softParchment,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: StudyBuddyColors.outlineWarm,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  _statusMessage ??
                      '点选目标，再点一次可取消（已选 ${_selectedHotspotIds.length} 处）',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            TactileGameButton(
              key: ValueKey<String>(
                'spot_submit_btn_${widget.question.questionId}',
              ),
              onPressed: canSubmit
                  ? () => widget.onSubmitAnswer(_selectedHotspotIds.toList())
                  : null,
              minHeight: StudyBuddyColors.minButtonHeight,
              minWidth: 156,
              backgroundColor: StudyBuddyColors.forestEmerald,
              shadowColor: StudyBuddyColors.forestDeep,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.touch_app_rounded, size: 22),
                  SizedBox(width: 6),
                  Text('点好确认'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHotspotOverlay({
    required TapHotspot hotspot,
    required Rect bounds,
  }) {
    final isSelected = _selectedHotspotIds.contains(hotspot.hotspotId);
    return Positioned.fromRect(
      rect: bounds,
      child: GestureDetector(
        key: ValueKey<String>(
          'spot_hotspot_${widget.question.questionId}_${hotspot.hotspotId}',
        ),
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggleHotspot(hotspot),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected
                ? (widget.isLockedCorrect
                      ? StudyBuddyColors.forestEmerald.withAlpha(85)
                      : StudyBuddyColors.starlightGold.withAlpha(90))
                : StudyBuddyColors.warmPaper.withAlpha(95),
            border: Border.all(
              color: isSelected
                  ? (widget.isLockedCorrect
                        ? StudyBuddyColors.forestEmerald
                        : StudyBuddyColors.starlightDeep)
                  : StudyBuddyColors.starlightGold.withAlpha(190),
              width: isSelected ? 3.5 : 2,
            ),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isSelected
                    ? Icons.star_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: isSelected ? 22 : 18,
                color: isSelected
                    ? StudyBuddyColors.starlightDeep
                    : StudyBuddyColors.inkPrimary.withAlpha(170),
              ),
              Text(hotspot.label, textAlign: TextAlign.center, style: _caption),
            ],
          ),
        ),
      ),
    );
  }
}
