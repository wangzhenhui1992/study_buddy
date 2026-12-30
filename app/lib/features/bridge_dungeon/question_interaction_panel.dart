import 'package:material_ui/material_ui.dart';

import '../../domain/pack_models/pack_models.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Strategy-dispatched interactive question widget supporting all 4 M1 gameplay
/// templates:
/// 1. `single_choice_visual`
/// 2. `true_false_visual`
/// 3. `audio_listen_pick`
/// 4. `fill_blank_tiles`
class QuestionInteractionPanel extends StatefulWidget {
  const QuestionInteractionPanel({
    super.key,
    required this.question,
    required this.packRootPath,
    required this.showPinyin,
    required this.isLockedCorrect,
    required this.lastSubmittedAnswer,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.onPlayListenAudio,
  });

  final QuestionItem question;
  final String packRootPath;
  final bool showPinyin;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onPlayListenAudio;

  @override
  State<QuestionInteractionPanel> createState() =>
      _QuestionInteractionPanelState();
}

class _QuestionInteractionPanelState extends State<QuestionInteractionPanel> {
  static final RegExp _blankPattern = RegExp(r'_{2,}');

  List<ChoiceOption?> _filledBlanks = <ChoiceOption?>[];
  bool _hasPlayedListenAudio = false;

  @override
  void initState() {
    super.initState();
    _resetForQuestion();
  }

