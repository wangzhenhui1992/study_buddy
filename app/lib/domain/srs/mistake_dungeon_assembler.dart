import '../dungeon/game_mode_compat.dart';
import '../models/domain_entities.dart';
import '../pack_models/pack_models.dart';
import 'srs_scheduler.dart';

/// Immutable output of assembling a dynamic mistake-clearing session.
class MistakeAssemblyResult {
  const MistakeAssemblyResult({
    required this.questions,
    required this.mistakeRecordsByQuestionId,
    required this.dueCount,
    required this.pendingFillCount,
    required this.skippedIncompatibleCount,
    this.warmupQuestions = const <QuestionItem>[],
  });

  /// Ordered, gameplay-type-interleaved questions for the mistake session.
  final List<QuestionItem> questions;

  /// Matching active [MistakeRecord] for each assembled question ID.
  final Map<String, MistakeRecord> mistakeRecordsByQuestionId;

  /// Number of assembled questions that were strictly due (`nextReviewAt <= nowMs`).
  final int dueCount;

  /// Number of assembled questions backfilled from unresolved active mistakes
  /// not yet due (`resolvedAt == null && nextReviewAt > nowMs`).
  final int pendingFillCount;

  /// Number of active mistakes excluded because of `game_mode` incompatibility
  /// or difficulty/subject filters.
  final int skippedIncompatibleCount;

  /// Optional compatible warmup questions offered when `isMistCleared == true`.
  final List<QuestionItem> warmupQuestions;

  bool get isMistCleared => questions.isEmpty;
  int get totalAssembled => questions.length;
}

class _MistakeCandidate {
  const _MistakeCandidate({
    required this.mistake,
    required this.question,
    required this.isDue,
    required this.matchesPreferredSubject,
    required this.matchesPreferredKp,
  });

  final MistakeRecord mistake;
  final QuestionItem question;
  final bool isDue;
  final bool matchesPreferredSubject;
  final bool matchesPreferredKp;
}

/// Pure-Dart PCG assembler for `dynamic_mistakes` dungeons and the standalone
/// Mistake Station (`/mistake-session`).
///
/// Assembly rules:
/// 1. Only unresolved mistakes whose question passes [GameModeCompat.isCompatible]
///    are eligible.
/// 2. Strictly prioritizes due mistakes (`nextReviewAt <= nowMs`) before
///    backfilling with active unresolved mistakes (`nextReviewAt > nowMs`) up to
///    `maxQuestions` (default 5..8).
/// 3. Interleaves adjacent `gameplay_type` templates to avoid monotony.
/// 4. Returns an empty `questions` list (`isMistCleared == true`) plus optional
///    compatible `warmupQuestions` when no compatible active mistakes remain.
class MistakeDungeonAssembler {
  const MistakeDungeonAssembler({
    this.scheduler = const SrsScheduler(),
  });

  static const int kDefaultMinQuestions = 5;
  static const int kDefaultMaxQuestions = 8;

  final SrsScheduler scheduler;

  /// Assembles a mistake-clearing session tailored to a declarative [Dungeon]
  /// (e.g., `dng.g1s1.math.u01_mistake_mist` with `game_mode: magic_kitchen`).
  MistakeAssemblyResult assembleForDungeon({
    required Dungeon dungeon,
    required List<MistakeRecord> mistakes,
    required Map<String, QuestionItem> questionsById,
    required int nowMs,
    List<QuestionItem> warmupFallbackPool = const <QuestionItem>[],
    bool filterBySubject = false,
  }) {
    final minQ = dungeon.challengeSource.minQuestions ?? kDefaultMinQuestions;
    final maxQ = dungeon.challengeSource.maxQuestions ?? kDefaultMaxQuestions;
    final diffRange = dungeon.challengeSource.difficultyRange;

    return assemble(
      gameModeKind: dungeon.gameMode?.kind,
      mistakes: mistakes,
      questionsById: questionsById,
      nowMs: nowMs,
      minQuestions: minQ,
      maxQuestions: maxQ,
      preferredSubject: dungeon.subject,
      filterBySubject: filterBySubject,
      preferredKpIds: dungeon.kpIds.toSet(),
      minDifficulty: diffRange.length == 2 ? diffRange[0] : null,
      maxDifficulty: diffRange.length == 2 ? diffRange[1] : null,
      warmupFallbackPool: warmupFallbackPool,
    );
  }

