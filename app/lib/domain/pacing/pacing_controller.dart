import '../models/domain_entities.dart';
import '../quests/date_key_utils.dart';

/// Finite state machine phases for eye-care rest and daily playtime pacing.
enum PacingPhase {
  /// Normal learning & camp exploration.
  active,

  /// Continuous study reached `eyeRestIntervalMinutes` (default 20 min = 1200s);
  /// displays gentle companion eye-rest prompt.
  eyeRestDue,

  /// Child is taking the guided short eye-rest stretch countdown (default 20s).
  eyeRestBreak,

  /// Daily limit reached while `isInActiveSession == true`: allows the child to
  /// finish the current stage and claim full rewards without interruption.
  dailyCapGracefulFinish,

  /// Daily limit reached outside an active stage (or immediately after finishing
  /// the graceful stage): shows "Today's Adventure Completed" until parent
  /// grants extra minutes or the next local calendar day begins.
  dailyLimitReached,
}

/// Immutable state snapshot managed by [PacingController].
class PacingState {
  const PacingState({
    required this.profileId,
    required this.dateKey,
    required this.phase,
    required this.accumulatedSec,
    required this.continuousSec,
    required this.dailyLimitMinutes,
    required this.eyeRestIntervalMinutes,
    required this.extraGrantedMinutes,
    required this.eyeRestBreaksTaken,
    required this.eyeRestCountdownRemainingSec,
    required this.isInActiveSession,
    required this.pendingGracefulFinish,
    required this.isPaused,
    required this.updatedAt,
  });

  final String profileId;
  final String dateKey;
  final PacingPhase phase;
  final int accumulatedSec;
  final int continuousSec;
  final int dailyLimitMinutes;
  final int eyeRestIntervalMinutes;
  final int extraGrantedMinutes;
  final int eyeRestBreaksTaken;
  final int eyeRestCountdownRemainingSec;
  final bool isInActiveSession;
  final bool pendingGracefulFinish;
  final bool isPaused;
  final int updatedAt;

  /// Effective daily limit in seconds, including parent-granted extensions.
  int get effectiveDailyLimitSec =>
      (dailyLimitMinutes + extraGrantedMinutes) * 60;

  /// Eye-rest interval threshold in seconds.
  int get eyeRestIntervalSec => eyeRestIntervalMinutes * 60;

  /// Remaining seconds before hitting today's limit (never negative).
  int get remainingDailySec {
    final diff = effectiveDailyLimitSec - accumulatedSec;
    return diff < 0 ? 0 : diff;
  }

  /// Remaining seconds before the next gentle eye-rest reminder (never negative).
  int get remainingUntilEyeRestSec {
    final diff = eyeRestIntervalSec - continuousSec;
    return diff < 0 ? 0 : diff;
  }

  bool get isEyeRestOverlayVisible =>
      phase == PacingPhase.eyeRestDue || phase == PacingPhase.eyeRestBreak;

  bool get isDailyLimitReached => phase == PacingPhase.dailyLimitReached;

  /// Alias matching spec wording (`dailyCompleted`).
  bool get isDailyCompleted => isDailyLimitReached;

  bool get isGracefulFinishBannerVisible =>
      phase == PacingPhase.dailyCapGracefulFinish && pendingGracefulFinish;

  bool get shouldBlockNewSessions => isDailyLimitReached;

  /// Converts pacing counters into the persistence entity for `daily_pacing_states`.
  DailyPacingStateRecord toPersistenceRecord() {
    return DailyPacingStateRecord(
      profileId: profileId,
      dateKey: dateKey,
      accumulatedSec: accumulatedSec,
      continuousSec: continuousSec,
      extraGrantedMinutes: extraGrantedMinutes,
      eyeRestBreaksTaken: eyeRestBreaksTaken,
      updatedAt: updatedAt,
    );
  }