  @override
  void didUpdateWidget(covariant QuestionInteractionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _resetForQuestion();
    }
  }

  void _resetForQuestion() {
    _hasPlayedListenAudio = false;
    if (widget.question.gameplayType == 'fill_blank_tiles') {
      final template = widget.question.interaction.templateText ?? '___';
      final count = _blankPattern.allMatches(template).length;
      _filledBlanks = List<ChoiceOption?>.filled(count <= 0 ? 1 : count, null);
    } else {
      _filledBlanks = <ChoiceOption?>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.question.gameplayType) {
      case 'fill_blank_tiles':
        return _buildFillBlankTiles();
      case 'true_false_visual':
        return _buildTrueFalseVisual();
      case 'audio_listen_pick':
        return _buildAudioListenPick();
      case 'single_choice_visual':
      default:
        return _buildSingleChoiceVisual();
    }
  }

  AnswerCardVisualState _cardStateForOptionId(String optionId) {
    final submitted = widget.lastSubmittedAnswer;
    final isMatched = submitted is String && submitted == optionId;
    if (isMatched && widget.isLockedCorrect) {
      return AnswerCardVisualState.correct;
    }
    if (isMatched && widget.lastWasWrong) {
      return AnswerCardVisualState.gentleRetry;
    }
    return AnswerCardVisualState.idle;
  }

  Widget _buildSingleChoiceVisual() {
    final options = widget.question.interaction.options;
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRow = options.length <= 3 && constraints.maxWidth >= 560;
        if (useRow) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var i = 0; i < options.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 14),
                Expanded(child: _buildChoiceOptionCard(options[i])),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (var i = 0; i < options.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 12),
              _buildChoiceOptionCard(options[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _buildChoiceOptionCard(ChoiceOption option) {
    final state = _cardStateForOptionId(option.id);
    return AnswerOptionCard(
      key: ValueKey<String>(
        'answer_opt_${widget.question.questionId}_${option.id}',
      ),
      badgeText: option.id,
      visualState: state,
      enabled: !widget.isLockedCorrect,
      shakeNonce: state == AnswerCardVisualState.gentleRetry
          ? widget.retryShakeNonce
          : 0,
      onTap: () => widget.onSubmitAnswer(option.id),
      child: Row(
        children: <Widget>[
          if (option.media != null) ...<Widget>[
            PackArtworkView(
              mediaRef: option.media,
              fallbackKey: option.media!.path,
              packRootPath: widget.packRootPath,
              width: 66,
              height: 54,
              borderRadius: 12,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: PinyinTextDisplay(
              text: option.label,
              pinyinText: option.pinyin,
              showPinyin: widget.showPinyin,
              textStyle: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrueFalseVisual() {
    final options = widget.question.interaction.options;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var i = 0; i < options.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 16),
          Expanded(
            child: Builder(
              builder: (context) {
                final opt = options[i];
                final isTrueOption = opt.id.toUpperCase() == 'T';
                final state = _cardStateForOptionId(opt.id);
                return AnswerOptionCard(
                  key: ValueKey<String>(
                    'answer_tf_${widget.question.questionId}_${opt.id}',
                  ),
                  minHeight: 82,
                  visualState: state,
                  enabled: !widget.isLockedCorrect,
                  shakeNonce: state == AnswerCardVisualState.gentleRetry
                      ? widget.retryShakeNonce
                      : 0,
                  onTap: () => widget.onSubmitAnswer(opt.id),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        isTrueOption
                            ? Icons.check_circle_rounded
                            : Icons.highlight_off_rounded,
                        size: 36,
                        color: isTrueOption
                            ? StudyBuddyColors.forestEmerald
                            : StudyBuddyColors.warmCoral,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          opt.label,
                          style: const TextStyle(
                            fontSize: 21,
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
      ],
    );
  }

  Widget _buildAudioListenPick() {
    final options = widget.question.interaction.options;
    final listenScript =
        widget.question.prompt.listenAudio ?? widget.question.prompt.voiceScript;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Center(
          child: TactileGameButton(
            key: ValueKey<String>(
              'audio_listen_play_btn_${widget.question.questionId}',
            ),
            onPressed: () {
              setState(() {
                _hasPlayedListenAudio = true;
              });
              widget.onPlayListenAudio?.call();
            },
            minHeight: 60,
            minWidth: 240,
            backgroundColor: _hasPlayedListenAudio
                ? StudyBuddyColors.starlightGold
                : StudyBuddyColors.skyBlue,
            shadowColor: _hasPlayedListenAudio
                ? StudyBuddyColors.starlightDeep
                : StudyBuddyColors.skyDeep,
            foregroundColor: _hasPlayedListenAudio
                ? StudyBuddyColors.inkPrimary
                : Colors.white,
            debounceDuration: Duration.zero,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  _hasPlayedListenAudio
                      ? Icons.graphic_eq_rounded
                      : Icons.volume_up_rounded,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  _hasPlayedListenAudio
                      ? '再听一遍：${listenScript.text}'
                      : '点击大喇叭听语音',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var i = 0; i < options.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: _buildChoiceOptionCard(options[i])),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildFillBlankTiles() {
    final template = widget.question.interaction.templateText ?? '___';
    final segments = template.split(_blankPattern);
    final tiles = widget.question.interaction.tileBank;
    final allFilled = _filledBlanks.isNotEmpty &&
        _filledBlanks.every((slot) => slot != null);

    void tapTile(ChoiceOption tile) {
      if (widget.isLockedCorrect) {
        return;
      }
      setState(() {
        final emptyIndex = _filledBlanks.indexWhere((s) => s == null);
        if (emptyIndex != -1) {
          _filledBlanks[emptyIndex] = tile;
        } else if (_filledBlanks.length == 1) {
          // Single-blank ergonomic swap: tapping a new tile immediately replaces it.
          _filledBlanks[0] = tile;
        }
      });
    }

    void clearSlot(int index) {
      if (widget.isLockedCorrect) {
        return;
      }
      setState(() {
        _filledBlanks[index] = null;
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Highlighted equation / sentence template with interactive blank slots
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
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (var i = 0; i < segments.length; i++) ...<Widget>[
                if (segments[i].isNotEmpty)
                  Text(
                    segments[i],
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                if (i < _filledBlanks.length)
                  GestureDetector(
                    key: ValueKey<String>(
                      'fill_blank_slot_${widget.question.questionId}_$i',
                    ),
                    onTap: () => clearSlot(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      constraints: const BoxConstraints(
                        minWidth: 74,
                        minHeight: 56,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      alignment: Alignment.center,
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
              ],
              const SizedBox(width: 10),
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
                child: const Text('放上木板'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Bottom tile bank (>= 72dp tall cards, >= 12dp spacing)
        Row(
          children: <Widget>[
            for (var i = 0; i < tiles.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 14),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final tile = tiles[i];
                    final isUsed = _filledBlanks.any(
                      (slot) => slot?.id == tile.id,
                    );
                    final submittedList = widget.lastSubmittedAnswer is List
                        ? (widget.lastSubmittedAnswer as List)
                            .map((e) => e.toString())
                            .toList()
                        : const <String>[];
                    final wasSubmitted = submittedList.contains(tile.id);

                    final AnswerCardVisualState visualState;
                    if (widget.isLockedCorrect && wasSubmitted) {
                      visualState = AnswerCardVisualState.correct;
                    } else if (widget.lastWasWrong && wasSubmitted && isUsed) {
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
                      shakeNonce: visualState ==
                              AnswerCardVisualState.gentleRetry
                          ? widget.retryShakeNonce
                          : 0,
                      onTap: () => tapTile(tile),
                      debounceDuration: Duration.zero,
                      child: Center(
                        child: Text(
                          tile.label,
                          style: const TextStyle(
                            fontSize: 26,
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
          ],
        ),
      ],
    );
  }
}
