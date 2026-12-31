import 'package:material_ui/material_ui.dart';

import '../../domain/dungeon/adaptive_director.dart';
import '../../domain/pack_models/pack_models.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Pure presentation helper utilities for progressive 3-level hint ladders
/// shared across `PlaySessionScreen` and `HomeworkLabScreen`.
class HintLadderUtils {
  const HintLadderUtils._();

  /// Returns a new list sorted strictly in ascending hint level order (`L1 -> L2 -> L3`).
  static List<HintStep> sortedHints(List<HintStep> hintLadder) {
    if (hintLadder.isEmpty) {
      return const <HintStep>[];
    }
    final copy = List<HintStep>.from(hintLadder)
      ..sort((a, b) => a.level.compareTo(b.level));
    return List<HintStep>.unmodifiable(copy);
  }

  /// Returns all currently unlocked hint steps (`level <= revealedHintLevel`)
  /// strictly in ascending order.
  static List<HintStep> revealedHints(
    List<HintStep> hintLadder,
    int revealedHintLevel,
  ) {
    if (revealedHintLevel <= 0 || hintLadder.isEmpty) {
      return const <HintStep>[];
    }
    return List<HintStep>.unmodifiable(
      sortedHints(hintLadder).where((h) => h.level <= revealedHintLevel),
    );
  }

  /// Returns the next locked [HintStep] strictly after [revealedHintLevel], or
  /// `null` when every hint in [hintLadder] is already unlocked.
  static HintStep? nextLockedHint(
    List<HintStep> hintLadder,
    int revealedHintLevel,
  ) {
    for (final step in sortedHints(hintLadder)) {
      if (step.level > revealedHintLevel) {
        return step;
      }
    }
    return null;
  }

  /// Child-friendly badge label for a given hint level.
  static String badgeLabelFor(
    HintStep step, {
    bool hintL1Penalty = false,
  }) {
    if (step.level == 1) {
      return hintL1Penalty ? 'L1 方向启发' : 'L1 免费启发 · 不扣满星';
    }
    if (step.level == 2) {
      return 'L2 方法拆解';
    }
    if (step.level == 3) {
      return 'L3 关键示范';
    }
    return 'L${step.level} 线索提示';
  }

  static String shortNextTagFor(
    HintStep nextStep, {
    bool hintL1Penalty = false,
  }) {
    if (nextStep.level == 1) {
      return hintL1Penalty ? 'L1 启发' : 'L1 免费';
    }
    if (nextStep.level == 2) {
      return '解锁 L2';
    }
    if (nextStep.level == 3) {
      return '解锁 L3';
    }
    return '解锁 L${nextStep.level}';
  }

  static ({String title, String pinyin}) levelHeadingFor(HintStep step) {
    switch (step.level) {
      case 1:
        return (title: '第 1 级 · 方向启发', pinyin: 'dì yī jí · fāng xiàng qǐ fā');
      case 2:
        return (title: '第 2 级 · 方法拆解', pinyin: 'dì èr jí · fāng fǎ chāi jiě');
      case 3:
        return (title: '第 3 级 · 关键示范', pinyin: 'dì sān jí · guān jiàn shì fàn');
      default:
        return (title: '第 ${step.level} 级 · 伙伴提示', pinyin: 'huǒ bàn tí shì');
    }
  }
}

/// Pinned bottom-right `>= 56dp` "伙伴提示" entry button shared by
/// `PlaySessionScreen` and `HomeworkLabScreen`.
///
/// Highlights with a warm eye-friendly starlight glow whenever [isHighlighted]
/// is true (e.g., when [AdaptiveDirector] invites the child to open free L1).
class HintLadderTriggerButton extends StatelessWidget {
  const HintLadderTriggerButton({
    super.key,
    required this.hintLadder,
    required this.revealedHintLevel,
    required this.onPressed,
    this.isHighlighted = false,
    this.showPinyin = false,
    this.isPanelExpanded = true,
    this.enabled = true,
    this.hintL1Penalty = false,
    this.debounceDuration = Duration.zero,
  });

