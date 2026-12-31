import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/srs/srs.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'review_availability.dart';

/// Mistake Clearing Station ("错题清雾站" — `/mistakes`):
/// - Summary stats: active unresolved mistakes, due reviews, and mastered count
/// - High-frequency error tag cloud powered by [SrsScheduler.topErrorTags]
///   paired with dynamic remediation tips from `LoadedContentPack`
/// - Subject-grouped mistake cards displaying SRS stage badges & days until
///   next scheduled review
/// - Two >= 56dp entry buttons: cross-subject "一键全学科清雾" (`/mistake-session`)
///   and dynamically matched pack mistake dungeon (`mistake_dungeon_template` /
///   `mistake_dungeon` / `dynamic_mistakes`).
class MistakeStationScreen extends ConsumerStatefulWidget {
  const MistakeStationScreen({super.key});

  @override
  ConsumerState<MistakeStationScreen> createState() =>
      _MistakeStationScreenState();
}

class _MistakeStationScreenState extends ConsumerState<MistakeStationScreen> {
  String _selectedSubject = 'all';
  bool? _showPinyinOverride;

  void _speak(VoiceScript script, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            script,
            packRootPath: packRoot,
          ),
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(
            cue,
            packRootPath: packRoot,
          ),
    );
  }

  void _navigateToRoute(String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Dungeon? _findPackMistakeDungeon(AppGameState game) {
    return game.pack.dungeons.where(game.courseScope.allowsDungeon).firstWhereOrNull(
      (d) =>
          d.dungeonType == 'mistake_dungeon' ||
          d.dungeonType == 'mistake_dungeon_template' ||
          d.challengeSource.mode == 'dynamic_mistakes',
    );
  }

  String? _remediationTipForErrorTag(Iterable<QuestionItem> questions, String errorTag) {
    for (final q in questions) {
      for (final diag in q.errorDiagnosis) {
        if (diag.errorTag == errorTag && diag.remediationTip.trim().isNotEmpty) {
          return diag.remediationTip;
        }
      }
    }
    return null;
  }

  String? _remediationTipForMistake(
    LoadedContentPack pack,
    MistakeRecord mistake,
  ) {
    final q = pack.questionsById[mistake.questionId];
    if (q == null) {
      return null;
    }
    for (final tag in mistake.errorTags) {
      final matched = q.errorDiagnosis.firstWhereOrNull(
        (d) => d.errorTag == tag && d.remediationTip.trim().isNotEmpty,
      );
      if (matched != null) {
        return matched.remediationTip;
      }
    }
    return q.errorDiagnosis.firstOrNull?.remediationTip;
  }

  String _nextReviewLabel(MistakeRecord record, int nowMs) {
    final diffMs = record.nextReviewAt - nowMs;
    if (diffMs <= 0) {
      return '已到期 · 立即清雾';
    }
    final days = (diffMs / SrsScheduler.kMsPerDay).ceil().clamp(1, 365);
    return '$days 天后到期';
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在打开错题清雾站……')),
      );
    }

    final pack = gameState.pack;
    final nowMs = ref.read(clockProvider)();
    final scheduler = ref.read(srsSchedulerProvider);
    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;

    final activeMistakes = gameState.activeMistakes;
    final canWarmUp = activeMistakes.isEmpty &&
        gameState.warmupQuestions(ref.watch(selectedCourseBookProvider)).isNotEmpty;
    final saved = savedReviewNotice(gameState);
    final dueMistakes = gameState.dueMistakesAt(nowMs);
    final resolvedMistakes = gameState.resolvedMistakes;
    final topTags = scheduler.topErrorTags(
      activeMistakes,
      activeOnly: true,
      limit: 6,
    );
    final packMistDungeon = _findPackMistakeDungeon(gameState);

    final subjectsWithMistakes = <String>{
      for (final s in CurriculumMetadataStyle.kPreferredSubjectOrder)
        if (activeMistakes.any(
          (m) => pack.questionsById[m.questionId]?.subject == s,
        ))
          s,
      for (final m in activeMistakes)
        if (pack.questionsById[m.questionId] != null &&
            !CurriculumMetadataStyle.kPreferredSubjectOrder
                .contains(pack.questionsById[m.questionId]!.subject))
          pack.questionsById[m.questionId]!.subject,
    }.toList();

    if (_selectedSubject != 'all' &&
        !subjectsWithMistakes.contains(_selectedSubject)) {
      _selectedSubject = 'all';
    }

    final visibleMistakes = _selectedSubject == 'all'
        ? activeMistakes
        : activeMistakes
            .where(
              (m) =>
                  pack.questionsById[m.questionId]?.subject == _selectedSubject,
            )
            .toList(growable: false);

    final voiceGreeting = VoiceScript(
      text: saved.isNotEmpty && activeMistakes.isEmpty
          ? saved
          : activeMistakes.isEmpty
          ? '太棒啦！所有错题迷雾都已经全部清空，你可以回地图探险或来一组轻松热身！'
          : '现在有 ${activeMistakes.length} 道错题等着清雾，其中 ${dueMistakes.length} 道已到期。点击一键全学科清雾，把它们都变成闪亮星星吧！',
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Padding(
              padding: EdgeInsets.all(compact ? 8 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopBar(
                    packRoot: pack.packRoot,
                    showPinyin: showPinyin,
                    voiceGreeting: voiceGreeting,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  _buildStatsAndActionsBar(
                    packRoot: pack.packRoot,
                    activeCount: activeMistakes.length,
                    dueCount: dueMistakes.length,
                    resolvedCount: resolvedMistakes.length,
                    packMistDungeon: packMistDungeon,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  if (saved.isNotEmpty) ...[
                    Container(
                      key: const ValueKey('mistake_saved_notice'),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.skySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(children: [
                        const Icon(Icons.bookmark_rounded, color: StudyBuddyColors.skyDeep),
                        const SizedBox(width: 10),
                        Expanded(child: Text(saved, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                      ]),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: activeMistakes.isEmpty
                        ? _buildMistClearedStationView(
                            pack: pack,
                            savedReviews: saved.isNotEmpty,
                            canWarmUp: canWarmUp,
                            companionId: companionId,
                            evolutionStage: evoStage,
                            resolvedMistakes: resolvedMistakes,
                            showPinyin: showPinyin,
                            compact: compact,
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              SizedBox(
                                width: compact ? 292 : 340,
                                child: _buildTopErrorTagsPane(
                                  questions: activeMistakes.map((m) => pack.questionsById[m.questionId]!),
                                  companionId: companionId,
                                  evolutionStage: evoStage,
                                  topTags: topTags,
                                  compact: compact,
                                ),
                              ),
                              SizedBox(width: compact ? 8 : 12),
                              Expanded(
                                child: _buildMistakeListPane(
                                  pack: pack,
                                  nowMs: nowMs,
                                  subjectsWithMistakes: subjectsWithMistakes,
                                  visibleMistakes: visibleMistakes,
                                  totalActive: activeMistakes.length,
                                  compact: compact,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required String packRoot,
    required bool showPinyin,
    required VoiceScript voiceGreeting,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('mistake_station_back_map_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, packRoot);
            _navigateToRoute('/island');
          },
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.arrow_back_rounded, size: 22),
              SizedBox(width: 4),
              Text('地图'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 8 : 10,
            ),
            decoration: BoxDecoration(
              color: StudyBuddyColors.warmPaper,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: StudyBuddyColors.outlineWarm,
                width: 2,
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.auto_fix_high_rounded,
                  color: StudyBuddyColors.lavenderDeep,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PinyinTextDisplay(
                    text: '错题清雾站 · SRS 智能间隔复习',
                    pinyinText: 'cuò tí qīng wù zhàn · jiàn gé fù xí',
                    showPinyin: showPinyin,
                    textStyle: TextStyle(
                      fontSize: compact ? 17 : 19,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                    pinyinStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.lavenderDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        VoiceSpeakerButton(
          key: const ValueKey<String>('mistake_station_voice_btn'),
          size: StudyBuddyColors.minButtonHeight,
          onPressed: () => _speak(voiceGreeting, packRoot),
        ),
        const SizedBox(width: 8),
        TactileGameButton(
          key: const ValueKey<String>('mistake_station_pinyin_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, packRoot);
            setState(() => _showPinyinOverride = !showPinyin);
          },
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: showPinyin
              ? StudyBuddyColors.forestSoft
              : StudyBuddyColors.softParchment,
          shadowColor: showPinyin
              ? StudyBuddyColors.forestLeaf
              : StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          debounceDuration: Duration.zero,
          child: Text(showPinyin ? '拼音开' : '拼音关'),
        ),
      ],
    );
  }

  Widget _buildStatsAndActionsBar({
    required String packRoot,
    required int activeCount,
    required int dueCount,
    required int resolvedCount,
    required Dungeon? packMistDungeon,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.2),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              _buildStatChip(
                key: const ValueKey<String>('mistake_stat_active'),
                label: '待清雾',
                value: '$activeCount 题',
                bg: StudyBuddyColors.coralSoft,
                fg: StudyBuddyColors.coralDeep,
                icon: Icons.cloud_rounded,
              ),
              _buildStatChip(
                key: const ValueKey<String>('mistake_stat_due'),
                label: '到期复习',
                value: '$dueCount 题',
                bg: StudyBuddyColors.skySoft,
                fg: StudyBuddyColors.skyDeep,
                icon: Icons.schedule_rounded,
              ),
              _buildStatChip(
                key: const ValueKey<String>('mistake_stat_resolved'),
                label: '已掌握',
                value: '$resolvedCount 题',
                bg: StudyBuddyColors.forestSoft,
                fg: StudyBuddyColors.forestDeep,
                icon: Icons.verified_rounded,
              ),
            ],
          ),
          if (activeCount > 0) Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              TactileGameButton(
                key: const ValueKey<String>('mistake_station_clear_all_btn'),
                onPressed: () {
                  _playSfx(SfxCue.stageAdvance, packRoot);
                  _navigateToRoute('/mistake-session');
                },
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: StudyBuddyColors.forestEmerald,
                shadowColor: StudyBuddyColors.forestDeep,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.auto_fix_high_rounded, size: 22),
                    SizedBox(width: 6),
                    Text('一键全学科清雾'),
                  ],
                ),
              ),
              if (packMistDungeon != null)
                TactileGameButton(
                  key: const ValueKey<String>('mistake_station_dungeon_btn'),
                  onPressed: () {
                    _playSfx(SfxCue.stageAdvance, packRoot);
                    _navigateToRoute('/dungeon/${packMistDungeon.dungeonId}');
                  },
                  minHeight: StudyBuddyColors.minButtonHeight,
                  backgroundColor: StudyBuddyColors.starlightGold,
                  shadowColor: StudyBuddyColors.starlightDeep,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.soup_kitchen_rounded, size: 22),
                      const SizedBox(width: 6),
                      Text('去${packMistDungeon.title}'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip({
    Key? key,
    required String label,
    required String value,
    required Color bg,
    required Color fg,
    required IconData icon,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fg.withAlpha(90), width: 1.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 6),
          Text(
            '$label ',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopErrorTagsPane({
    required Iterable<QuestionItem> questions,
    required String companionId,
    required int evolutionStage,
    required List<MapEntry<String, int>> topTags,
    required bool compact,
  }) {
    return Container(
      key: const ValueKey<String>('mistake_top_error_tags'),
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CompanionIllustration(
                companionId: companionId,
                expression: CompanionExpression.thinking,
                evolutionStage: evolutionStage,
                size: compact ? 46 : 54,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '高频错因小雷达',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '记住补救小技巧，下次一次过！',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: topTags.isEmpty
                ? const Center(
                    child: Text(
                      '每清完一次错题，记忆就会更牢固！',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            for (final entry in topTags)
                              Container(
                                key: ValueKey<String>(
                                  'mistake_error_tag_${entry.key}',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: StudyBuddyColors.lavenderTint,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: StudyBuddyColors.lavenderSoft,
                                    width: 1.8,
                                  ),
                                ),
                                child: Text(
                                  '${CurriculumMetadataStyle.errorTagLabel(entry.key)} ×${entry.value}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: StudyBuddyColors.lavenderDeep,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (final entry in topTags.take(3)) ...<Widget>[
                          Builder(
                            builder: (context) {
                              final tip = _remediationTipForErrorTag(
                                questions,
                                entry.key,
                              );
                              if (tip == null) {
                                return const SizedBox.shrink();
                              }
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: StudyBuddyColors.creamCanvas,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: StudyBuddyColors.outlineWarm,
                                    width: 1.8,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      CurriculumMetadataStyle.errorTagLabel(
                                        entry.key,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: StudyBuddyColors.forestDeep,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      tip,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: StudyBuddyColors.inkPrimary,
                                        height: 1.32,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMistakeListPane({
    required LoadedContentPack pack,
    required int nowMs,
    required List<String> subjectsWithMistakes,
    required List<MistakeRecord> visibleMistakes,
    required int totalActive,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                TactileGameButton(
                  key: const ValueKey<String>('mistake_filter_all'),
                  onPressed: () {
                    _playSfx(SfxCue.tap, pack.packRoot);
                    setState(() => _selectedSubject = 'all');
                  },
                  minHeight: StudyBuddyColors.minButtonHeight,
                  backgroundColor: _selectedSubject == 'all'
                      ? StudyBuddyColors.forestEmerald
                      : StudyBuddyColors.softParchment,
                  shadowColor: _selectedSubject == 'all'
                      ? StudyBuddyColors.forestDeep
                      : StudyBuddyColors.warmSand,
                  foregroundColor: _selectedSubject == 'all'
                      ? Colors.white
                      : StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  debounceDuration: Duration.zero,
                  child: Text('全部学科 ($totalActive)'),
                ),
                const SizedBox(width: 8),
                for (final subject in subjectsWithMistakes) ...<Widget>[
                  Builder(
                    builder: (context) {
                      final meta = CurriculumMetadataStyle.subjectMeta(subject);
                      final selected = _selectedSubject == subject;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: TactileGameButton(
                          key: ValueKey<String>('mistake_filter_$subject'),
                          onPressed: () {
                            _playSfx(SfxCue.tap, pack.packRoot);
                            setState(() => _selectedSubject = subject);
                          },
                          minHeight: StudyBuddyColors.minButtonHeight,
                          backgroundColor:
                              selected ? meta.accentColor : meta.softBgColor,
                          shadowColor:
                              selected ? meta.shadowColor : meta.accentColor,
                          foregroundColor: selected
                              ? Colors.white
                              : StudyBuddyColors.inkPrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          debounceDuration: Duration.zero,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(meta.icon, size: 18),
                              const SizedBox(width: 6),
                              Text(meta.label),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              key: const ValueKey<String>('mistake_records_list'),
              itemCount: visibleMistakes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final m = visibleMistakes[index];
                final q = pack.questionsById[m.questionId];
                final subjectMeta = CurriculumMetadataStyle.subjectMeta(
                  q?.subject ?? 'math',
                );
                final isDue = m.nextReviewAt <= nowMs;
                final tip = _remediationTipForMistake(pack, m);

                return Container(
                  key: ValueKey<String>('mistake_card_${m.questionId}'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.creamCanvas,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDue
                          ? StudyBuddyColors.warmCoral
                          : StudyBuddyColors.outlineWarm,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: subjectMeta.accentColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              subjectMeta.label,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            key: ValueKey<String>(
                              'mistake_srs_badge_${m.questionId}',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: StudyBuddyColors.starlightSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'SRS 第 ${m.srsStage + 1}/5 阶',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: StudyBuddyColors.starlightDeep,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            key: ValueKey<String>(
                              'mistake_review_due_${m.questionId}',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDue
                                  ? StudyBuddyColors.coralSoft
                                  : StudyBuddyColors.skySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _nextReviewLabel(m, nowMs),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: isDue
                                    ? StudyBuddyColors.coralDeep
                                    : StudyBuddyColors.skyDeep,
                              ),
                            ),
                          ),
                          const Spacer(),
                          // 5-stage SRS visual dots
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              for (var s = 0; s < 5; s++)
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: s < m.srsStage
                                        ? StudyBuddyColors.forestEmerald
                                        : (s == m.srsStage
                                            ? StudyBuddyColors.starlightGold
                                            : StudyBuddyColors.warmSand),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  q?.prompt.text ?? m.questionId,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    color: StudyBuddyColors.inkPrimary,
                                  ),
                                ),
                                if (tip != null) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    '小贴士：$tip',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: StudyBuddyColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (q != null) ...<Widget>[
                            const SizedBox(width: 10),
                            TactileGameButton(
                              key: ValueKey<String>(
                                'mistake_practice_lab_${m.questionId}',
                              ),
                              onPressed: () {
                                _playSfx(SfxCue.tap, pack.packRoot);
                                _navigateToRoute(
                                  '/homework?subject=${q.subject}&kpId=${m.kpId}',
                                );
                              },
                              minHeight: StudyBuddyColors.minButtonHeight,
                              backgroundColor: StudyBuddyColors.skySoft,
                              shadowColor: StudyBuddyColors.skyDeep,
                              foregroundColor: StudyBuddyColors.inkPrimary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: const Text('去精练'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMistClearedStationView({
    required LoadedContentPack pack,
    required bool savedReviews,
    required bool canWarmUp,
    required String companionId,
    required int evolutionStage,
    required List<MistakeRecord> resolvedMistakes,
    required bool showPinyin,
    required bool compact,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Container(
            key: ValueKey(savedReviews ? 'mistake_station_saved' : 'mistake_station_empty_celebration'),
            padding: EdgeInsets.all(compact ? 16 : 24),
            decoration: BoxDecoration(
              color: StudyBuddyColors.warmPaper,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: StudyBuddyColors.forestLeaf,
                width: 3,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CompanionIllustration(
                      companionId: companionId,
                      expression: CompanionExpression.celebrate,
                      evolutionStage: evolutionStage,
                      size: compact ? 88 : 110,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          PinyinTextDisplay(
                            text: savedReviews ? '复习记录收好啦' : '迷雾已全部清空！',
                            pinyinText: savedReviews ? 'fù xí jì lù shōu hǎo la' : 'mí wù yǐ quán bù qīng kōng',
                            showPinyin: showPinyin,
                            textStyle: TextStyle(
                              fontSize: compact ? 22 : 26,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.forestDeep,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            savedReviews || !canWarmUp
                                ? '当前没有可以复习的题目，先回地图看看吧！'
                                : resolvedMistakes.isEmpty
                                ? '目前没有待复习的错题！你可以返回地图继续探险，或者来一组轻松巩固热身哦！'
                                : '你已经彻底掌握了 ${resolvedMistakes.length} 道错题，真是越来越棒啦！',
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: StudyBuddyColors.inkPrimary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.end,
                  children: <Widget>[
                    TactileGameButton(
                      key: const ValueKey<String>(
                        'mistake_empty_back_map_btn',
                      ),
                      onPressed: () {
                        _playSfx(SfxCue.tap, pack.packRoot);
                        _navigateToRoute('/island');
                      },
                      minHeight: StudyBuddyColors.minButtonHeight,
                      backgroundColor: StudyBuddyColors.softParchment,
                      shadowColor: StudyBuddyColors.warmSand,
                      foregroundColor: StudyBuddyColors.inkPrimary,
                      child: const Text('返回地图'),
                    ),
                    if (canWarmUp) TactileGameButton(
                      key: const ValueKey<String>('mistake_empty_warmup_btn'),
                      onPressed: () {
                        _playSfx(SfxCue.stageAdvance, pack.packRoot);
                        _navigateToRoute('/mistake-session');
                      },
                      minHeight: StudyBuddyColors.minButtonHeight,
                      backgroundColor: StudyBuddyColors.forestEmerald,
                      shadowColor: StudyBuddyColors.forestDeep,
                      child: const Text('巩固热身'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
