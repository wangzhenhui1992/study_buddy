import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';
import 'choice_renderers.dart';

/// Renders `sorting_buckets` in kid-friendly DUAL MODE:
/// 1. Tap-to-assign: tap an item card to select, then tap a target bucket.
/// 2. Drag-and-drop: drag any item card into a `DragTarget` bucket expanded
///    with a `+16dp` magnetic capture zone around the bucket edge.
/// Items placed inside a bucket can be tapped at any time to return them.
class SortingBucketsRenderer extends StatefulWidget {
  const SortingBucketsRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.isLockedCorrect,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.onAssignmentChanged,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool isLockedCorrect;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onAssignmentChanged;

  @override
  State<SortingBucketsRenderer> createState() => _SortingBucketsRendererState();
}

class _SortingBucketsRendererState extends State<SortingBucketsRenderer> {
  final Map<String, String> _assignments = <String, String>{};
  String? _selectedItemId;

  @override
  void didUpdateWidget(covariant SortingBucketsRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _assignments.clear();
      _selectedItemId = null;
    }
  }

  void _assignItemToBucket(String itemId, String bucketId) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      _assignments[itemId] = bucketId;
      if (_selectedItemId == itemId) {
        _selectedItemId = null;
      }
    });
    widget.onAssignmentChanged?.call();
  }

  void _removeAssignment(String itemId) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      _assignments.remove(itemId);
    });
    widget.onAssignmentChanged?.call();
  }

  void _toggleSelectItem(String itemId) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      _selectedItemId = _selectedItemId == itemId ? null : itemId;
    });
    widget.onAssignmentChanged?.call();
  }

  ({Color bg, Color border, Color badge, IconData icon}) _bucketStyle(
    SortingBucket bucket,
    int index,
  ) {
    final text = '${bucket.bucketId} ${bucket.label}'.toLowerCase();
    if (text.contains('wet') || text.contains('湿') || text.contains('棕')) {
      return (
        bg: const Color(0xFFF6EBE0),
        border: StudyBuddyColors.barkBrown,
        badge: StudyBuddyColors.barkBrown,
        icon: Icons.compost_rounded,
      );
    }
    if (text.contains('recycl') || text.contains('回收') || text.contains('蓝')) {
      return (
        bg: StudyBuddyColors.skySoft,
        border: StudyBuddyColors.skyDeep,
        badge: StudyBuddyColors.skyDeep,
        icon: Icons.recycling_rounded,
      );
    }
    if (text.contains('harm') || text.contains('有害') || text.contains('红')) {
      return (
        bg: StudyBuddyColors.coralSoft,
        border: StudyBuddyColors.coralDeep,
        badge: StudyBuddyColors.coralDeep,
        icon: Icons.warning_amber_rounded,
      );
    }
    const fallbacks = <({Color bg, Color border, Color badge, IconData icon})>[
      (
        bg: StudyBuddyColors.forestSoft,
        border: StudyBuddyColors.forestEmerald,
        badge: StudyBuddyColors.forestEmerald,
        icon: Icons.inventory_2_rounded,
      ),
      (
        bg: StudyBuddyColors.lavenderTint,
        border: StudyBuddyColors.lavenderDeep,
        badge: StudyBuddyColors.lavenderDeep,
        icon: Icons.category_rounded,
      ),
      (
        bg: StudyBuddyColors.starlightSoft,
        border: StudyBuddyColors.starlightDeep,
        badge: StudyBuddyColors.starlightDeep,
        icon: Icons.stars_rounded,
      ),
    ];
    return fallbacks[index % fallbacks.length];
  }

  @override
  Widget build(BuildContext context) {
    final buckets = widget.question.interaction.buckets;
    final items = widget.question.interaction.bucketItems;
    final unsortedItems = items
        .where((item) => !_assignments.containsKey(item.itemId))
        .toList();
    final allPlaced = items.isNotEmpty && _assignments.length == items.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Helper instruction pill
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _selectedItemId != null
                      ? StudyBuddyColors.starlightSoft
                      : StudyBuddyColors.forestSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedItemId != null
                        ? StudyBuddyColors.starlightGold
                        : StudyBuddyColors.forestLeaf,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  _selectedItemId != null
                      ? '已选中物品！点下面的分类桶放进去吧（也可直接拖进桶里）'
                      : '点选物品再点分类桶，或直接把物品拖进下面的桶里！已分类 ${_assignments.length}/${items.length}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Unsorted items tray
        if (unsortedItems.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = computeResponsiveCardWidth(
                maxWidth: constraints.maxWidth,
                itemCount: unsortedItems.length,
                spacing: 12,
                maxColumns: 4,
                minItemWidth: 212,
              );
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final item in unsortedItems)
                    SizedBox(
                      width: cardWidth,
                      child: _buildDraggableItemCard(item),
                    ),
                ],
              );
            },
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: StudyBuddyColors.forestSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: StudyBuddyColors.forestLeaf,
                width: 1.8,
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.check_circle_rounded,
                  color: StudyBuddyColors.forestEmerald,
                  size: 22,
                ),
                SizedBox(width: 8),
                Text(
                  '全部物品都放进分类桶啦！点桶里的标签可以撤回调整哦',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.forestDeep,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        // Target buckets with +16dp magnetic DragTarget zone
        LayoutBuilder(
          builder: (context, constraints) {
            final bucketWidth = computeResponsiveCardWidth(
              maxWidth: constraints.maxWidth,
              itemCount: buckets.length,
              spacing: 12,
              maxColumns: buckets.length <= 2 ? 2 : 3,
              minItemWidth: 230,
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (var i = 0; i < buckets.length; i++)
                  SizedBox(
                    width: bucketWidth,
                    child: _buildBucketTarget(
                      bucket: buckets[i],
                      index: i,
                      placedItems: items
                          .where(
                            (it) => _assignments[it.itemId] == buckets[i].bucketId,
                          )
                          .toList(),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            if (_assignments.isNotEmpty && !widget.isLockedCorrect) ...<Widget>[
              TactileGameButton(
                key: ValueKey<String>(
                  'sort_clear_btn_${widget.question.questionId}',
                ),
                onPressed: () {
                  setState(() {
                    _assignments.clear();
                    _selectedItemId = null;
                  });
                },
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: StudyBuddyColors.softParchment,
                shadowColor: StudyBuddyColors.warmSand,
                foregroundColor: StudyBuddyColors.inkPrimary,
                debounceDuration: Duration.zero,
                child: const Text('全部拿出'),
              ),
              const SizedBox(width: 12),
            ],
            TactileGameButton(
              key: ValueKey<String>(
                'sort_submit_btn_${widget.question.questionId}',
              ),
              onPressed: (!widget.isLockedCorrect && allPlaced)
                  ? () => widget.onSubmitAnswer(
                        Map<String, String>.from(_assignments),
                      )
                  : null,
              minHeight: StudyBuddyColors.minButtonHeight,
              minWidth: 164,
              backgroundColor: StudyBuddyColors.forestEmerald,
              shadowColor: StudyBuddyColors.forestDeep,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.check_circle_rounded, size: 22),
                  SizedBox(width: 6),
                  Text('分好确认'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDraggableItemCard(BucketItem item) {
    final isSelected = _selectedItemId == item.itemId;
    final card = AnswerOptionCard(
      key: ValueKey<String>(
        'sort_item_${widget.question.questionId}_${item.itemId}',
      ),
      visualState: isSelected
          ? AnswerCardVisualState.selected
          : AnswerCardVisualState.idle,
      enabled: !widget.isLockedCorrect,
      debounceDuration: Duration.zero,
      onTap: () => _toggleSelectItem(item.itemId),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (item.media != null) ...<Widget>[
            PackArtworkView(
              mediaRef: item.media,
              fallbackKey: item.media!.path,
              packRootPath: widget.packRootPath,
              packLocation: widget.packLocation,
              width: 44,
              height: 44,
              borderRadius: 10,
            ),
            const SizedBox(width: 8),
          ] else ...<Widget>[
            Icon(
              Icons.drag_indicator_rounded,
              size: 20,
              color: isSelected
                  ? StudyBuddyColors.skyDeep
                  : StudyBuddyColors.inkSecondary,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              item.label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.isLockedCorrect) {
      return card;
    }

    return Draggable<String>(
      data: item.itemId,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(minWidth: 140, maxWidth: 320, minHeight: 62),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.starlightSoft,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 3,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: StudyBuddyColors.warmSand,
                offset: Offset(0, 6),
                blurRadius: 8,
              ),
            ],
          ),
          child: Center(
            child: Text(
              item.label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }

  Widget _buildBucketTarget({
    required SortingBucket bucket,
    required int index,
    required List<BucketItem> placedItems,
  }) {
    final style = _bucketStyle(bucket, index);
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => !widget.isLockedCorrect,
      onAcceptWithDetails: (details) =>
          _assignItemToBucket(details.data, bucket.bucketId),
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        final isTapReady = _selectedItemId != null && !widget.isLockedCorrect;

        // +16dp magnetic capture padding around the visible bucket card
        return GestureDetector(
          key: ValueKey<String>(
            'sort_bucket_${widget.question.questionId}_${bucket.bucketId}',
          ),
          behavior: HitTestBehavior.opaque,
          onTap: isTapReady
              ? () => _assignItemToBucket(_selectedItemId!, bucket.bucketId)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: AnimatedScale(
              scale: isHovering ? 1.03 : 1.0,
              duration: const Duration(milliseconds: 120),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                constraints: const BoxConstraints(minHeight: 112),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isHovering ? StudyBuddyColors.starlightSoft : style.bg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: isHovering || isTapReady
                        ? StudyBuddyColors.starlightGold
                        : style.border,
                    width: isHovering || isTapReady ? 3.2 : 2.5,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: style.border.withAlpha(70),
                      offset: const Offset(0, 4),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: style.badge,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            style.icon,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            bucket.label,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(200),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${placedItems.length} 件',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: style.badge,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (placedItems.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(130),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: style.border.withAlpha(80),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          isTapReady ? '点这里放进来！' : '拖进或点选放进桶里',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: style.badge,
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final placed in placedItems)
                            GestureDetector(
                              key: ValueKey<String>(
                                'sort_placed_${widget.question.questionId}_${placed.itemId}',
                              ),
                              // A selected item owns the full bucket. Tapping
                              // over a previous item should still add it.
                              onTap: widget.isLockedCorrect || isTapReady
                                  ? null
                                  : () => _removeAssignment(placed.itemId),
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.isLockedCorrect
                                      ? StudyBuddyColors.forestSoft
                                      : StudyBuddyColors.warmPaper,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: widget.isLockedCorrect
                                        ? StudyBuddyColors.forestEmerald
                                        : style.border,
                                    width: 1.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        placed.label,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: StudyBuddyColors.inkPrimary,
                                        ),
                                      ),
                                    ),
                                    if (!widget.isLockedCorrect && !isTapReady) ...<Widget>[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: style.badge,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
