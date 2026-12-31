import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';

/// Shared responsive card width calculator ensuring zero RenderFlex overflow
/// across `1024x600`, `1280x800`, and narrower viewports while keeping >= 12dp
/// spacing and >= 72dp card heights.
double computeResponsiveCardWidth({
  required double maxWidth,
  required int itemCount,
  double spacing = 12,
  int maxColumns = 3,
  double minItemWidth = 190,
}) {
  if (maxWidth <= 0 || itemCount <= 1) {
    return maxWidth > 0 ? maxWidth : minItemWidth;
  }
  final maxFittingCols = ((maxWidth + spacing) / (minItemWidth + spacing))
      .floor()
      .clamp(1, maxColumns);
  final int desiredCols;
  if (itemCount == 2) {
    desiredCols = math.min(2, maxFittingCols);
  } else if (itemCount == 4) {
    desiredCols = math.min(2, maxFittingCols);
  } else if (itemCount >= 5) {
    desiredCols = math.min(3, maxFittingCols);
  } else {
    desiredCols = math.min(itemCount, maxFittingCols);
  }
  final cols = desiredCols < 1 ? 1 : desiredCols;
  final rawWidth = ((maxWidth - spacing * (cols - 1) - 1.0) / cols).floorToDouble();
  return rawWidth.clamp(math.min(120.0, maxWidth), maxWidth).toDouble();
}

/// Renders `single_choice_visual` with a responsive [Wrap] grid (>= 72dp cards).
class SingleChoiceVisualRenderer extends StatelessWidget {
  const SingleChoiceVisualRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.showPinyin,
    required this.isLockedCorrect,
    required this.lastSubmittedAnswer,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool showPinyin;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;

