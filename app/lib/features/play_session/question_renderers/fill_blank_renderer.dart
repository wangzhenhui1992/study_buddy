import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/pack_models.dart';
import '../../shared/theme/theme.dart';
import 'choice_renderers.dart';

/// Renders `fill_blank_tiles` with interactive blank slots and a responsive
/// [Wrap] tile bank that safely displays 5+ tiles on `1024x600` without
/// horizontal overflow while keeping >= 72dp card heights and >= 12dp spacing.
class FillBlankTilesRenderer extends StatefulWidget {
  const FillBlankTilesRenderer({
    super.key,
    required this.question,
    required this.isLockedCorrect,
    required this.lastSubmittedAnswer,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.submitLabel = '放上木板',
    this.onTileTap,
  });

  final QuestionItem question;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final String submitLabel;
  final VoidCallback? onTileTap;

  @override
  State<FillBlankTilesRenderer> createState() => _FillBlankTilesRendererState();
}

class _FillBlankTilesRendererState extends State<FillBlankTilesRenderer> {
  static final RegExp _blankPattern = RegExp(r'_{2,}');

  List<ChoiceOption?> _filledBlanks = <ChoiceOption?>[];

  @override
  void initState() {
    super.initState();
    _resetBlanks();
  }

  @override
  void didUpdateWidget(covariant FillBlankTilesRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _resetBlanks();
    }
  }

  void _resetBlanks() {
    final template = widget.question.interaction.templateText ?? '___';
    final count = _blankPattern.allMatches(template).length;
    _filledBlanks = List<ChoiceOption?>.filled(count <= 0 ? 1 : count, null);
  }

  void _tapTile(ChoiceOption tile) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      final emptyIndex = _filledBlanks.indexWhere((s) => s == null);
      if (emptyIndex != -1) {
        _filledBlanks[emptyIndex] = tile;
      } else if (_filledBlanks.length == 1) {
        // Single-blank ergonomic swap: tapping a new tile replaces immediately.
        _filledBlanks[0] = tile;
      }
    });
    widget.onTileTap?.call();
  }

  void _clearSlot(int index) {
    if (widget.isLockedCorrect || _filledBlanks[index] == null) {
      return;
    }
    setState(() {
      _filledBlanks[index] = null;
    });
    widget.onTileTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final template = widget.question.interaction.templateText ?? '___';
    final segments = template.split(_blankPattern);
    final tiles = widget.question.interaction.tileBank;
    final allFilled =
        _filledBlanks.isNotEmpty && _filledBlanks.every((slot) => slot != null);
    final submittedList = widget.lastSubmittedAnswer is List
        ? (widget.lastSubmittedAnswer as List)
            .map((e) => e.toString())
            .toList()
        : const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Equation / sentence template card with tappable blank slots
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              for (var i = 0; i < segments.length; i++) ...<Widget>[
                if (segments[i].isNotEmpty)
                  Text(
                    segments[i],
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                if (i < _filledBlanks.length)
                  GestureDetector(
                    key: ValueKey<String>(
                      'fill_blank_slot_${widget.question.questionId}_$i',
                    ),
                    onTap: () => _clearSlot(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      constraints: const BoxConstraints(
                        minWidth: 74,
                        minHeight: StudyBuddyColors.minButtonHeight,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _filledBlanks[i] != null
                            ? (widget.isLockedCorrect
                                ? StudyBuddyColors.forestSoft
                                : StudyBuddyColors.starlightSoft)
                            : StudyBuddyColors.warmPaper,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _filledBlanks[i] != null
                              ? (widget.isLockedCorrect
                                  ? StudyBuddyColors.forestEmerald
                                  : StudyBuddyColors.starlightGold)
                              : StudyBuddyColors.skyBlue,
                          width: 2.5,
                        ),
                      ),
                      child: Center(
                        widthFactor: 1.0,
                        heightFactor: 1.0,
                        child: Text(
                          _filledBlanks[i]?.label ?? '？',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: _filledBlanks[i] != null
                                ? StudyBuddyColors.inkPrimary
                                : StudyBuddyColors.skyDeep,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
              TactileGameButton(
                key: ValueKey<String>(
                  'fill_blank_submit_btn_${widget.question.questionId}',
                ),
                onPressed: (!widget.isLockedCorrect && allFilled)
                    ? () {
                        final ids = _filledBlanks
                            .whereType<ChoiceOption>()
                            .map((t) => t.id)
                            .toList();
                        widget.onSubmitAnswer(ids);
                      }
                    : null,
                minHeight: StudyBuddyColors.minButtonHeight,
                minWidth: 126,
                backgroundColor: StudyBuddyColors.forestEmerald,
                shadowColor: StudyBuddyColors.forestDeep,
                child: Text(widget.submitLabel),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Responsive Wrap tile bank (never overflows even with 6+ tiles at 1024x600)
        LayoutBuilder(
          builder: (context, constraints) {
            final maxCols = tiles.length <= 4 ? tiles.length : 4;
            final tileWidth = computeResponsiveCardWidth(
              maxWidth: constraints.maxWidth,
              itemCount: tiles.length,
              spacing: 12,
              maxColumns: maxCols < 1 ? 1 : maxCols,
              minItemWidth: tiles.any((tile) => tile.label.length > 6) ? 225 : 150,
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final tile in tiles)
                  SizedBox(
                    width: tileWidth,
                    child: Builder(
                      builder: (context) {
                        final isUsed = _filledBlanks.any(
                          (slot) => slot?.id == tile.id,
                        );
                        final wasSubmitted = submittedList.contains(tile.id);

                        final AnswerCardVisualState visualState;
                        if (widget.isLockedCorrect && wasSubmitted) {
                          visualState = AnswerCardVisualState.correct;
                        } else if (widget.lastWasWrong &&
                            wasSubmitted &&
                            isUsed) {
                          visualState = AnswerCardVisualState.gentleRetry;
                        } else if (isUsed) {
                          visualState = AnswerCardVisualState.selected;
                        } else {
                          visualState = AnswerCardVisualState.idle;
                        }

                        return AnswerOptionCard(
                          key: ValueKey<String>(
                            'fill_tile_${widget.question.questionId}_${tile.id}',
                          ),
                          visualState: visualState,
                          enabled: !widget.isLockedCorrect,
                          shakeNonce:
                              visualState == AnswerCardVisualState.gentleRetry
                                  ? widget.retryShakeNonce
                                  : 0,
                          onTap: () => _tapTile(tile),
                          debounceDuration: Duration.zero,
                          child: Center(
                            child: Text(
                              tile.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: StudyBuddyColors.inkPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
