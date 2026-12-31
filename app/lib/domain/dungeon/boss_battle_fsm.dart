import '../equipment/equipment_bonus_calculator.dart';
import '../pack_models/dungeon_models.dart';

/// Playful, non-scary picture-book expressions for the unit Boss.
enum BossExpression {
  playful,
  surprised,
  giggling,
  applauding,
}

/// Discrete domain events produced by [BossBattleFsm] transitions for stage
/// animation & SFX synchronization.
enum BossBattleAction {
  intro,
  beamHit,
  bossDefeated,
  leafShieldAbsorbed,
  heartTouched,
  gentleHeartProtected,
}

/// Immutable state snapshot of a humorous, non-punitive Boss beam battle.
///
/// Child-safety guarantees:
/// - Wrong answers NEVER drop hearts below [BossBattleFsm.kMinProtectedHearts] (1).
/// - A child is NEVER kicked out with a harsh "Game Over / Failed" screen.
/// - Holding `rew.skill.leaf_shield`, wearing `boss_shield_plus_one` equipment
///   (e.g. `rew.equip.leaf_cloak`), or a companion with `boss_shield_plus_one`
///   absorbs the first wrong answer harmlessly when `helperSkillAllowed == true`
///   (globally capped at 1 shield charge).
class BossBattleState {
  const BossBattleState({
    required this.bossName,
    required this.maxShieldPoints,
    required this.remainingShieldPoints,
    required this.starlightBeamCount,
    required this.maxHearts,
    required this.remainingHearts,
    required this.helperSkillAllowed,
    required this.leafShieldCharges,
    required this.leafShieldConsumedCount,
    required this.lastAction,
    required this.bossExpression,
    required this.statusMessage,
  });

  final String bossName;
  final int maxShieldPoints;
  final int remainingShieldPoints;
  final int starlightBeamCount;
  final int maxHearts;
  final int remainingHearts;
  final bool helperSkillAllowed;
  final int leafShieldCharges;
  final int leafShieldConsumedCount;
  final BossBattleAction lastAction;
  final BossExpression bossExpression;
  final String statusMessage;

  bool get isDefeated => remainingShieldPoints <= 0;
  bool get hasActiveLeafShield => leafShieldCharges > 0;
  int get shieldsBroken => maxShieldPoints - remainingShieldPoints;
  double get shieldBreakFraction =>
      maxShieldPoints <= 0 ? 1.0 : shieldsBroken / maxShieldPoints;

