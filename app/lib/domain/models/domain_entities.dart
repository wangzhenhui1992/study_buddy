/// Pure-Dart immutable persistence & domain entities matching all 14 SQLite
/// tables defined in `design.md` (schemaVersion = 2).
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.nickname,
    required this.avatarId,
    required this.grade,
    required this.semester,
    this.level = 1,
    this.xp = 0,
    this.stardust = 0,
    required this.activeCompanionId,
    this.onboardingCompleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String nickname;
  final String avatarId;
  final int grade;
  final String semester;
  final int level;
  final int xp;
  final int stardust;
  final String activeCompanionId;
  final bool onboardingCompleted;
  final int createdAt;
  final int updatedAt;

  ChildProfile copyWith({
    String? id,
    String? nickname,
    String? avatarId,
    int? grade,
    String? semester,
    int? level,
    int? xp,
    int? stardust,
    String? activeCompanionId,
    bool? onboardingCompleted,
    int? createdAt,
    int? updatedAt,
  }) {
    return ChildProfile(
      id: id ?? this.id,
      nickname: nickname ?? this.nickname,
      avatarId: avatarId ?? this.avatarId,
      grade: grade ?? this.grade,
      semester: semester ?? this.semester,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      stardust: stardust ?? this.stardust,
      activeCompanionId: activeCompanionId ?? this.activeCompanionId,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nickname': nickname,
        'avatar_id': avatarId,
        'grade': grade,
        'semester': semester,
        'level': level,
        'xp': xp,
        'stardust': stardust,
        'active_companion_id': activeCompanionId,
        'onboarding_completed': onboardingCompleted,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    return ChildProfile(
      id: json['id'] as String,
      nickname: json['nickname'] as String,
      avatarId: json['avatar_id'] as String,
      grade: (json['grade'] as num).toInt(),
      semester: json['semester'] as String,
      level: (json['level'] as num).toInt(),
      xp: (json['xp'] as num).toInt(),
      stardust: (json['stardust'] as num).toInt(),
      activeCompanionId: json['active_companion_id'] as String,
      onboardingCompleted: json['onboarding_completed'] as bool,
      createdAt: (json['created_at'] as num).toInt(),
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChildProfile &&
          id == other.id &&
          nickname == other.nickname &&
          avatarId == other.avatarId &&
          grade == other.grade &&
          semester == other.semester &&
          level == other.level &&
          xp == other.xp &&
          stardust == other.stardust &&
          activeCompanionId == other.activeCompanionId &&
          onboardingCompleted == other.onboardingCompleted &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        nickname,
        avatarId,
        grade,
        semester,
        level,
        xp,
        stardust,
        activeCompanionId,
        onboardingCompleted,
        createdAt,
        updatedAt,
      );
}

class InstalledPackRecord {
  const InstalledPackRecord({
    required this.packId,
    required this.version,
    required this.editionYear,
    required this.source,
    required this.checksum,
    required this.installedAt,
  });

  final String packId;
  final String version;
  final int editionYear;
  final String source;
  final String checksum;
  final int installedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'pack_id': packId,
        'version': version,
        'edition_year': editionYear,
        'source': source,
        'checksum': checksum,
        'installed_at': installedAt,
      };

  factory InstalledPackRecord.fromJson(Map<String, dynamic> json) {
    return InstalledPackRecord(
      packId: json['pack_id'] as String,
      version: json['version'] as String,
      editionYear: (json['edition_year'] as num).toInt(),
      source: json['source'] as String,
      checksum: json['checksum'] as String,
      installedAt: (json['installed_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InstalledPackRecord &&
          packId == other.packId &&
          version == other.version &&
          editionYear == other.editionYear &&
          source == other.source &&
          checksum == other.checksum &&
          installedAt == other.installedAt;

  @override
  int get hashCode =>
      Object.hash(packId, version, editionYear, source, checksum, installedAt);
}

class KpMasteryRecord {
  const KpMasteryRecord({
    required this.profileId,
    required this.kpId,
    required this.masteryScore,
    required this.attempts,
    required this.correctCount,
    required this.lastPracticedAt,
  });

  final String profileId;
  final String kpId;
  final double masteryScore;
  final int attempts;
  final int correctCount;
  final int lastPracticedAt;

  KpMasteryRecord copyWith({
    double? masteryScore,
    int? attempts,
    int? correctCount,
    int? lastPracticedAt,
  }) {
    return KpMasteryRecord(
      profileId: profileId,
      kpId: kpId,
      masteryScore: masteryScore ?? this.masteryScore,
      attempts: attempts ?? this.attempts,
      correctCount: correctCount ?? this.correctCount,
      lastPracticedAt: lastPracticedAt ?? this.lastPracticedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'kp_id': kpId,
        'mastery_score': masteryScore,
        'attempts': attempts,
        'correct_count': correctCount,
        'last_practiced_at': lastPracticedAt,
      };

  factory KpMasteryRecord.fromJson(Map<String, dynamic> json) {
    return KpMasteryRecord(
      profileId: json['profile_id'] as String,
      kpId: json['kp_id'] as String,
      masteryScore: (json['mastery_score'] as num).toDouble(),
      attempts: (json['attempts'] as num).toInt(),
      correctCount: (json['correct_count'] as num).toInt(),
      lastPracticedAt: (json['last_practiced_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KpMasteryRecord &&
          profileId == other.profileId &&
          kpId == other.kpId &&
          masteryScore == other.masteryScore &&
          attempts == other.attempts &&
          correctCount == other.correctCount &&
          lastPracticedAt == other.lastPracticedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        kpId,
        masteryScore,
        attempts,
        correctCount,
        lastPracticedAt,
      );
}

class DungeonProgressRecord {
  const DungeonProgressRecord({
    required this.profileId,
    required this.dungeonId,
    this.bestStars = 0,
    this.clearCount = 0,
    this.unlocked = false,
    this.lastClearedAt,
  });

  final String profileId;
  final String dungeonId;
  final int bestStars;
  final int clearCount;
  final bool unlocked;
  final int? lastClearedAt;

  bool get isCleared => clearCount > 0;

  DungeonProgressRecord copyWith({
    int? bestStars,
    int? clearCount,
    bool? unlocked,
    int? lastClearedAt,
  }) {
    return DungeonProgressRecord(
      profileId: profileId,
      dungeonId: dungeonId,
      bestStars: bestStars ?? this.bestStars,
      clearCount: clearCount ?? this.clearCount,
      unlocked: unlocked ?? this.unlocked,
      lastClearedAt: lastClearedAt ?? this.lastClearedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'dungeon_id': dungeonId,
        'best_stars': bestStars,
        'clear_count': clearCount,
        'unlocked': unlocked,
        'last_cleared_at': lastClearedAt,
      };

  factory DungeonProgressRecord.fromJson(Map<String, dynamic> json) {
    return DungeonProgressRecord(
      profileId: json['profile_id'] as String,
      dungeonId: json['dungeon_id'] as String,
      bestStars: (json['best_stars'] as num).toInt(),
      clearCount: (json['clear_count'] as num).toInt(),
      unlocked: json['unlocked'] as bool,
      lastClearedAt: (json['last_cleared_at'] as num?)?.toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DungeonProgressRecord &&
          profileId == other.profileId &&
          dungeonId == other.dungeonId &&
          bestStars == other.bestStars &&
          clearCount == other.clearCount &&
          unlocked == other.unlocked &&
          lastClearedAt == other.lastClearedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        dungeonId,
        bestStars,
        clearCount,
        unlocked,
        lastClearedAt,
      );
}

class CompanionStateRecord {
  const CompanionStateRecord({
    required this.profileId,
    required this.companionId,
    this.bondPoints = 0,
    this.evolutionStage = 1,
    this.equippedPetGearId,
    required this.unlockedAt,
    required this.updatedAt,
  });

  final String profileId;
  final String companionId;
  final int bondPoints;
  final int evolutionStage;
  final String? equippedPetGearId;
  final int unlockedAt;
  final int updatedAt;

  CompanionStateRecord copyWith({
    int? bondPoints,
    int? evolutionStage,
    String? equippedPetGearId,
    bool clearEquippedPetGear = false,
    int? unlockedAt,
    int? updatedAt,
  }) {
    return CompanionStateRecord(
      profileId: profileId,
      companionId: companionId,
      bondPoints: bondPoints ?? this.bondPoints,
      evolutionStage: evolutionStage ?? this.evolutionStage,
      equippedPetGearId: clearEquippedPetGear
          ? null
          : (equippedPetGearId ?? this.equippedPetGearId),
      unlockedAt: unlockedAt ?? this.unlockedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'companion_id': companionId,
        'bond_points': bondPoints,
        'evolution_stage': evolutionStage,
        'equipped_pet_gear_id': equippedPetGearId,
        'unlocked_at': unlockedAt,
        'updated_at': updatedAt,
      };

  factory CompanionStateRecord.fromJson(Map<String, dynamic> json) {
    return CompanionStateRecord(
      profileId: json['profile_id'] as String,
      companionId: json['companion_id'] as String,
      bondPoints: (json['bond_points'] as num).toInt(),
      evolutionStage: (json['evolution_stage'] as num).toInt(),
      equippedPetGearId: json['equipped_pet_gear_id'] as String?,
      unlockedAt: (json['unlocked_at'] as num).toInt(),
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CompanionStateRecord &&
          profileId == other.profileId &&
          companionId == other.companionId &&
          bondPoints == other.bondPoints &&
          evolutionStage == other.evolutionStage &&
          equippedPetGearId == other.equippedPetGearId &&
          unlockedAt == other.unlockedAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        companionId,
        bondPoints,
        evolutionStage,
        equippedPetGearId,
        unlockedAt,
        updatedAt,
      );
}

class InventoryItemRecord {
  const InventoryItemRecord({
    required this.profileId,
    required this.rewardId,
    required this.category,
    this.quantity = 1,
    this.upgradeLevel = 1,
    this.equippedSlot,
    required this.unlockedAt,
    required this.updatedAt,
  });

  final String profileId;
  final String rewardId;
  final String category;
  final int quantity;
  final int upgradeLevel;
  final String? equippedSlot;
  final int unlockedAt;
  final int updatedAt;

  InventoryItemRecord copyWith({
    String? category,
    int? quantity,
    int? upgradeLevel,
    String? equippedSlot,
    bool clearEquippedSlot = false,
    int? unlockedAt,
    int? updatedAt,
  }) {
    return InventoryItemRecord(
      profileId: profileId,
      rewardId: rewardId,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      upgradeLevel: upgradeLevel ?? this.upgradeLevel,
      equippedSlot:
          clearEquippedSlot ? null : (equippedSlot ?? this.equippedSlot),
      unlockedAt: unlockedAt ?? this.unlockedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'reward_id': rewardId,
        'category': category,
        'quantity': quantity,
        'upgrade_level': upgradeLevel,
        'equipped_slot': equippedSlot,
        'unlocked_at': unlockedAt,
        'updated_at': updatedAt,
      };

  factory InventoryItemRecord.fromJson(Map<String, dynamic> json) {
    return InventoryItemRecord(
      profileId: json['profile_id'] as String,
      rewardId: json['reward_id'] as String,
      category: json['category'] as String,
      quantity: (json['quantity'] as num).toInt(),
      upgradeLevel: (json['upgrade_level'] as num).toInt(),
      equippedSlot: json['equipped_slot'] as String?,
      unlockedAt: (json['unlocked_at'] as num).toInt(),
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InventoryItemRecord &&
          profileId == other.profileId &&
          rewardId == other.rewardId &&
          category == other.category &&
          quantity == other.quantity &&
          upgradeLevel == other.upgradeLevel &&
          equippedSlot == other.equippedSlot &&
          unlockedAt == other.unlockedAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        rewardId,
        category,
        quantity,
        upgradeLevel,
        equippedSlot,
        unlockedAt,
        updatedAt,
      );
}

class StoryProgressRecord {
  const StoryProgressRecord({
    required this.profileId,
    required this.storyId,
    this.storybookPageId,
    this.completed = false,
    this.lastChoiceIds = const <String>[],
    this.completedAt,
  });

  final String profileId;
  final String storyId;
  final String? storybookPageId;
  final bool completed;
  final List<String> lastChoiceIds;
  final int? completedAt;

  StoryProgressRecord copyWith({
    String? storybookPageId,
    bool? completed,
    List<String>? lastChoiceIds,
    int? completedAt,
  }) {
    return StoryProgressRecord(
      profileId: profileId,
      storyId: storyId,
      storybookPageId: storybookPageId ?? this.storybookPageId,
      completed: completed ?? this.completed,
      lastChoiceIds: lastChoiceIds == null
          ? this.lastChoiceIds
          : List<String>.unmodifiable(lastChoiceIds),
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'story_id': storyId,
        'storybook_page_id': storybookPageId,
        'completed': completed,
        'last_choice_ids': lastChoiceIds,
        'completed_at': completedAt,
      };

  factory StoryProgressRecord.fromJson(Map<String, dynamic> json) {
    final choicesRaw = json['last_choice_ids'] as List<dynamic>? ?? const [];
    return StoryProgressRecord(
      profileId: json['profile_id'] as String,
      storyId: json['story_id'] as String,
      storybookPageId: json['storybook_page_id'] as String?,
      completed: json['completed'] as bool,
      lastChoiceIds: List<String>.unmodifiable(
        choicesRaw.map((e) => e.toString()),
      ),
      completedAt: (json['completed_at'] as num?)?.toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StoryProgressRecord &&
          profileId == other.profileId &&
          storyId == other.storyId &&
          storybookPageId == other.storybookPageId &&
          completed == other.completed &&
          _listEquals(lastChoiceIds, other.lastChoiceIds) &&
          completedAt == other.completedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        storyId,
        storybookPageId,
        completed,
        Object.hashAll(lastChoiceIds),
        completedAt,
      );
}

class SessionLogRecord {
  const SessionLogRecord({
    this.id,
    required this.profileId,
    required this.dungeonId,
    required this.scenarioType,
    required this.subject,
    required this.durationSec,
    required this.correctCount,
    required this.totalCount,
    required this.correctRate,
    required this.hintsUsed,
    required this.starsEarned,
    required this.xpEarned,
    required this.stardustEarned,
    required this.createdAt,
  });

  final int? id;
  final String profileId;
  final String dungeonId;
  final String scenarioType;
  final String subject;
  final int durationSec;
  final int correctCount;
  final int totalCount;
  final double correctRate;
  final int hintsUsed;
  final int starsEarned;
  final int xpEarned;
  final int stardustEarned;
  final int createdAt;

  SessionLogRecord copyWith({int? id}) {
    return SessionLogRecord(
      id: id ?? this.id,
      profileId: profileId,
      dungeonId: dungeonId,
      scenarioType: scenarioType,
      subject: subject,
      durationSec: durationSec,
      correctCount: correctCount,
      totalCount: totalCount,
      correctRate: correctRate,
      hintsUsed: hintsUsed,
      starsEarned: starsEarned,
      xpEarned: xpEarned,
      stardustEarned: stardustEarned,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'profile_id': profileId,
        'dungeon_id': dungeonId,
        'scenario_type': scenarioType,
        'subject': subject,
        'duration_sec': durationSec,
        'correct_count': correctCount,
        'total_count': totalCount,
        'correct_rate': correctRate,
        'hints_used': hintsUsed,
        'stars_earned': starsEarned,
        'xp_earned': xpEarned,
        'stardust_earned': stardustEarned,
        'created_at': createdAt,
      };

  factory SessionLogRecord.fromJson(Map<String, dynamic> json) {
    return SessionLogRecord(
      id: (json['id'] as num?)?.toInt(),
      profileId: json['profile_id'] as String,
      dungeonId: json['dungeon_id'] as String,
      scenarioType: json['scenario_type'] as String,
      subject: json['subject'] as String,
      durationSec: (json['duration_sec'] as num).toInt(),
      correctCount: (json['correct_count'] as num).toInt(),
      totalCount: (json['total_count'] as num).toInt(),
      correctRate: (json['correct_rate'] as num).toDouble(),
      hintsUsed: (json['hints_used'] as num).toInt(),
      starsEarned: (json['stars_earned'] as num).toInt(),
      xpEarned: (json['xp_earned'] as num).toInt(),
      stardustEarned: (json['stardust_earned'] as num).toInt(),
      createdAt: (json['created_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionLogRecord &&
          id == other.id &&
          profileId == other.profileId &&
          dungeonId == other.dungeonId &&
          scenarioType == other.scenarioType &&
          subject == other.subject &&
          durationSec == other.durationSec &&
          correctCount == other.correctCount &&
          totalCount == other.totalCount &&
          correctRate == other.correctRate &&
          hintsUsed == other.hintsUsed &&
          starsEarned == other.starsEarned &&
          xpEarned == other.xpEarned &&
          stardustEarned == other.stardustEarned &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
        id,
        profileId,
        dungeonId,
        scenarioType,
        subject,
        durationSec,
        correctCount,
        totalCount,
        correctRate,
        hintsUsed,
        starsEarned,
        xpEarned,
        stardustEarned,
        createdAt,
      );
}

class MistakeRecord {
  const MistakeRecord({
    this.id,
    required this.profileId,
    required this.questionId,
    required this.kpId,
    required this.wrongAnswerJson,
    this.errorTags = const <String>[],
    this.srsStage = 0,
    required this.nextReviewAt,
    this.resolvedAt,
    required this.createdAt,
  });

  final int? id;
  final String profileId;
  final String questionId;
  final String kpId;
  final String wrongAnswerJson;
  final List<String> errorTags;
  final int srsStage;
  final int nextReviewAt;
  final int? resolvedAt;
  final int createdAt;

  bool get isResolved => resolvedAt != null;

  MistakeRecord copyWith({
    int? id,
    String? kpId,
    String? wrongAnswerJson,
    List<String>? errorTags,
    int? srsStage,
    int? nextReviewAt,
    int? resolvedAt,
    bool clearResolvedAt = false,
    int? createdAt,
  }) {
    return MistakeRecord(
      id: id ?? this.id,
      profileId: profileId,
      questionId: questionId,
      kpId: kpId ?? this.kpId,
      wrongAnswerJson: wrongAnswerJson ?? this.wrongAnswerJson,
      errorTags: errorTags == null
          ? this.errorTags
          : List<String>.unmodifiable(errorTags),
      srsStage: srsStage ?? this.srsStage,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'profile_id': profileId,
        'question_id': questionId,
        'kp_id': kpId,
        'wrong_answer_json': wrongAnswerJson,
        'error_tags': errorTags,
        'srs_stage': srsStage,
        'next_review_at': nextReviewAt,
        'resolved_at': resolvedAt,
        'created_at': createdAt,
      };

  factory MistakeRecord.fromJson(Map<String, dynamic> json) {
    final tagsRaw = json['error_tags'] as List<dynamic>? ?? const [];
    return MistakeRecord(
      id: (json['id'] as num?)?.toInt(),
      profileId: json['profile_id'] as String,
      questionId: json['question_id'] as String,
      kpId: json['kp_id'] as String,
      wrongAnswerJson: json['wrong_answer_json'] as String,
      errorTags: List<String>.unmodifiable(tagsRaw.map((e) => e.toString())),
      srsStage: (json['srs_stage'] as num).toInt(),
      nextReviewAt: (json['next_review_at'] as num).toInt(),
      resolvedAt: (json['resolved_at'] as num?)?.toInt(),
      createdAt: (json['created_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MistakeRecord &&
          id == other.id &&
          profileId == other.profileId &&
          questionId == other.questionId &&
          kpId == other.kpId &&
          wrongAnswerJson == other.wrongAnswerJson &&
          _listEquals(errorTags, other.errorTags) &&
          srsStage == other.srsStage &&
          nextReviewAt == other.nextReviewAt &&
          resolvedAt == other.resolvedAt &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
        id,
        profileId,
        questionId,
        kpId,
        wrongAnswerJson,
        Object.hashAll(errorTags),
        srsStage,
        nextReviewAt,
        resolvedAt,
        createdAt,
      );
}

class DailyQuestRecord {
  const DailyQuestRecord({
    required this.id,
    required this.profileId,
    required this.dateKey,
    required this.templateId,
    required this.cadence,
    required this.targetCount,
    this.progressCount = 0,
    this.claimed = false,
    required this.updatedAt,
  });

  final String id;
  final String profileId;
  final String dateKey;
  final String templateId;
  final String cadence;
  final int targetCount;
  final int progressCount;
  final bool claimed;
  final int updatedAt;

  bool get isCompleted => progressCount >= targetCount;

  DailyQuestRecord copyWith({
    int? targetCount,
    int? progressCount,
    bool? claimed,
    int? updatedAt,
  }) {
    return DailyQuestRecord(
      id: id,
      profileId: profileId,
      dateKey: dateKey,
      templateId: templateId,
      cadence: cadence,
      targetCount: targetCount ?? this.targetCount,
      progressCount: progressCount ?? this.progressCount,
      claimed: claimed ?? this.claimed,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'profile_id': profileId,
        'date_key': dateKey,
        'template_id': templateId,
        'cadence': cadence,
        'target_count': targetCount,
        'progress_count': progressCount,
        'claimed': claimed,
        'updated_at': updatedAt,
      };

  factory DailyQuestRecord.fromJson(Map<String, dynamic> json) {
    return DailyQuestRecord(
      id: json['id'] as String,
      profileId: json['profile_id'] as String,
      dateKey: json['date_key'] as String,
      templateId: json['template_id'] as String,
      cadence: json['cadence'] as String,
      targetCount: (json['target_count'] as num).toInt(),
      progressCount: (json['progress_count'] as num).toInt(),
      claimed: json['claimed'] as bool,
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyQuestRecord &&
          id == other.id &&
          profileId == other.profileId &&
          dateKey == other.dateKey &&
          templateId == other.templateId &&
          cadence == other.cadence &&
          targetCount == other.targetCount &&
          progressCount == other.progressCount &&
          claimed == other.claimed &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        profileId,
        dateKey,
        templateId,
        cadence,
        targetCount,
        progressCount,
        claimed,
        updatedAt,
      );
}

class ParentSettingsRecord {
  const ParentSettingsRecord({
    required this.profileId,
    this.pinHash,
    this.enabledGrades = const <int>[1],
    this.enabledSubjects = const <String>[
      'chinese',
      'math',
      'english',
      'literacy',
    ],
    this.dailyLimitMinutes = 40,
    this.eyeRestIntervalMinutes = 20,
    this.dailyQuestTarget = 3,
    this.bgmEnabled = true,
    this.sfxEnabled = true,
    this.voiceAutoPlay = true,
    required this.updatedAt,
  });

  final String profileId;
  final String? pinHash;
  final List<int> enabledGrades;
  final List<String> enabledSubjects;
  final int dailyLimitMinutes;
  final int eyeRestIntervalMinutes;
  final int dailyQuestTarget;
  final bool bgmEnabled;
  final bool sfxEnabled;
  final bool voiceAutoPlay;
  final int updatedAt;

  ParentSettingsRecord copyWith({
    String? pinHash,
    bool clearPinHash = false,
    List<int>? enabledGrades,
    List<String>? enabledSubjects,
    int? dailyLimitMinutes,
    int? eyeRestIntervalMinutes,
    int? dailyQuestTarget,
    bool? bgmEnabled,
    bool? sfxEnabled,
    bool? voiceAutoPlay,
    int? updatedAt,
  }) {
    return ParentSettingsRecord(
      profileId: profileId,
      pinHash: clearPinHash ? null : (pinHash ?? this.pinHash),
      enabledGrades: enabledGrades == null
          ? this.enabledGrades
          : List<int>.unmodifiable(enabledGrades),
      enabledSubjects: enabledSubjects == null
          ? this.enabledSubjects
          : List<String>.unmodifiable(enabledSubjects),
      dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
      eyeRestIntervalMinutes:
          eyeRestIntervalMinutes ?? this.eyeRestIntervalMinutes,
      dailyQuestTarget: dailyQuestTarget ?? this.dailyQuestTarget,
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      voiceAutoPlay: voiceAutoPlay ?? this.voiceAutoPlay,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'pin_hash': pinHash,
        'enabled_grades': enabledGrades,
        'enabled_subjects': enabledSubjects,
        'daily_limit_minutes': dailyLimitMinutes,
        'eye_rest_interval_minutes': eyeRestIntervalMinutes,
        'daily_quest_target': dailyQuestTarget,
        'bgm_enabled': bgmEnabled,
        'sfx_enabled': sfxEnabled,
        'voice_auto_play': voiceAutoPlay,
        'updated_at': updatedAt,
      };

  factory ParentSettingsRecord.fromJson(Map<String, dynamic> json) {
    final gradesRaw = json['enabled_grades'] as List<dynamic>? ?? const <int>[1];
    final subjectsRaw = json['enabled_subjects'] as List<dynamic>? ??
        const <String>['chinese', 'math', 'english', 'literacy'];
    return ParentSettingsRecord(
      profileId: json['profile_id'] as String,
      pinHash: json['pin_hash'] as String?,
      enabledGrades: List<int>.unmodifiable(
        gradesRaw.map((e) => (e as num).toInt()),
      ),
      enabledSubjects: List<String>.unmodifiable(
        subjectsRaw.map((e) => e.toString()),
      ),
      dailyLimitMinutes: (json['daily_limit_minutes'] as num).toInt(),
      eyeRestIntervalMinutes:
          (json['eye_rest_interval_minutes'] as num).toInt(),
      dailyQuestTarget: (json['daily_quest_target'] as num).toInt(),
      bgmEnabled: json['bgm_enabled'] as bool,
      sfxEnabled: json['sfx_enabled'] as bool,
      voiceAutoPlay: json['voice_auto_play'] as bool,
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParentSettingsRecord &&
          profileId == other.profileId &&
          pinHash == other.pinHash &&
          _listEquals(enabledGrades, other.enabledGrades) &&
          _listEquals(enabledSubjects, other.enabledSubjects) &&
          dailyLimitMinutes == other.dailyLimitMinutes &&
          eyeRestIntervalMinutes == other.eyeRestIntervalMinutes &&
          dailyQuestTarget == other.dailyQuestTarget &&
          bgmEnabled == other.bgmEnabled &&
          sfxEnabled == other.sfxEnabled &&
          voiceAutoPlay == other.voiceAutoPlay &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        pinHash,
        Object.hashAll(enabledGrades),
        Object.hashAll(enabledSubjects),
        dailyLimitMinutes,
        eyeRestIntervalMinutes,
        dailyQuestTarget,
        bgmEnabled,
        sfxEnabled,
        voiceAutoPlay,
        updatedAt,
      );
}

class StreakStateRecord {
  const StreakStateRecord({
    required this.profileId,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lastCheckinDateKey,
    required this.restCardMonthKey,
    this.restCardsRemaining = 2,
    this.checkedInDates = const <String>[],
    this.restCardUsedDates = const <String>[],
    this.claimedMilestones = const <int>[],
    required this.updatedAt,
  });

  final String profileId;
  final int currentStreak;
  final int longestStreak;
  final String? lastCheckinDateKey;
  final String restCardMonthKey;
  final int restCardsRemaining;
  final List<String> checkedInDates;
  final List<String> restCardUsedDates;
  final List<int> claimedMilestones;
  final int updatedAt;

  StreakStateRecord copyWith({
    int? currentStreak,
    int? longestStreak,
    String? lastCheckinDateKey,
    bool clearLastCheckinDateKey = false,
    String? restCardMonthKey,
    int? restCardsRemaining,
    List<String>? checkedInDates,
    List<String>? restCardUsedDates,
    List<int>? claimedMilestones,
    int? updatedAt,
  }) {
    return StreakStateRecord(
      profileId: profileId,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      lastCheckinDateKey: clearLastCheckinDateKey
          ? null
          : (lastCheckinDateKey ?? this.lastCheckinDateKey),
      restCardMonthKey: restCardMonthKey ?? this.restCardMonthKey,
      restCardsRemaining: restCardsRemaining ?? this.restCardsRemaining,
      checkedInDates: checkedInDates == null
          ? this.checkedInDates
          : List<String>.unmodifiable(checkedInDates),
      restCardUsedDates: restCardUsedDates == null
          ? this.restCardUsedDates
          : List<String>.unmodifiable(restCardUsedDates),
      claimedMilestones: claimedMilestones == null
          ? this.claimedMilestones
          : List<int>.unmodifiable(claimedMilestones),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'current_streak': currentStreak,
        'longest_streak': longestStreak,
        'last_checkin_date_key': lastCheckinDateKey,
        'rest_card_month_key': restCardMonthKey,
        'rest_cards_remaining': restCardsRemaining,
        'checked_in_dates': checkedInDates,
        'rest_card_used_dates': restCardUsedDates,
        'claimed_milestones': claimedMilestones,
        'updated_at': updatedAt,
      };

  factory StreakStateRecord.fromJson(Map<String, dynamic> json) {
    final checkedInRaw = json['checked_in_dates'] as List<dynamic>? ?? const [];
    final restUsedRaw =
        json['rest_card_used_dates'] as List<dynamic>? ?? const [];
    final claimedRaw = json['claimed_milestones'] as List<dynamic>? ?? const [];
    return StreakStateRecord(
      profileId: json['profile_id'] as String,
      currentStreak: (json['current_streak'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longest_streak'] as num?)?.toInt() ?? 0,
      lastCheckinDateKey: json['last_checkin_date_key'] as String?,
      restCardMonthKey: json['rest_card_month_key'] as String,
      restCardsRemaining: (json['rest_cards_remaining'] as num?)?.toInt() ?? 2,
      checkedInDates: List<String>.unmodifiable(
        checkedInRaw.map((e) => e.toString()),
      ),
      restCardUsedDates: List<String>.unmodifiable(
        restUsedRaw.map((e) => e.toString()),
      ),
      claimedMilestones: List<int>.unmodifiable(
        claimedRaw.map((e) => (e as num).toInt()),
      ),
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StreakStateRecord &&
          profileId == other.profileId &&
          currentStreak == other.currentStreak &&
          longestStreak == other.longestStreak &&
          lastCheckinDateKey == other.lastCheckinDateKey &&
          restCardMonthKey == other.restCardMonthKey &&
          restCardsRemaining == other.restCardsRemaining &&
          _listEquals(checkedInDates, other.checkedInDates) &&
          _listEquals(restCardUsedDates, other.restCardUsedDates) &&
          _listEquals(claimedMilestones, other.claimedMilestones) &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        currentStreak,
        longestStreak,
        lastCheckinDateKey,
        restCardMonthKey,
        restCardsRemaining,
        Object.hashAll(checkedInDates),
        Object.hashAll(restCardUsedDates),
        Object.hashAll(claimedMilestones),
        updatedAt,
      );
}

class ShopWeeklyPurchaseRecord {
  const ShopWeeklyPurchaseRecord({
    required this.profileId,
    required this.weekKey,
    required this.shopItemId,
    this.purchasedCount = 0,
    required this.updatedAt,
  });

  final String profileId;
  final String weekKey;
  final String shopItemId;
  final int purchasedCount;
  final int updatedAt;

  ShopWeeklyPurchaseRecord copyWith({
    int? purchasedCount,
    int? updatedAt,
  }) {
    return ShopWeeklyPurchaseRecord(
      profileId: profileId,
      weekKey: weekKey,
      shopItemId: shopItemId,
      purchasedCount: purchasedCount ?? this.purchasedCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'week_key': weekKey,
        'shop_item_id': shopItemId,
        'purchased_count': purchasedCount,
        'updated_at': updatedAt,
      };

  factory ShopWeeklyPurchaseRecord.fromJson(Map<String, dynamic> json) {
    return ShopWeeklyPurchaseRecord(
      profileId: json['profile_id'] as String,
      weekKey: json['week_key'] as String,
      shopItemId: json['shop_item_id'] as String,
      purchasedCount: (json['purchased_count'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ShopWeeklyPurchaseRecord &&
          profileId == other.profileId &&
          weekKey == other.weekKey &&
          shopItemId == other.shopItemId &&
          purchasedCount == other.purchasedCount &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        weekKey,
        shopItemId,
        purchasedCount,
        updatedAt,
      );
}

class DailyPacingStateRecord {
  const DailyPacingStateRecord({
    required this.profileId,
    required this.dateKey,
    this.accumulatedSec = 0,
    this.continuousSec = 0,
    this.extraGrantedMinutes = 0,
    this.eyeRestBreaksTaken = 0,
    required this.updatedAt,
  });

  final String profileId;
  final String dateKey;
  final int accumulatedSec;
  final int continuousSec;
  final int extraGrantedMinutes;
  final int eyeRestBreaksTaken;
  final int updatedAt;

  DailyPacingStateRecord copyWith({
    int? accumulatedSec,
    int? continuousSec,
    int? extraGrantedMinutes,
    int? eyeRestBreaksTaken,
    int? updatedAt,
  }) {
    return DailyPacingStateRecord(
      profileId: profileId,
      dateKey: dateKey,
      accumulatedSec: accumulatedSec ?? this.accumulatedSec,
      continuousSec: continuousSec ?? this.continuousSec,
      extraGrantedMinutes: extraGrantedMinutes ?? this.extraGrantedMinutes,
      eyeRestBreaksTaken: eyeRestBreaksTaken ?? this.eyeRestBreaksTaken,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'date_key': dateKey,
        'accumulated_sec': accumulatedSec,
        'continuous_sec': continuousSec,
        'extra_granted_minutes': extraGrantedMinutes,
        'eye_rest_breaks_taken': eyeRestBreaksTaken,
        'updated_at': updatedAt,
      };

  factory DailyPacingStateRecord.fromJson(Map<String, dynamic> json) {
    return DailyPacingStateRecord(
      profileId: json['profile_id'] as String,
      dateKey: json['date_key'] as String,
      accumulatedSec: (json['accumulated_sec'] as num?)?.toInt() ?? 0,
      continuousSec: (json['continuous_sec'] as num?)?.toInt() ?? 0,
      extraGrantedMinutes: (json['extra_granted_minutes'] as num?)?.toInt() ?? 0,
      eyeRestBreaksTaken: (json['eye_rest_breaks_taken'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updated_at'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyPacingStateRecord &&
          profileId == other.profileId &&
          dateKey == other.dateKey &&
          accumulatedSec == other.accumulatedSec &&
          continuousSec == other.continuousSec &&
          extraGrantedMinutes == other.extraGrantedMinutes &&
          eyeRestBreaksTaken == other.eyeRestBreaksTaken &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        dateKey,
        accumulatedSec,
        continuousSec,
        extraGrantedMinutes,
        eyeRestBreaksTaken,
        updatedAt,
      );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