  PacingState copyWith({
    String? dateKey,
    PacingPhase? phase,
    int? accumulatedSec,
    int? continuousSec,
    int? dailyLimitMinutes,
    int? eyeRestIntervalMinutes,
    int? extraGrantedMinutes,
    int? eyeRestBreaksTaken,
    int? eyeRestCountdownRemainingSec,
    bool? isInActiveSession,
    bool? pendingGracefulFinish,
    bool? isPaused,
    int? updatedAt,
  }) {
    return PacingState(
      profileId: profileId,
      dateKey: dateKey ?? this.dateKey,
      phase: phase ?? this.phase,
      accumulatedSec: accumulatedSec ?? this.accumulatedSec,
      continuousSec: continuousSec ?? this.continuousSec,
      dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
      eyeRestIntervalMinutes:
          eyeRestIntervalMinutes ?? this.eyeRestIntervalMinutes,
      extraGrantedMinutes: extraGrantedMinutes ?? this.extraGrantedMinutes,
      eyeRestBreaksTaken: eyeRestBreaksTaken ?? this.eyeRestBreaksTaken,
      eyeRestCountdownRemainingSec:
          eyeRestCountdownRemainingSec ?? this.eyeRestCountdownRemainingSec,
      isInActiveSession: isInActiveSession ?? this.isInActiveSession,
      pendingGracefulFinish:
          pendingGracefulFinish ?? this.pendingGracefulFinish,
      isPaused: isPaused ?? this.isPaused,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PacingState &&
          profileId == other.profileId &&
          dateKey == other.dateKey &&
          phase == other.phase &&
          accumulatedSec == other.accumulatedSec &&
          continuousSec == other.continuousSec &&
          dailyLimitMinutes == other.dailyLimitMinutes &&
          eyeRestIntervalMinutes == other.eyeRestIntervalMinutes &&
          extraGrantedMinutes == other.extraGrantedMinutes &&
          eyeRestBreaksTaken == other.eyeRestBreaksTaken &&
          eyeRestCountdownRemainingSec == other.eyeRestCountdownRemainingSec &&
          isInActiveSession == other.isInActiveSession &&
          pendingGracefulFinish == other.pendingGracefulFinish &&
          isPaused == other.isPaused &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        profileId,
        dateKey,
        phase,
        accumulatedSec,
        continuousSec,
        dailyLimitMinutes,
        eyeRestIntervalMinutes,
        extraGrantedMinutes,
        eyeRestBreaksTaken,
        eyeRestCountdownRemainingSec,
        isInActiveSession,
        pendingGracefulFinish,
        isPaused,
        updatedAt,
      );
}

/// Pure-Dart finite state machine enforcing gentle eye-care reminders (default
/// 20 min = 1200s) and daily playtime caps with graceful stage completion
/// (default 40 min = 2400s).
///
/// Child-safety guarantees:
/// - Never interrupts an in-progress stage or forfeits rewards when the daily
///   cap hits mid-stage (`isInActiveSession == true` -> `pendingGracefulFinish = true`).
/// - Immediately transitions to `dailyLimitReached` once the child exits the
///   stage after claiming rewards, persisting across cold restarts until parent
///   extension (`+15` min) or next local calendar day.
/// - Pauses timer cleanly when app is backgrounded (`isPaused == true`).
class PacingController {
  const PacingController();

  static const int kDefaultDailyLimitMinutes = 40;
  static const int kMinDailyLimitMinutes = 15;
  static const int kMaxDailyLimitMinutes = 90;

  static const int kDefaultEyeRestIntervalMinutes = 20;
  static const int kMinEyeRestIntervalMinutes = 10;
  static const int kMaxEyeRestIntervalMinutes = 40;

  static const int kDefaultEyeRestBreakSeconds = 20;
  static const int kDefaultParentExtensionMinutes = 15;

  /// Creates or restores today's [PacingState] from persisted [DailyPacingStateRecord]
  /// and [ParentSettingsRecord]. Automatically resets counters on a new local day.
  PacingState initialize({
    required String profileId,
    required DateTime localNow,
    required int nowMs,
    DailyPacingStateRecord? persistedRecord,
    ParentSettingsRecord? settings,
    bool isInActiveSession = false,
  }) {
    final todayKey = LocalDateKeys.formatDateKey(localNow);
    final dailyLimitMin = _clampDailyLimitMinutes(
      settings?.dailyLimitMinutes ?? kDefaultDailyLimitMinutes,
    );
    final eyeRestMin = _clampEyeRestMinutes(
      settings?.eyeRestIntervalMinutes ?? kDefaultEyeRestIntervalMinutes,
    );

    final sameDay =
        persistedRecord != null && persistedRecord.dateKey == todayKey;
    final accumulated =
        sameDay ? (persistedRecord.accumulatedSec < 0 ? 0 : persistedRecord.accumulatedSec) : 0;
    final continuous =
        sameDay ? (persistedRecord.continuousSec < 0 ? 0 : persistedRecord.continuousSec) : 0;
    final extraMin = sameDay
        ? (persistedRecord.extraGrantedMinutes < 0
            ? 0
            : persistedRecord.extraGrantedMinutes)
        : 0;
    final breaksTaken = sameDay
        ? (persistedRecord.eyeRestBreaksTaken < 0
            ? 0
            : persistedRecord.eyeRestBreaksTaken)
        : 0;

    final base = PacingState(
      profileId: profileId,
      dateKey: todayKey,
      phase: PacingPhase.active,
      accumulatedSec: accumulated,
      continuousSec: continuous,
      dailyLimitMinutes: dailyLimitMin,
      eyeRestIntervalMinutes: eyeRestMin,
      extraGrantedMinutes: extraMin,
      eyeRestBreaksTaken: breaksTaken,
      eyeRestCountdownRemainingSec: 0,
      isInActiveSession: isInActiveSession,
      pendingGracefulFinish: false,
      isPaused: false,
      updatedAt: nowMs,
    );

    return _evaluateThresholds(base);
  }

