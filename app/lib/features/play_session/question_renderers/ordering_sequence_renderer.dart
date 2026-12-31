import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';
import 'choice_renderers.dart';

/// Renders `ordering_sequence` with numbered train slots, tap-to-append /
/// tap-slot-to-undo, left/right nudge controls, and >= 72dp cards.
class OrderingSequenceRenderer extends StatefulWidget {
  const OrderingSequenceRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.isLockedCorrect,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.onOrderChanged,
    this.sideBySide = false,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool isLockedCorrect;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onOrderChanged;
  final bool sideBySide;

  @override
  State<OrderingSequenceRenderer> createState() =>
      _OrderingSequenceRendererState();
}

class _OrderingSequenceRendererState extends State<OrderingSequenceRenderer> {
  final List<SequenceItem> _ordered = <SequenceItem>[];

  @override
  void didUpdateWidget(covariant OrderingSequenceRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _ordered.clear();
    }
  }

  void _toggleItem(SequenceItem item) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      final existingIdx = _ordered.indexWhere((e) => e.itemId == item.itemId);
      if (existingIdx != -1) {
        _ordered.removeAt(existingIdx);
      } else {
        _ordered.add(item);
      }
    });
    widget.onOrderChanged?.call();
  }

  void _removeAtSlot(int index) {
    if (widget.isLockedCorrect || index < 0 || index >= _ordered.length) {
      return;
    }
    setState(() {
      _ordered.removeAt(index);
    });
    widget.onOrderChanged?.call();
  }

  void _swapSlots(int indexA, int indexB) {
    if (widget.isLockedCorrect ||
        indexA < 0 ||
        indexB < 0 ||
        indexA >= _ordered.length ||
        indexB >= _ordered.length) {
      return;
    }
    setState(() {
      final tmp = _ordered[indexA];
      _ordered[indexA] = _ordered[indexB];
      _ordered[indexB] = tmp;
    });
    widget.onOrderChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.question.interaction.sequenceItems;
    final allPlaced = items.isNotEmpty && _ordered.length == items.length;
    final placedIds = _ordered.map((e) => e.itemId).toSet();
    final shortItems =
        widget.sideBySide &&
        items.length <= 3 &&
        items.every((item) => item.media == null && item.label.length <= 5);
    final slots = Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: widget.sideBySide ? WrapAlignment.center : WrapAlignment.start,
      children: <Widget>[
        for (var i = 0; i < items.length; i++)
          _buildOrderSlot(
            index: i,
            item: i < _ordered.length ? _ordered[i] : null,
            totalPlaced: _ordered.length,
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Ordered sequence train slots
        if (widget.sideBySide)
          slots
        else
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: StudyBuddyColors.softParchment,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: widget.isLockedCorrect
                    ? StudyBuddyColors.forestEmerald
                    : widget.lastWasWrong
                    ? StudyBuddyColors.gentleRetryBorder
                    : StudyBuddyColors.outlineWarm,
                width: 2.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  '按顺序排成小火车（点槽位可撤回，点箭头可调换顺序）',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                slots,
              ],
            ),
          ),
        const SizedBox(height: 12),
        // Source item cards (>= 72dp tall, responsive Wrap)
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = computeResponsiveCardWidth(
              maxWidth: constraints.maxWidth,
              itemCount: items.length,
              spacing: 12,
              maxColumns: 4,
              minItemWidth: shortItems
                  ? 188
                  : items.any((item) => item.media != null)
                  ? 286
                  : 232,
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final item in items)
                  SizedBox(
                    width: cardWidth,
                    child: Builder(
                      builder: (context) {
                        final placedIndex = _ordered.indexWhere(
                          (e) => e.itemId == item.itemId,
                        );
                        final isPlaced = placedIds.contains(item.itemId);
                        final visualState = widget.isLockedCorrect
                            ? AnswerCardVisualState.correct
                            : isPlaced
                            ? AnswerCardVisualState.selected
                            : AnswerCardVisualState.idle;
                        return AnswerOptionCard(
                          key: ValueKey<String>(
                            'order_item_${widget.question.questionId}_${item.itemId}',
                          ),
                          badgeText: placedIndex >= 0
                              ? '${placedIndex + 1}'
                              : null,
                          visualState: visualState,
                          enabled: !widget.isLockedCorrect,
                          debounceDuration: Duration.zero,
                          onTap: () => _toggleItem(item),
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
                              ],
                              Flexible(
                                child: Text(
                                  item.label,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: StudyBuddyColors.inkPrimary,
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
            );
          },
        ),
        if (!widget.sideBySide || !widget.isLockedCorrect) ...[
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              if (widget.sideBySide)
                const Expanded(
                  child: Text(
                    '依次点选下排卡片。点上排撤回，用箭头换位。',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                ),
              if (_ordered.isNotEmpty && !widget.isLockedCorrect) ...<Widget>[
                TactileGameButton(
                  key: ValueKey<String>(
                    'order_clear_btn_${widget.question.questionId}',
                  ),
                  onPressed: () => setState(_ordered.clear),
                  minHeight: StudyBuddyColors.minButtonHeight,
                  backgroundColor: StudyBuddyColors.softParchment,
                  shadowColor: StudyBuddyColors.warmSand,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  debounceDuration: Duration.zero,
                  child: const Text('重新排'),
                ),
                const SizedBox(width: 12),
              ],
              TactileGameButton(
                key: ValueKey<String>(
                  'order_submit_btn_${widget.question.questionId}',
                ),
                onPressed: (!widget.isLockedCorrect && allPlaced)
                    ? () => widget.onSubmitAnswer(
                        _ordered.map((e) => e.itemId).toList(),
                      )
                    : null,
                minHeight: StudyBuddyColors.minButtonHeight,
                minWidth: 164,
                backgroundColor: StudyBuddyColors.forestEmerald,
                shadowColor: StudyBuddyColors.forestDeep,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.train_rounded, size: 22),
                    SizedBox(width: 6),
                    Text('排好出发'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildOrderSlot({
    required int index,
    required SequenceItem? item,
    required int totalPlaced,
  }) {
    final hasItem = item != null;
    final bgColor = !hasItem
        ? StudyBuddyColors.warmPaper
        : widget.isLockedCorrect
        ? StudyBuddyColors.forestSoft
        : StudyBuddyColors.starlightSoft;
    final borderColor = !hasItem
        ? StudyBuddyColors.outlineWarm
        : widget.isLockedCorrect
        ? StudyBuddyColors.forestEmerald
        : StudyBuddyColors.starlightGold;

    return Container(
      constraints: const BoxConstraints(minWidth: 126, minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 2.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hasItem
                  ? (widget.isLockedCorrect
                        ? StudyBuddyColors.forestEmerald
                        : StudyBuddyColors.starlightGold)
                  : StudyBuddyColors.softParchment,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: hasItem
                    ? (widget.isLockedCorrect
                          ? Colors.white
                          : StudyBuddyColors.inkPrimary)
                    : StudyBuddyColors.inkSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: GestureDetector(
              key: ValueKey<String>(
                'order_slot_${widget.question.questionId}_$index',
              ),
              behavior: HitTestBehavior.opaque,
              onTap: hasItem ? () => _removeAtSlot(index) : null,
              child: Container(
                constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    item?.label ?? '空位 ${index + 1}',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                      color: hasItem
                          ? StudyBuddyColors.inkPrimary
                          : StudyBuddyColors.inkSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (hasItem && !widget.isLockedCorrect) ...<Widget>[
            const SizedBox(width: StudyBuddyColors.minTouchSpacing),
            if (index > 0)
              IconButton(
                key: ValueKey<String>(
                  'order_move_left_${widget.question.questionId}_$index',
                ),
                tooltip: '往前移一位',
                visualDensity: VisualDensity.standard,
                constraints: const BoxConstraints.tightFor(
                  width: 56,
                  height: 56,
                ),
                padding: EdgeInsets.zero,
                onPressed: () => _swapSlots(index, index - 1),
                icon: const Icon(
                  Icons.chevron_left_rounded,
                  size: 22,
                  color: StudyBuddyColors.inkSecondary,
                ),
              ),
            if (index > 0 && index + 1 < totalPlaced)
              const SizedBox(width: StudyBuddyColors.minTouchSpacing),
            if (index + 1 < totalPlaced)
              IconButton(
                key: ValueKey<String>(
                  'order_move_right_${widget.question.questionId}_$index',
                ),
                tooltip: '往后移一位',
                visualDensity: VisualDensity.standard,
                constraints: const BoxConstraints.tightFor(
                  width: 56,
                  height: 56,
                ),
                padding: EdgeInsets.zero,
                onPressed: () => _swapSlots(index, index + 1),
                icon: const Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: StudyBuddyColors.inkSecondary,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