  AnswerCardVisualState _cardStateFor(String optionId) {
    final isMatched =
        lastSubmittedAnswer is String && lastSubmittedAnswer == optionId;
    if (isMatched && isLockedCorrect) {
      return AnswerCardVisualState.correct;
    }
    if (isMatched && lastWasWrong) {
      return AnswerCardVisualState.gentleRetry;
    }
    return AnswerCardVisualState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final options = question.interaction.options;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = computeResponsiveCardWidth(
          maxWidth: constraints.maxWidth,
          itemCount: options.length,
          spacing: 14,
          minItemWidth: options.any((o) => o.media != null) ? 296 : 240,
        );
        return Wrap(
          spacing: 14,
          runSpacing: 12,
          children: <Widget>[
            for (final option in options)
              SizedBox(
                width: cardWidth,
                child: _ChoiceCardBody(
                  cardKey: ValueKey<String>(
                    'answer_opt_${question.questionId}_${option.id}',
                  ),
                  option: option,
                  packRootPath: packRootPath,
                  packLocation: packLocation,
                  showPinyin: showPinyin,
                  visualState: _cardStateFor(option.id),
                  enabled: !isLockedCorrect,
                  shakeNonce:
                      _cardStateFor(option.id) == AnswerCardVisualState.gentleRetry
                          ? retryShakeNonce
                          : 0,
                  onTap: () => onSubmitAnswer(option.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Renders `true_false_visual` with large tactile True/False cards (>= 72dp).
class TrueFalseVisualRenderer extends StatelessWidget {
  const TrueFalseVisualRenderer({
    super.key,
    required this.question,
    required this.isLockedCorrect,
    required this.lastSubmittedAnswer,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
  });

  final QuestionItem question;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;

  AnswerCardVisualState _cardStateFor(String optionId) {
    final isMatched =
        lastSubmittedAnswer is String && lastSubmittedAnswer == optionId;
    if (isMatched && isLockedCorrect) {
      return AnswerCardVisualState.correct;
    }
    if (isMatched && lastWasWrong) {
      return AnswerCardVisualState.gentleRetry;
    }
    return AnswerCardVisualState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final options = question.interaction.options;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = computeResponsiveCardWidth(
          maxWidth: constraints.maxWidth,
          itemCount: options.length,
          spacing: 16,
          maxColumns: 2,
          minItemWidth: 220,
        );
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: <Widget>[
            for (final opt in options)
              SizedBox(
                width: cardWidth,
                child: Builder(
                  builder: (context) {
                    final isTrueOption = opt.id.toUpperCase() == 'T';
                    final state = _cardStateFor(opt.id);
                    return AnswerOptionCard(
                      key: ValueKey<String>(
                        'answer_tf_${question.questionId}_${opt.id}',
                      ),
                      minHeight: 82,
                      visualState: state,
                      enabled: !isLockedCorrect,
                      shakeNonce: state == AnswerCardVisualState.gentleRetry
                          ? retryShakeNonce
                          : 0,
                      onTap: () => onSubmitAnswer(opt.id),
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
        );
      },
    );
  }
}

/// Renders `audio_listen_pick` with a central >= 56dp speaker button and
/// responsive wrapped visual option cards (>= 72dp).
class AudioListenPickRenderer extends StatefulWidget {
  const AudioListenPickRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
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
  final PackLocation? packLocation;
  final bool showPinyin;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onPlayListenAudio;

  @override
  State<AudioListenPickRenderer> createState() =>
      _AudioListenPickRendererState();
}

class _AudioListenPickRendererState extends State<AudioListenPickRenderer> {
  bool _hasPlayedListenAudio = false;

  @override
  void didUpdateWidget(covariant AudioListenPickRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _hasPlayedListenAudio = false;
    }
  }

  AnswerCardVisualState _cardStateFor(String optionId) {
    final isMatched = widget.lastSubmittedAnswer is String &&
        widget.lastSubmittedAnswer == optionId;
    if (isMatched && widget.isLockedCorrect) {
      return AnswerCardVisualState.correct;
    }
    if (isMatched && widget.lastWasWrong) {
      return AnswerCardVisualState.gentleRetry;
    }
    return AnswerCardVisualState.idle;
  }

  @override
  Widget build(BuildContext context) {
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
                Flexible(
                  child: Text(
                    _hasPlayedListenAudio
                        ? '再听一遍：${listenScript.text}'
                        : '点击大喇叭听语音',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = computeResponsiveCardWidth(
              maxWidth: constraints.maxWidth,
              itemCount: options.length,
              spacing: 14,
              maxColumns: 3,
              minItemWidth: options.any((o) => o.media != null) ? 296 : 240,
            );
            return Wrap(
              spacing: 14,
              runSpacing: 12,
              children: <Widget>[
                for (final option in options)
                  SizedBox(
                    width: cardWidth,
                    child: _ChoiceCardBody(
                      cardKey: ValueKey<String>(
                        'answer_opt_${widget.question.questionId}_${option.id}',
                      ),
                      option: option,
                      packRootPath: widget.packRootPath,
                      packLocation: widget.packLocation,
                      showPinyin: widget.showPinyin,
                      visualState: _cardStateFor(option.id),
                      enabled: !widget.isLockedCorrect,
                      shakeNonce: _cardStateFor(option.id) ==
                              AnswerCardVisualState.gentleRetry
                          ? widget.retryShakeNonce
                          : 0,
                      onTap: () => widget.onSubmitAnswer(option.id),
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

/// Renders `multi_choice_visual` with toggleable >= 72dp cards in a responsive
/// [Wrap] grid and a >= 56dp confirm submission button.
class MultiChoiceVisualRenderer extends StatefulWidget {
  const MultiChoiceVisualRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.showPinyin,
    required this.isLockedCorrect,
    required this.lastSubmittedAnswer,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.onSelectionChanged,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool showPinyin;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onSelectionChanged;

  @override
  State<MultiChoiceVisualRenderer> createState() =>
      _MultiChoiceVisualRendererState();
}

class _MultiChoiceVisualRendererState extends State<MultiChoiceVisualRenderer> {
  final Set<String> _selectedIds = <String>{};

  @override
  void didUpdateWidget(covariant MultiChoiceVisualRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _selectedIds.clear();
    }
  }

  void _toggleOption(String optionId) {
    if (widget.isLockedCorrect) {
      return;
    }
    setState(() {
      if (_selectedIds.contains(optionId)) {
        _selectedIds.remove(optionId);
      } else {
        _selectedIds.add(optionId);
      }
    });
    widget.onSelectionChanged?.call();
  }

  AnswerCardVisualState _visualStateFor(String optionId) {
    final submitted = widget.lastSubmittedAnswer is Iterable
        ? (widget.lastSubmittedAnswer as Iterable)
            .map((e) => e.toString())
            .toSet()
        : const <String>{};
    final isSelected = _selectedIds.contains(optionId);
    if (widget.isLockedCorrect &&
        (isSelected || submitted.contains(optionId))) {
      return AnswerCardVisualState.correct;
    }
    if (widget.lastWasWrong && isSelected && submitted.contains(optionId)) {
      return AnswerCardVisualState.gentleRetry;
    }
    if (isSelected) {
      return AnswerCardVisualState.selected;
    }
    return AnswerCardVisualState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.question.interaction.options;
    final canSubmit = !widget.isLockedCorrect && _selectedIds.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: StudyBuddyColors.skySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: StudyBuddyColors.skyBlue,
                  width: 1.5,
                ),
              ),
              child: Text(
                '可以选多个好朋友哦 · 已选 ${_selectedIds.length} 项',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.skyDeep,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = computeResponsiveCardWidth(
              maxWidth: constraints.maxWidth,
              itemCount: options.length,
              spacing: 12,
              maxColumns: 3,
              minItemWidth: options.any((o) => o.media != null) ? 324 : 268,
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final option in options)
                  SizedBox(
                    width: cardWidth,
                    child: _ChoiceCardBody(
                      cardKey: ValueKey<String>(
                        'multi_opt_${widget.question.questionId}_${option.id}',
                      ),
                      option: option,
                      packRootPath: widget.packRootPath,
                      packLocation: widget.packLocation,
                      showPinyin: widget.showPinyin,
                      visualState: _visualStateFor(option.id),
                      enabled: !widget.isLockedCorrect,
                      shakeNonce: _visualStateFor(option.id) ==
                              AnswerCardVisualState.gentleRetry
                          ? widget.retryShakeNonce
                          : 0,
                      showCheckIcon: true,
                      isChecked: _selectedIds.contains(option.id),
                      debounceDuration: Duration.zero,
                      onTap: () => _toggleOption(option.id),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: TactileGameButton(
            key: ValueKey<String>(
              'multi_submit_btn_${widget.question.questionId}',
            ),
            onPressed: canSubmit
                ? () {
                    final ordered = <String>[
                      for (final opt in options)
                        if (_selectedIds.contains(opt.id)) opt.id,
                    ];
                    widget.onSubmitAnswer(ordered);
                  }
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
                Text('选好确认'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChoiceCardBody extends StatelessWidget {
  const _ChoiceCardBody({
    required this.cardKey,
    required this.option,
    required this.packRootPath,
    this.packLocation,
    required this.showPinyin,
    required this.visualState,
    required this.enabled,
    required this.shakeNonce,
    required this.onTap,
    this.showCheckIcon = false,
    this.isChecked = false,
    this.debounceDuration = const Duration(milliseconds: 300),
  });

  final Key cardKey;
  final ChoiceOption option;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool showPinyin;
  final AnswerCardVisualState visualState;
  final bool enabled;
  final int shakeNonce;
  final VoidCallback onTap;
  final bool showCheckIcon;
  final bool isChecked;
  final Duration debounceDuration;

  @override
  Widget build(BuildContext context) {
    return AnswerOptionCard(
      key: cardKey,
      badgeText: option.id,
      visualState: visualState,
      enabled: enabled,
      shakeNonce: shakeNonce,
      debounceDuration: debounceDuration,
      onTap: onTap,
      child: Row(
        children: <Widget>[
          if (option.media != null) ...<Widget>[
            PackArtworkView(
              mediaRef: option.media,
              fallbackKey: option.media!.path,
              packRootPath: packRootPath,
              packLocation: packLocation,
              width: 62,
              height: 52,
              borderRadius: 12,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: PinyinTextDisplay(
              text: option.label,
              pinyinText: option.pinyin,
              showPinyin: showPinyin,
              textStyle: const TextStyle(
                fontSize: 18.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ),
          if (showCheckIcon) ...<Widget>[
            const SizedBox(width: 8),
            Icon(
              isChecked
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              color: isChecked
                  ? StudyBuddyColors.skyDeep
                  : StudyBuddyColors.outlineWarm,
              size: 28,
            ),
          ],
        ],
      ),
    );
  }
}