  /// Assembles a cross-subject, all-11-gameplay-type Mistake Station session
  /// using `boss_beam_battle` compatibility (all 11 gameplay types allowed) so
  /// Chinese `matching_pairs` and English `speak_repeat` mistakes never become
  /// unreviewable orphans.
  MistakeAssemblyResult assembleForAllActiveMistakes({
    required List<MistakeRecord> mistakes,
    required Map<String, QuestionItem> questionsById,
    required int nowMs,
    int minQuestions = kDefaultMinQuestions,
    int maxQuestions = kDefaultMaxQuestions,
    List<QuestionItem> warmupFallbackPool = const <QuestionItem>[],
  }) {
    return assemble(
      gameModeKind: 'boss_beam_battle',
      mistakes: mistakes,
      questionsById: questionsById,
      nowMs: nowMs,
      minQuestions: minQuestions,
      maxQuestions: maxQuestions,
      warmupFallbackPool: warmupFallbackPool,
    );
  }

  /// Core assembly entry point with explicit parameters.
  MistakeAssemblyResult assemble({
    required String? gameModeKind,
    required List<MistakeRecord> mistakes,
    required Map<String, QuestionItem> questionsById,
    required int nowMs,
    int minQuestions = kDefaultMinQuestions,
    int maxQuestions = kDefaultMaxQuestions,
    String? preferredSubject,
    bool filterBySubject = false,
    Set<String> preferredKpIds = const <String>{},
    int? minDifficulty,
    int? maxDifficulty,
    List<QuestionItem> warmupFallbackPool = const <QuestionItem>[],
  }) {
    final safeMin = minQuestions < 1 ? 1 : minQuestions;
    final safeMax = maxQuestions < safeMin ? safeMin : maxQuestions;

    // Deduplicate active mistakes by questionId, keeping the most urgent record.
    final activeByQuestionId = <String, MistakeRecord>{};
    for (final m in mistakes) {
      if (scheduler.isResolved(m)) {
        continue;
      }
      final prev = activeByQuestionId[m.questionId];
      if (prev == null || m.nextReviewAt < prev.nextReviewAt) {
        activeByQuestionId[m.questionId] = m;
      }
    }

    final dueCandidates = <_MistakeCandidate>[];
    final pendingCandidates = <_MistakeCandidate>[];
    var skippedIncompatible = 0;

    for (final mistake in activeByQuestionId.values) {
      final question = questionsById[mistake.questionId];
      if (question == null) {
        skippedIncompatible += 1;
        continue;
      }
      if (!GameModeCompat.isCompatible(gameModeKind, question.gameplayType)) {
        skippedIncompatible += 1;
        continue;
      }
      if (filterBySubject &&
          preferredSubject != null &&
          question.subject != preferredSubject) {
        skippedIncompatible += 1;
        continue;
      }
      if (minDifficulty != null && question.difficulty < minDifficulty) {
        skippedIncompatible += 1;
        continue;
      }
      if (maxDifficulty != null && question.difficulty > maxDifficulty) {
        skippedIncompatible += 1;
        continue;
      }

      final isDue = scheduler.isDue(mistake, nowMs);
      final candidate = _MistakeCandidate(
        mistake: mistake,
        question: question,
        isDue: isDue,
        matchesPreferredSubject:
            preferredSubject != null && question.subject == preferredSubject,
        matchesPreferredKp: preferredKpIds.isNotEmpty &&
            question.kpIds.any(preferredKpIds.contains),
      );
      if (isDue) {
        dueCandidates.add(candidate);
      } else {
        pendingCandidates.add(candidate);
      }
    }

    int compareCandidates(_MistakeCandidate a, _MistakeCandidate b) {
      // 1. Preferred subject match first (if dungeon has a subject focus)
      if (a.matchesPreferredSubject != b.matchesPreferredSubject) {
        return a.matchesPreferredSubject ? -1 : 1;
      }
      // 2. Preferred KP match next
      if (a.matchesPreferredKp != b.matchesPreferredKp) {
        return a.matchesPreferredKp ? -1 : 1;
      }
      // 3. Earlier nextReviewAt (most overdue / earliest scheduled)
      final byDue = a.mistake.nextReviewAt.compareTo(b.mistake.nextReviewAt);
      if (byDue != 0) {
        return byDue;
      }
      // 4. Lower SRS stage (needs more reinforcement)
      final byStage = a.mistake.srsStage.compareTo(b.mistake.srsStage);
      if (byStage != 0) {
        return byStage;
      }
      // 5. Deterministic tie-breaker
      return a.question.questionId.compareTo(b.question.questionId);
    }

    dueCandidates.sort(compareCandidates);
    pendingCandidates.sort(compareCandidates);

    final selected = <_MistakeCandidate>[];
    var duePicked = 0;
    var pendingPicked = 0;

    for (final c in dueCandidates) {
      if (selected.length >= safeMax) {
        break;
      }
      selected.add(c);
      duePicked += 1;
    }

    for (final c in pendingCandidates) {
      if (selected.length >= safeMax) {
        break;
      }
      selected.add(c);
      pendingPicked += 1;
    }

    if (selected.isEmpty) {
      final warmup = _buildWarmupQuestions(
        pool: warmupFallbackPool,
        gameModeKind: gameModeKind,
        preferredSubject: preferredSubject,
        preferredKpIds: preferredKpIds,
        limit: safeMin,
      );
      return MistakeAssemblyResult(
        questions: const <QuestionItem>[],
        mistakeRecordsByQuestionId: const <String, MistakeRecord>{},
        dueCount: 0,
        pendingFillCount: 0,
        skippedIncompatibleCount: skippedIncompatible,
        warmupQuestions: warmup,
      );
    }

    final interleaved = _interleaveByGameplayType(
      selected.map((c) => c.question).toList(),
    );
    final recordMap = <String, MistakeRecord>{
      for (final c in selected) c.question.questionId: c.mistake,
    };

    return MistakeAssemblyResult(
      questions: List<QuestionItem>.unmodifiable(interleaved),
      mistakeRecordsByQuestionId:
          Map<String, MistakeRecord>.unmodifiable(recordMap),
      dueCount: duePicked,
      pendingFillCount: pendingPicked,
      skippedIncompatibleCount: skippedIncompatible,
    );
  }