  BossBattleState copyWith({
    int? remainingShieldPoints,
    int? starlightBeamCount,
    int? remainingHearts,
    int? leafShieldCharges,
    int? leafShieldConsumedCount,
    BossBattleAction? lastAction,
    BossExpression? bossExpression,
    String? statusMessage,
  }) {
    return BossBattleState(
      bossName: bossName,
      maxShieldPoints: maxShieldPoints,
      remainingShieldPoints:
          remainingShieldPoints ?? this.remainingShieldPoints,
      starlightBeamCount: starlightBeamCount ?? this.starlightBeamCount,
      maxHearts: maxHearts,
      remainingHearts: remainingHearts ?? this.remainingHearts,
      helperSkillAllowed: helperSkillAllowed,
      leafShieldCharges: leafShieldCharges ?? this.leafShieldCharges,
      leafShieldConsumedCount:
          leafShieldConsumedCount ?? this.leafShieldConsumedCount,
      lastAction: lastAction ?? this.lastAction,
      bossExpression: bossExpression ?? this.bossExpression,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

/// Pure-Dart finite state machine driving `boss_beam_battle` encounters
/// aligned with `content-spec/schemas/dungeon.schema.json#boss_config`.
class BossBattleFsm {
  const BossBattleFsm();

  static const int kDefaultMaxHearts = 3;
  static const int kMinProtectedHearts = 1;
  static const int kMaxLeafShieldCharges = 1;
  static const String kLeafShieldRewardId = 'rew.skill.leaf_shield';
  static const String kBossShieldPetSkillCode = 'boss_shield_plus_one';

  BossBattleState start({
    required BossConfig bossConfig,
    bool hasLeafShieldSkill = false,
    EquipmentBonusSummary equipmentBonuses = EquipmentBonusSummary.zero,
    int maxHearts = kDefaultMaxHearts,
    int leafShieldChargesOverride = 1,
  }) {
    final safeShields =
        bossConfig.shieldPoints < 1 ? 1 : bossConfig.shieldPoints;
    final safeHearts =
        maxHearts < kMinProtectedHearts ? kMinProtectedHearts : maxHearts;
    final hasAnyShieldSource =
        hasLeafShieldSkill || equipmentBonuses.bossShieldPlusOne > 0;
    final requestedCharges =
        leafShieldChargesOverride < 1 ? 1 : leafShieldChargesOverride;
    final safeLeafCharges = bossConfig.helperSkillAllowed && hasAnyShieldSource
        ? (requestedCharges > kMaxLeafShieldCharges
            ? kMaxLeafShieldCharges
            : requestedCharges)
        : 0;

    return BossBattleState(
      bossName: bossConfig.bossName,
      maxShieldPoints: safeShields,
      remainingShieldPoints: safeShields,
      starlightBeamCount: 0,
      maxHearts: safeHearts,
      remainingHearts: safeHearts,
      helperSkillAllowed: bossConfig.helperSkillAllowed,
      leafShieldCharges: safeLeafCharges,
      leafShieldConsumedCount: 0,
      lastAction: BossBattleAction.intro,
      bossExpression: BossExpression.playful,
      statusMessage:
          '${bossConfig.bossName}举起了 $safeShields 层搞笑护盾，答对题目发射彩虹星光射线吧！',
    );
  }

  /// Fires a rainbow starlight beam that breaks 1 layer of Boss shield.
  BossBattleState onCorrectAnswer(BossBattleState state) {
    final nextShields =
        (state.remainingShieldPoints - 1).clamp(0, state.maxShieldPoints);
    final nextBeams = state.starlightBeamCount + 1;
    final defeated = nextShields == 0;

    return state.copyWith(
      remainingShieldPoints: nextShields,
      starlightBeamCount: nextBeams,
      lastAction:
          defeated ? BossBattleAction.bossDefeated : BossBattleAction.beamHit,
      bossExpression:
          defeated ? BossExpression.applauding : BossExpression.surprised,
      statusMessage: defeated
          ? '太厉害啦！彩虹星光射线敲开了全部护盾，${state.bossName}鼓掌认输啦！'
          : '彩虹星光射线命中！还剩 $nextShields 层护盾，继续加油！',
    );
  }

  /// Handles a wrong answer non-punitively:
  /// 1. Consumes 1 leaf shield charge if available (zero heart loss).
  /// 2. Otherwise softens hearts down to a minimum of 1 warm protected heart.
  /// 3. Never terminates or kicks the child out of the encounter.
  BossBattleState onWrongAnswer(BossBattleState state) {
    if (state.isDefeated) {
      return state;
    }

    if (state.leafShieldCharges > 0) {
      return state.copyWith(
        leafShieldCharges: state.leafShieldCharges - 1,
        leafShieldConsumedCount: state.leafShieldConsumedCount + 1,
        lastAction: BossBattleAction.leafShieldAbsorbed,
        bossExpression: BossExpression.surprised,
        statusMessage: '护盾叶子稳稳挡住了顽皮反弹，心心一点没少！再试一次吧！',
      );
    }

    if (state.remainingHearts > kMinProtectedHearts) {
      final nextHearts = state.remainingHearts - 1;
      return state.copyWith(
        remainingHearts: nextHearts,
        lastAction: BossBattleAction.heartTouched,
        bossExpression: BossExpression.giggling,
        statusMessage: '差一点点哦！伙伴在身边为你打气，看看提示再发射星光射线吧！',
      );
    }

    // Non-punitive floor: keep at least 1 warm heart and encourage retry.
    return state.copyWith(
      remainingHearts: kMinProtectedHearts,
      lastAction: BossBattleAction.gentleHeartProtected,
      bossExpression: BossExpression.giggling,
      statusMessage: '最后 1 颗温暖心心永远守护着你！别着急，点开小伙伴提示再试一次吧！',
    );
  }
}