  /// Advances the pacing state machine by [elapsedSeconds] at [localNow].
  PacingState tick(
    PacingState state, {
    required int elapsedSeconds,
    required DateTime localNow,
    required int nowMs,
  }) {
    var current = syncLocalDate(state, localNow: localNow, nowMs: nowMs);
    if (elapsedSeconds <= 0 || current.isPaused) {
      return current;
    }

    if (current.phase == PacingPhase.dailyLimitReached) {
      return current.copyWith(updatedAt: nowMs);
    }

    if (current.phase == PacingPhase.eyeRestDue) {
      return current.copyWith(updatedAt: nowMs);
    }

    if (current.phase == PacingPhase.eyeRestBreak) {
      final remaining = current.eyeRestCountdownRemainingSec - elapsedSeconds;
      if (remaining <= 0) {
        return completeEyeRest(current, nowMs: nowMs);
      }
      return current.copyWith(
        eyeRestCountdownRemainingSec: remaining,
        updatedAt: nowMs,
      );
    }

    // Active or dailyCapGracefulFinish: track cumulative & continuous seconds.
    final nextAccumulated = current.accumulatedSec + elapsedSeconds;
    final nextContinuous = current.continuousSec + elapsedSeconds;

    current = current.copyWith(
      accumulatedSec: nextAccumulated,
      continuousSec: nextContinuous,
      updatedAt: nowMs,
    );

    return _evaluateThresholds(current);
  }

  /// Updates whether the child is currently inside an active playable stage or
  /// preview session. Exiting a session when daily limit was reached (or
  /// `pendingGracefulFinish == true`) transitions immediately to [PacingPhase.dailyLimitReached].
  PacingState setInActiveSession(
    PacingState state, {
    required bool isInActiveSession,
    required int nowMs,
  }) {
    final next = state.copyWith(
      isInActiveSession: isInActiveSession,
      updatedAt: nowMs,
    );

    if (!isInActiveSession &&
        (next.pendingGracefulFinish ||
            next.accumulatedSec >= next.effectiveDailyLimitSec)) {
      return next.copyWith(
        phase: PacingPhase.dailyLimitReached,
        pendingGracefulFinish: false,
        eyeRestCountdownRemainingSec: 0,
      );
    }

    if (isInActiveSession &&
        next.phase == PacingPhase.active &&
        next.accumulatedSec >= next.effectiveDailyLimitSec) {
      return next.copyWith(
        phase: PacingPhase.dailyCapGracefulFinish,
        pendingGracefulFinish: true,
      );
    }

    return next;
  }

  /// Starts the short guided eye-rest countdown (default 20s) from [PacingPhase.eyeRestDue].
  PacingState startEyeRestBreak(
    PacingState state, {
    int breakDurationSec = kDefaultEyeRestBreakSeconds,
    required int nowMs,
  }) {
    final safeDuration =
        breakDurationSec <= 0 ? kDefaultEyeRestBreakSeconds : breakDurationSec;
    return state.copyWith(
      phase: PacingPhase.eyeRestBreak,
      eyeRestCountdownRemainingSec: safeDuration,
      updatedAt: nowMs,
    );
  }

  /// Completes an eye-rest break: resets continuous timer, increments break count,
  /// and resumes active play (or graceful/completed daily cap if limit reached).
  PacingState completeEyeRest(
    PacingState state, {
    required int nowMs,
  }) {
    final reset = state.copyWith(
      phase: PacingPhase.active,
      continuousSec: 0,
      eyeRestBreaksTaken: state.eyeRestBreaksTaken + 1,
      eyeRestCountdownRemainingSec: 0,
      updatedAt: nowMs,
    );
    return _evaluateThresholds(reset);
  }