  /// Builds a lightweight synthetic [Dungeon] template for ad-hoc Mistake
  /// Station (`/mistake-session`) runs that accept all 11 gameplay types.
  ///
  /// Strictly content-agnostic: never hardcodes starter-pack-specific KP IDs
  /// or reward IDs. Callers pass dynamic [kpIds], [guaranteedDrops], and
  /// [materialDrops] (defaulting to empty lists), or optionally pass
  /// [availableRewards] from the active content pack to resolve a default
  /// pet snack and craft material dynamically.
  static Dungeon buildAllSubjectStationDungeon({
    int grade = 1,
    String semester = 's1',
    String subject = 'math',
    List<String> kpIds = const <String>[],
    List<String> guaranteedDrops = const <String>[],
    List<MaterialDropRule> materialDrops = const <MaterialDropRule>[],
    List<RewardItem> availableRewards = const <RewardItem>[],
  }) {
    const intro = VoiceScript(
      text: '欢迎来到错题清雾站！把不同学科的调皮错题一起变成闪亮星星吧！',
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );
    const midCheer = VoiceScript(
      text: '迷雾散开一大片啦，你越来越棒！',
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );
    const victory = VoiceScript(
      text: '太了不起啦！所有错题迷雾都被你轻松化解啦！',
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );
    const gentleRetry = VoiceScript(
      text: '没关系，看看伙伴提示再试一次，我们一起把它弄懂！',
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );

    final resolvedGuaranteedDrops = guaranteedDrops.isNotEmpty
        ? List<String>.unmodifiable(guaranteedDrops)
        : _resolveDefaultGuaranteedDrops(availableRewards);
    final resolvedMaterialDrops = materialDrops.isNotEmpty
        ? List<MaterialDropRule>.unmodifiable(materialDrops)
        : _resolveDefaultMaterialDrops(availableRewards);

    return Dungeon(
      dungeonId: 'dng.mistake_station.all_subjects',
      dungeonType: 'mistake_dungeon_template',
      title: '错题清雾站 · 全学科挑战',
      storyTheme: '跨学科清除所有未解决的错题迷雾，让每颗知识星都重新闪亮！',
      grade: grade,
      semester: semester,
      subject: subject,
      kpIds: List<String>.unmodifiable(kpIds),
      unlockRule: const UnlockRule(mode: 'always_open'),
      recommendedMinutes: 5,
      challengeSource: const ChallengeSource(
        mode: 'dynamic_mistakes',
        minQuestions: kDefaultMinQuestions,
        maxQuestions: kDefaultMaxQuestions,
      ),
      starRules: const StarRules(
        oneStarMinAccuracy: 0.5,
        twoStarMinAccuracy: 0.75,
        threeStarMinAccuracy: 0.9,
        hintL1Penalty: false,
      ),
      rewards: DungeonRewards(
        firstClearXp: 65,
        repeatClearXp: 45,
        stardust: 25,
        guaranteedDrops: resolvedGuaranteedDrops,
        materialDrops: resolvedMaterialDrops,
      ),
      // Standard fallback stage supports all 11 gameplay types cleanly.
      gameMode: null,
      companionDialogue: const CompanionDialogue(
        intro: intro,
        midCheer: midCheer,
        victory: victory,
        gentleRetry: gentleRetry,
      ),
    );
  }

