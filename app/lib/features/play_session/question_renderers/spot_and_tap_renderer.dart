import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/dungeon/dungeon.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';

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
        _statusMessage = '取消了「${hotspot.label}」，可以继续点选画面目标！';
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
    final xPct = (details.localPosition.dx / canvasSize.width * 100.0)
        .clamp(0.0, 100.0);
    final yPct = (details.localPosition.dy / canvasSize.height * 100.0)
        .clamp(0.0, 100.0);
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
            final shortest = math.min(canvasWidth, canvasHeight);

            return Container(
              height: canvasHeight,
              decoration: BoxDecoration(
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
                      PackArtworkView(
                        mediaRef: widget.question.prompt.media,
                        fallbackKey: widget.question.prompt.media?.path ??
                            widget.question.questionId,
                        packRootPath: widget.packRootPath,
                        packLocation: widget.packLocation,
                        borderRadius: 0,
                      ),
                      // Subtle hotspot rings & selected highlight badges
                      for (final hotspot in hotspots)
                        _buildHotspotOverlay(
                          hotspot: hotspot,
                          canvasWidth: canvasWidth,
                          canvasHeight: canvasHeight,
                          shortestSide: shortest,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      '在图画上点出目标位置（已选中 ${_selectedHotspotIds.length} 处）',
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
    required double canvasWidth,
    required double canvasHeight,
    required double shortestSide,
  }) {
    final isSelected = _selectedHotspotIds.contains(hotspot.hotspotId);
    final radiusPx =
        (shortestSide * (hotspot.radiusPct / 100.0)).clamp(28.0, 56.0);
    final diameter = radiusPx * 2;
    final left = (canvasWidth * (hotspot.xPct / 100.0) - radiusPx)
        .clamp(4.0, math.max(4.0, canvasWidth - diameter - 4.0))
        .toDouble();
    final top = (canvasHeight * (hotspot.yPct / 100.0) - radiusPx)
        .clamp(4.0, math.max(4.0, canvasHeight - diameter - 4.0))
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      width: diameter,
      height: diameter,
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
              Text(
                hotspot.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