  /// Parent-Gate-authorized skip of the eye-rest overlay: resets continuous timer
  /// without counting an artificial break.
  PacingState skipEyeRestByParent(
    PacingState state, {
    required int nowMs,
  }) {
    final reset = state.copyWith(
      phase: PacingPhase.active,
      continuousSec: 0,
      eyeRestCountdownRemainingSec: 0,
      updatedAt: nowMs,
    );
    return _evaluateThresholds(reset);
  }

  /// Parent-Gate-authorized daily playtime extension (default `+15` minutes).
  /// Clears `pendingGracefulFinish` and resets the continuous eye-rest segment.
  PacingState grantExtraMinutesByParent(
    PacingState state, {
    int extraMinutes = kDefaultParentExtensionMinutes,
    required int nowMs,
  }) {
    final added = extraMinutes <= 0 ? kDefaultParentExtensionMinutes : extraMinutes;
    final extended = state.copyWith(
      phase: PacingPhase.active,
      extraGrantedMinutes: state.extraGrantedMinutes + added,
      continuousSec: 0,
      eyeRestCountdownRemainingSec: 0,
      pendingGracefulFinish: false,
      updatedAt: nowMs,
    );
    return _evaluateThresholds(extended);
  }

  /// Hot-applies updated [ParentSettingsRecord] thresholds immediately.
  PacingState applyParentSettings(
    PacingState state, {
    required ParentSettingsRecord settings,
    required int nowMs,
  }) {
    final updated = state.copyWith(
      dailyLimitMinutes: _clampDailyLimitMinutes(settings.dailyLimitMinutes),
      eyeRestIntervalMinutes:
          _clampEyeRestMinutes(settings.eyeRestIntervalMinutes),
      updatedAt: nowMs,
    );
    if (updated.phase == PacingPhase.eyeRestBreak) {
      return updated;
    }
    return _evaluateThresholds(
      updated.copyWith(
        phase: PacingPhase.active,
        pendingGracefulFinish: false,
      ),
    );
  }

  /// Pauses or resumes ticking (e.g. when app enters/leaves background).
  PacingState setPaused(
    PacingState state, {
    required bool isPaused,
    required int nowMs,
  }) {
    if (state.isPaused == isPaused) {
      return state;
    }
    return state.copyWith(isPaused: isPaused, updatedAt: nowMs);
  }

  /// Resets daily counters cleanly when local calendar date advances to a new day.
  PacingState syncLocalDate(
    PacingState state, {
    required DateTime localNow,
    required int nowMs,
  }) {
    final todayKey = LocalDateKeys.formatDateKey(localNow);
    if (todayKey == state.dateKey) {
      return state;
    }
    return PacingState(
      profileId: state.profileId,
      dateKey: todayKey,
      phase: PacingPhase.active,
      accumulatedSec: 0,
      continuousSec: 0,
      dailyLimitMinutes: state.dailyLimitMinutes,
      eyeRestIntervalMinutes: state.eyeRestIntervalMinutes,
      extraGrantedMinutes: 0,
      eyeRestBreaksTaken: 0,
      eyeRestCountdownRemainingSec: 0,
      isInActiveSession: state.isInActiveSession,
      pendingGracefulFinish: false,
      isPaused: state.isPaused,
      updatedAt: nowMs,
    );
  }

  PacingState _evaluateThresholds(PacingState state) {
    if (state.accumulatedSec >= state.effectiveDailyLimitSec) {
      if (state.isInActiveSession) {
        return state.copyWith(
          phase: PacingPhase.dailyCapGracefulFinish,
          pendingGracefulFinish: true,
        );
      }
      return state.copyWith(
        phase: PacingPhase.dailyLimitReached,
        pendingGracefulFinish: false,
        eyeRestCountdownRemainingSec: 0,
      );
    }

    if (state.continuousSec >= state.eyeRestIntervalSec) {
      return state.copyWith(
        phase: PacingPhase.eyeRestDue,
        eyeRestCountdownRemainingSec: kDefaultEyeRestBreakSeconds,
        pendingGracefulFinish: false,
      );
    }

    return state.copyWith(
      phase: PacingPhase.active,
      pendingGracefulFinish: false,
    );
  }

  int _clampDailyLimitMinutes(int minutes) =>
      minutes.clamp(kMinDailyLimitMinutes, kMaxDailyLimitMinutes);

  int _clampEyeRestMinutes(int minutes) =>
      minutes.clamp(kMinEyeRestIntervalMinutes, kMaxEyeRestIntervalMinutes);
}