  static List<String> _resolveDefaultGuaranteedDrops(
    List<RewardItem> availableRewards,
  ) {
    for (final reward in availableRewards) {
      if (reward.category == 'pet_snack') {
        return List<String>.unmodifiable(<String>[reward.rewardId]);
      }
    }
    return const <String>[];
  }

  static List<MaterialDropRule> _resolveDefaultMaterialDrops(
    List<RewardItem> availableRewards,
  ) {
    for (final reward in availableRewards) {
      if (reward.category == 'craft_material') {
        return List<MaterialDropRule>.unmodifiable(<MaterialDropRule>[
          MaterialDropRule(
            rewardId: reward.rewardId,
            minQty: 1,
            maxQty: 2,
          ),
        ]);
      }
    }
    return const <MaterialDropRule>[];
  }

  List<QuestionItem> _buildWarmupQuestions({
    required List<QuestionItem> pool,
    required String? gameModeKind,
    required String? preferredSubject,
    required Set<String> preferredKpIds,
    required int limit,
  }) {
    if (pool.isEmpty) {
      return const <QuestionItem>[];
    }
    final compatible = pool
        .where((q) => GameModeCompat.isCompatible(gameModeKind, q.gameplayType))
        .toList();
    if (compatible.isEmpty) {
      return const <QuestionItem>[];
    }

    compatible.sort((a, b) {
      final aSubj = preferredSubject != null && a.subject == preferredSubject;
      final bSubj = preferredSubject != null && b.subject == preferredSubject;
      if (aSubj != bSubj) {
        return aSubj ? -1 : 1;
      }
      final aKp =
          preferredKpIds.isNotEmpty && a.kpIds.any(preferredKpIds.contains);
      final bKp =
          preferredKpIds.isNotEmpty && b.kpIds.any(preferredKpIds.contains);
      if (aKp != bKp) {
        return aKp ? -1 : 1;
      }
      final byDiff = a.difficulty.compareTo(b.difficulty);
      return byDiff != 0 ? byDiff : a.questionId.compareTo(b.questionId);
    });

    final capped = compatible.length > limit
        ? compatible.sublist(0, limit)
        : compatible;
    return List<QuestionItem>.unmodifiable(_interleaveByGameplayType(capped));
  }

  /// Greedily interleaves questions so adjacent items use distinct
  /// `gameplay_type` templates whenever mathematically possible, tie-breaking
  /// by original priority order.
  List<QuestionItem> _interleaveByGameplayType(List<QuestionItem> ordered) {
    if (ordered.length <= 2) {
      return ordered;
    }

    // Group items by gameplayType while preserving original priority index.
    final buckets = <String, List<({int priority, QuestionItem question})>>{};
    for (var i = 0; i < ordered.length; i++) {
      final q = ordered[i];
      buckets
          .putIfAbsent(
            q.gameplayType,
            () => <({int priority, QuestionItem question})>[],
          )
          .add((priority: i, question: q));
    }

    final result = <QuestionItem>[];
    String? prevType;

    while (result.length < ordered.length) {
      String? chosenType;
      var bestRemaining = -1;
      var bestPriority = 1 << 30;

      void consider(String type, List<({int priority, QuestionItem question})> list) {
        if (list.isEmpty) {
          return;
        }
        final remaining = list.length;
        final nextPriority = list.first.priority;
        if (remaining > bestRemaining ||
            (remaining == bestRemaining && nextPriority < bestPriority)) {
          bestRemaining = remaining;
          bestPriority = nextPriority;
          chosenType = type;
        }
      }

      for (final entry in buckets.entries) {
        if (entry.key == prevType) {
          continue;
        }
        consider(entry.key, entry.value);
      }

      // If only the previous type remains, pick it cleanly.
      if (chosenType == null && prevType != null) {
        consider(prevType, buckets[prevType]!);
      }

      final picked = buckets[chosenType!]!.removeAt(0);
      result.add(picked.question);
      prevType = chosenType;
    }

    return result;
  }
}