  final List<HintStep> hintLadder;
  final int revealedHintLevel;
  final VoidCallback? onPressed;
  final bool isHighlighted;
  final bool showPinyin;
  final bool isPanelExpanded;
  final bool enabled;
  final bool hintL1Penalty;
  final Duration debounceDuration;

  @override
  Widget build(BuildContext context) {
    if (hintLadder.isEmpty) {
      return const SizedBox.shrink();
    }

    final nextHint =
        HintLadderUtils.nextLockedHint(hintLadder, revealedHintLevel);
    final String statusTag;
    if (nextHint != null) {
      statusTag = HintLadderUtils.shortNextTagFor(
        nextHint,
        hintL1Penalty: hintL1Penalty,
      );
    } else {
      statusTag = isPanelExpanded ? '已全展开' : '看提示';
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.all(isHighlighted ? 3 : 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: isHighlighted
            ? Border.all(color: StudyBuddyColors.starlightGold, width: 3)
            : null,
        boxShadow: isHighlighted
            ? <BoxShadow>[
                BoxShadow(
                  color: StudyBuddyColors.starlightGold.withAlpha(135),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: TactileGameButton(
        onPressed: enabled ? onPressed : null,
        minHeight: StudyBuddyColors.minButtonHeight,
        minWidth: 150,
        backgroundColor: isHighlighted
            ? StudyBuddyColors.starlightGold
            : StudyBuddyColors.starlightSoft,
        shadowColor: isHighlighted
            ? StudyBuddyColors.starlightDeep
            : StudyBuddyColors.starlightGold,
        foregroundColor: StudyBuddyColors.inkPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        debounceDuration: debounceDuration,
        semanticLabel: '伙伴提示',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isHighlighted
                  ? Icons.tips_and_updates_rounded
                  : Icons.lightbulb_rounded,
              color: isHighlighted
                  ? StudyBuddyColors.inkPrimary
                  : StudyBuddyColors.starlightDeep,
              size: 24,
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (showPinyin)
                  const Text(
                    'huǒ bàn tí shì',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.forestDeep,
                      height: 1.05,
                    ),
                  ),
                const Text(
                  '伙伴提示',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                    height: 1.15,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: nextHint?.level == 1
                    ? StudyBuddyColors.forestSoft
                    : StudyBuddyColors.warmPaper,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: nextHint?.level == 1
                      ? StudyBuddyColors.forestEmerald
                      : StudyBuddyColors.outlineWarm,
                  width: 1.5,
                ),
              ),
              child: Text(
                statusTag,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: nextHint?.level == 1
                      ? StudyBuddyColors.forestDeep
                      : StudyBuddyColors.inkPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders one unlocked [HintStep] card with its explicit level badge,
/// optional Grade 1-2 pinyin level heading, hint guidance text, and `>= 56dp`
/// voice replay speaker button.
class HintLadderStepCard extends StatelessWidget {
  const HintLadderStepCard({
    super.key,
    required this.step,
    required this.showPinyin,
    required this.onSpeakHint,
    this.hintL1Penalty = false,
    this.compact = false,
  });

  final HintStep step;
  final bool showPinyin;
  final ValueChanged<VoiceScript> onSpeakHint;
  final bool hintL1Penalty;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = _styleForLevel(step.level);
    final badgeText = HintLadderUtils.badgeLabelFor(
      step,
      hintL1Penalty: hintL1Penalty,
    );
    final heading = HintLadderUtils.levelHeadingFor(step);

    return Container(
      key: ValueKey<String>('hint_ladder_step_${step.level}'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 14,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: style.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: style.borderColor, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Container(
                      key: ValueKey<String>('hint_ladder_badge_${step.level}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: style.badgeBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(style.icon, size: 15, color: style.badgeFg),
                          const SizedBox(width: 4),
                          Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: style.badgeFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showPinyin)
                      Text(
                        heading.pinyin,
                        key: ValueKey<String>(
                          'hint_ladder_pinyin_${step.level}',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: StudyBuddyColors.forestEmerald,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  step.text,
                  style: TextStyle(
                    fontSize: compact ? 14.5 : 15.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          VoiceSpeakerButton(
            key: ValueKey<String>('hint_ladder_voice_${step.level}'),
            size: StudyBuddyColors.minButtonHeight,
            onPressed: () => onSpeakHint(step.voiceScript),
          ),
        ],
      ),
    );
  }

  ({
    Color cardBg,
    Color borderColor,
    Color badgeBg,
    Color badgeFg,
    IconData icon,
  }) _styleForLevel(int level) {
    switch (level) {
      case 1:
        return (
          cardBg: StudyBuddyColors.warmPaper,
          borderColor: StudyBuddyColors.forestLeaf,
          badgeBg: StudyBuddyColors.forestSoft,
          badgeFg: StudyBuddyColors.forestDeep,
          icon: Icons.auto_awesome_rounded,
        );
      case 2:
        return (
          cardBg: StudyBuddyColors.warmPaper,
          borderColor: StudyBuddyColors.skyBlue,
          badgeBg: StudyBuddyColors.skySoft,
          badgeFg: StudyBuddyColors.skyDeep,
          icon: Icons.route_rounded,
        );
      default:
        return (
          cardBg: StudyBuddyColors.warmPaper,
          borderColor: StudyBuddyColors.lavenderSoft,
          badgeBg: StudyBuddyColors.lavenderTint,
          badgeFg: StudyBuddyColors.lavenderDeep,
          icon: Icons.psychology_alt_rounded,
        );
    }
  }
}

/// Reusable progressive 3-level hint ladder card (`L1 -> L2 -> L3`) designed for
/// both `PlaySessionScreen` and `HomeworkLabScreen`.
///
/// Strictly renders ONLY hints with `level <= revealedHintLevel` in ascending
/// order, ensuring L1/L2 never skip ahead or spoil later levels prematurely.
class HintLadderPanel extends StatelessWidget {
  const HintLadderPanel({
    super.key,
    required this.hintLadder,
    required this.revealedHintLevel,
    required this.showPinyin,
    required this.onSpeakHint,
    this.onRequestNextHint,
    this.onCollapse,
    this.hintL1Penalty = false,
    this.companionId = 'cmp.mili_fox',
    this.compact = false,
  });

  final List<HintStep> hintLadder;
  final int revealedHintLevel;
  final bool showPinyin;
  final ValueChanged<VoiceScript> onSpeakHint;
  final VoidCallback? onRequestNextHint;
  final VoidCallback? onCollapse;
  final bool hintL1Penalty;
  final String companionId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final sorted = HintLadderUtils.sortedHints(hintLadder);
    final revealed =
        HintLadderUtils.revealedHints(hintLadder, revealedHintLevel);
    if (revealed.isEmpty) {
      return const SizedBox.shrink();
    }

    final nextStep =
        HintLadderUtils.nextLockedHint(hintLadder, revealedHintLevel);

    return Container(
      key: const ValueKey<String>('hint_ladder_panel'),
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: StudyBuddyColors.starlightSoft.withAlpha(210),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: StudyBuddyColors.starlightGold,
          width: 2.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              CompanionIllustration(
                companionId: companionId,
                expression: CompanionExpression.thinking,
                size: compact ? 36 : 42,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PinyinTextDisplay(
                  text: '伙伴渐进提示（${revealed.length}/${sorted.length}）',
                  pinyinText: 'huǒ bàn jiàn jìn tí shì',
                  showPinyin: showPinyin,
                  textStyle: TextStyle(
                    fontSize: compact ? 15 : 16,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                  pinyinStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.forestEmerald,
                  ),
                ),
              ),
              if (onCollapse != null)
                TactileGameButton(
                  key: const ValueKey<String>('hint_ladder_collapse_btn'),
                  onPressed: onCollapse,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  minWidth: 68,
                  borderRadius: 14,
                  backgroundColor: StudyBuddyColors.warmPaper,
                  shadowColor: StudyBuddyColors.warmSand,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  debounceDuration: Duration.zero,
                  child: const Text(
                    '收起',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < revealed.length; i++) ...<Widget>[
            HintLadderStepCard(
              step: revealed[i],
              showPinyin: showPinyin,
              onSpeakHint: onSpeakHint,
              hintL1Penalty: hintL1Penalty,
              compact: compact,
            ),
            if (i < revealed.length - 1) const SizedBox(height: 8),
          ],
          if (nextStep != null && onRequestNextHint != null) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TactileGameButton(
                key: const ValueKey<String>('hint_ladder_unlock_next_btn'),
                onPressed: onRequestNextHint,
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: StudyBuddyColors.warmPaper,
                shadowColor: StudyBuddyColors.starlightGold,
                foregroundColor: StudyBuddyColors.inkPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                debounceDuration: Duration.zero,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.lock_open_rounded,
                      color: StudyBuddyColors.starlightDeep,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '再看一级：${HintLadderUtils.badgeLabelFor(nextStep, hintL1Penalty: hintL1Penalty)}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Warm companion coaching bubble produced by the offline deterministic
/// [AdaptiveDirector] after consecutive wrong attempts without a hint.
class AdaptiveDirectorBubble extends StatelessWidget {
  const AdaptiveDirectorBubble({
    super.key,
    required this.suggestion,
    required this.companionId,
    required this.showPinyin,
    required this.onOpenL1Hint,
    required this.onDismiss,
    this.recommendedMaterialTitle,
    this.onOpenMaterial,
  });

  final AdaptiveDirectorSuggestion suggestion;
  final String companionId;
  final bool showPinyin;
  final VoidCallback onOpenL1Hint;
  final VoidCallback onDismiss;
  final String? recommendedMaterialTitle;
  final VoidCallback? onOpenMaterial;

  @override
  Widget build(BuildContext context) {
    if (!suggestion.hasSuggestion) {
      return const SizedBox.shrink();
    }

    return Container(
      key: const ValueKey<String>('adaptive_director_bubble'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.skySoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: StudyBuddyColors.skyDeep,
          width: 2.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              CompanionIllustration(
                companionId: companionId,
                expression: CompanionExpression.encourage,
                size: 46,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PinyinTextDisplay(
                  text: suggestion.message ??
                      AdaptiveDirector.kDefaultInviteMessage,
                  pinyinText: 'huǒ bàn lái bāng máng la',
                  showPinyin: showPinyin,
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                    height: 1.32,
                  ),
                  pinyinStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.skyDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: <Widget>[
              TactileGameButton(
                key: const ValueKey<String>('director_open_l1_hint_btn'),
                onPressed: onOpenL1Hint,
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: StudyBuddyColors.forestEmerald,
                shadowColor: StudyBuddyColors.forestDeep,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                debounceDuration: Duration.zero,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.lightbulb_rounded, size: 20),
                    SizedBox(width: 6),
                    Text('打开免费 L1 提示'),
                  ],
                ),
              ),
              if (suggestion.recommendedMaterialId != null &&
                  onOpenMaterial != null)
                TactileGameButton(
                  key: const ValueKey<String>('director_open_material_btn'),
                  onPressed: onOpenMaterial,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  backgroundColor: StudyBuddyColors.starlightSoft,
                  shadowColor: StudyBuddyColors.starlightGold,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  debounceDuration: Duration.zero,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.menu_book_rounded,
                        color: StudyBuddyColors.starlightDeep,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        recommendedMaterialTitle == null
                            ? '回看导学卡'
                            : '看导学卡 · $recommendedMaterialTitle',
                      ),
                    ],
                  ),
                ),
              TactileGameButton(
                key: const ValueKey<String>('director_dismiss_btn'),
                onPressed: onDismiss,
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: StudyBuddyColors.warmPaper,
                shadowColor: StudyBuddyColors.warmSand,
                foregroundColor: StudyBuddyColors.inkPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                debounceDuration: Duration.zero,
                child: const Text('我再想想'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
