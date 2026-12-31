import 'dart:math' as math;

import '../dungeon/play_session_fsm.dart';
import '../pack_models/video_models.dart';
import 'web_vtt_parser.dart';

/// Thrown when a [VideoLesson] cannot be opened for child playback (e.g.,
/// `draft_script` status, empty scenes, or unavailable MP4 without storyboard
/// fallback).
class VideoLessonUnavailableException implements Exception {
  const VideoLessonUnavailableException(
    this.message, {
    required this.videoId,
  });

  final String message;
  final String videoId;

  @override
  String toString() => 'VideoLessonUnavailableException ($videoId): $message';
}

/// Active rendering & audio mode for an offline micro-lesson session.
enum VideoPlaybackMode {
  /// Local offline MP4 decoded by `VideoPlaybackDriver` with synced subtitles.
  offlineMp4,

  /// Picture-book storyboard slideshow (`scenes[]`) with offline voice
  /// narration & optional SFX cues.
  storyboardSlideshow,
}

/// Explicit finite state phases for [VideoLessonSessionFsm].
enum VideoSessionPhase {
  loading,
  playing,
  paused,
  awaitingPauseCheck,
  completed,
}

/// Timeline convenience helpers on [VideoScene].
extension VideoSceneTimelineX on VideoScene {
  int get endSec => startSec + durationSec;
  int get startMs => startSec * 1000;
  int get durationMs => durationSec * 1000;
  int get endMs => endSec * 1000;

  /// True when this scene is an interactive mid-video pause check carrying a
  /// valid `pause_question_id`.
  bool get isPauseCheck =>
      beatType == 'pause_check' &&
      pauseQuestionId != null &&
      pauseQuestionId!.trim().isNotEmpty;
}

/// Visibility and timeline helpers on [VideoLesson].
extension VideoLessonTimelineX on VideoLesson {
  bool get isDraftScript =>
      productionStatus == VideoLessonSessionFsm.kDraftScriptStatus;

  bool get isPlayableForChild =>
      VideoLessonSessionFsm.isVisibleToChildren(this);

  bool get hasMp4ReadyStatus =>
      VideoLessonSessionFsm.kMp4EligibleStatuses.contains(productionStatus);

  int get totalDurationSec {
    if (scenes.isEmpty) {
      return targetDurationSec;
    }
    var maxEnd = 0;
    for (final scene in scenes) {
      if (scene.endSec > maxEnd) {
        maxEnd = scene.endSec;
      }
    }
    return maxEnd > 0 ? maxEnd : targetDurationSec;
  }

  int get totalDurationMs => totalDurationSec * 1000;

  List<VideoScene> get pauseCheckScenes => List<VideoScene>.unmodifiable(
        scenes.where((scene) => scene.isPauseCheck),
      );
}

/// Immutable settlement payload emitted when a micro-lesson completes.
class VideoLessonCompletionResult {
  const VideoLessonCompletionResult({
    required this.videoId,
    required this.subject,
    required this.kpIds,
    required this.playbackMode,
    required this.degradedFromMp4,
    required this.xpEarned,
    required this.stardustEarned,
    required this.companionBondEarned,
    required this.kpMasteryBonus,
    required this.watchedDurationSec,
    required this.pauseCheckCorrectCount,
    required this.pauseCheckFirstTryCorrectCount,
    required this.pauseCheckTotalCount,
    required this.pauseCheckAttempts,
    this.hintsUsed = 0,
    required this.mistakeDrafts,
    required this.completedAtMs,
  });

  final String videoId;
  final String subject;
  final List<String> kpIds;
  final VideoPlaybackMode playbackMode;
  final bool degradedFromMp4;
  final int xpEarned;
  final int stardustEarned;
  final int companionBondEarned;
  final double kpMasteryBonus;
  final int watchedDurationSec;
  final int pauseCheckCorrectCount;
  final int pauseCheckFirstTryCorrectCount;
  final int pauseCheckTotalCount;
  final int pauseCheckAttempts;
  final int hintsUsed;
  final List<MistakeDraft> mistakeDrafts;
  final int completedAtMs;

  /// Primary knowledge point ID linked to this micro-lesson (empty if none).
  String get kpId => kpIds.isNotEmpty ? kpIds.first : '';

  /// Alias for [kpId].
  String get primaryKpId => kpId;

  double get pauseCheckAccuracy => pauseCheckTotalCount <= 0
      ? 1.0
      : (pauseCheckFirstTryCorrectCount / pauseCheckTotalCount)
          .clamp(0.0, 1.0);
}

/// Immutable snapshot of an offline micro-lesson viewing session.
class VideoLessonSessionState {
  const VideoLessonSessionState({
    required this.lesson,
    required this.scenes,
    required this.playbackMode,
    required this.phase,
    required this.positionMs,
    required this.totalDurationMs,
    required this.currentSceneIndex,
    required this.subtitleCues,
    required this.subtitlesSynthesized,
    this.completedPauseSceneIds = const <String>{},
    this.activePauseSceneId,
    this.pauseCheckAttempts = 0,
    this.hintsUsed = 0,
    this.pauseCheckCorrectCount = 0,
    this.pauseCheckFirstTryCorrectCount = 0,
    this.wrongAttemptPauseSceneIds = const <String>{},
    this.mistakeDrafts = const <MistakeDraft>[],
    this.degradedFromMp4 = false,
    this.fallbackReason,
    this.startedAtMs = 0,
    this.watchedDurationMs = 0,
    this.pendingCompletionAfterPauseChecks = false,
    this.completionResult,
  });

  final VideoLesson lesson;
  final List<VideoScene> scenes;
  final VideoPlaybackMode playbackMode;
  final VideoSessionPhase phase;
  final int positionMs;
  final int totalDurationMs;
  final int currentSceneIndex;
  final List<WebVttCue> subtitleCues;
  final bool subtitlesSynthesized;
  final Set<String> completedPauseSceneIds;
  final String? activePauseSceneId;
  final int pauseCheckAttempts;
  final int hintsUsed;
  final int pauseCheckCorrectCount;
  final int pauseCheckFirstTryCorrectCount;
  final Set<String> wrongAttemptPauseSceneIds;
  final List<MistakeDraft> mistakeDrafts;
  final bool degradedFromMp4;
  final String? fallbackReason;
  final int startedAtMs;
  final int watchedDurationMs;
  final bool pendingCompletionAfterPauseChecks;
  final VideoLessonCompletionResult? completionResult;

  bool get isLoading => phase == VideoSessionPhase.loading;
  bool get isPlaying => phase == VideoSessionPhase.playing;
  bool get isPaused => phase == VideoSessionPhase.paused;
  bool get isPausedForCheck => phase == VideoSessionPhase.awaitingPauseCheck;
  bool get isCompleted => phase == VideoSessionPhase.completed;

  double get positionSec => positionMs / 1000.0;
  double get totalDurationSec => totalDurationMs / 1000.0;
  double get progress => totalDurationMs <= 0
      ? 0.0
      : (positionMs / totalDurationMs).clamp(0.0, 1.0);

  VideoScene get currentScene => scenes[currentSceneIndex];

  VideoScene? get activePauseScene {
    final targetId = activePauseSceneId;
    if (targetId == null) {
      return null;
    }
    for (final scene in scenes) {
      if (scene.sceneId == targetId) {
        return scene;
      }
    }
    return null;
  }

  String? get activePauseQuestionId => activePauseScene?.pauseQuestionId;

  WebVttCue? get currentSubtitle =>
      WebVttParser.findActiveCue(subtitleCues, positionMs);

  int get totalPauseChecks => scenes.where((s) => s.isPauseCheck).length;

  int get completedPauseCheckCount => completedPauseSceneIds.length;

  bool get hasUncompletedPauseChecks => scenes.any(
        (scene) =>
            scene.isPauseCheck &&
            !completedPauseSceneIds.contains(scene.sceneId),
      );

  bool get canGoPreviousScene =>
      currentSceneIndex > 0 && !isCompleted && !isLoading && !isPausedForCheck;

  bool get canGoNextScene => !isCompleted && !isLoading && !isPausedForCheck;

  VideoLessonSessionState copyWith({
    VideoPlaybackMode? playbackMode,
    VideoSessionPhase? phase,
    int? positionMs,
    int? totalDurationMs,
    int? currentSceneIndex,
    List<WebVttCue>? subtitleCues,
    bool? subtitlesSynthesized,
    Set<String>? completedPauseSceneIds,
    String? activePauseSceneId,
    bool clearActivePauseSceneId = false,
    int? pauseCheckAttempts,
    int? hintsUsed,
    int? pauseCheckCorrectCount,
    int? pauseCheckFirstTryCorrectCount,
    Set<String>? wrongAttemptPauseSceneIds,
    List<MistakeDraft>? mistakeDrafts,
    bool? degradedFromMp4,
    String? fallbackReason,
    bool clearFallbackReason = false,
    int? startedAtMs,
    int? watchedDurationMs,
    bool? pendingCompletionAfterPauseChecks,
    VideoLessonCompletionResult? completionResult,
    bool clearCompletionResult = false,
  }) {
    return VideoLessonSessionState(
      lesson: lesson,
      scenes: scenes,
      playbackMode: playbackMode ?? this.playbackMode,
      phase: phase ?? this.phase,
      positionMs: positionMs ?? this.positionMs,
      totalDurationMs: totalDurationMs ?? this.totalDurationMs,
      currentSceneIndex: currentSceneIndex ?? this.currentSceneIndex,
      subtitleCues: subtitleCues == null
          ? this.subtitleCues
          : List<WebVttCue>.unmodifiable(subtitleCues),
      subtitlesSynthesized: subtitlesSynthesized ?? this.subtitlesSynthesized,
      completedPauseSceneIds: completedPauseSceneIds == null
          ? this.completedPauseSceneIds
          : Set<String>.unmodifiable(completedPauseSceneIds),
      activePauseSceneId: clearActivePauseSceneId
          ? null
          : (activePauseSceneId ?? this.activePauseSceneId),
      pauseCheckAttempts: pauseCheckAttempts ?? this.pauseCheckAttempts,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      pauseCheckCorrectCount:
          pauseCheckCorrectCount ?? this.pauseCheckCorrectCount,
      pauseCheckFirstTryCorrectCount:
          pauseCheckFirstTryCorrectCount ?? this.pauseCheckFirstTryCorrectCount,
      wrongAttemptPauseSceneIds: wrongAttemptPauseSceneIds == null
          ? this.wrongAttemptPauseSceneIds
          : Set<String>.unmodifiable(wrongAttemptPauseSceneIds),
      mistakeDrafts: mistakeDrafts == null
          ? this.mistakeDrafts
          : List<MistakeDraft>.unmodifiable(mistakeDrafts),
      degradedFromMp4: degradedFromMp4 ?? this.degradedFromMp4,
      fallbackReason: clearFallbackReason
          ? null
          : (fallbackReason ?? this.fallbackReason),
      startedAtMs: startedAtMs ?? this.startedAtMs,
      watchedDurationMs: watchedDurationMs ?? this.watchedDurationMs,
      pendingCompletionAfterPauseChecks: pendingCompletionAfterPauseChecks ??
          this.pendingCompletionAfterPauseChecks,
      completionResult: clearCompletionResult
          ? null
          : (completionResult ?? this.completionResult),
    );
  }
}

/// Pure-Dart offline micro-lesson state machine aligned with
/// `content-spec/schemas/video-lesson.schema.json`.
///
/// Key guarantees:
/// - Automatically filters out `draft_script` lessons from child-facing views.
/// - Selects [VideoPlaybackMode.offlineMp4] only when `productionStatus` is
///   `rendered`/`verified` AND a local offline MP4 is verified available;
///   otherwise smoothly uses [VideoPlaybackMode.storyboardSlideshow].
/// - Supports seamless runtime fallback to storyboard mode when native decoding
///   fails (provided `fallbackSlideshowReady == true`).
/// - Automatically pauses on `beatType == 'pause_check'` scenes with
///   `pauseQuestionId`, tracks `completedPauseSceneIds` to prevent repeat
///   deadlocks when scrubbing/replaying, and triggers any skipped pause check
///   once before MP4 completion.
class VideoLessonSessionFsm {
  const VideoLessonSessionFsm({
    this.vttParser = const WebVttParser(),
  });

  static const String kDraftScriptStatus = 'draft_script';
  static const Set<String> kMp4EligibleStatuses = <String>{
    'rendered',
    'verified',
  };
  static const Set<String> kStoryboardStatuses = <String>{
    'storyboard_ready',
    'assets_generated',
  };

  /// Default lightweight exploration settlement rewards (matches M4 design).
  static const int kDefaultExploreXp = 20;
  static const int kDefaultExploreStardust = 10;
  static const int kDefaultCompanionBond = 5;
  static const double kDefaultKpMasteryBonus = 5.0;

  static const int _kMaxContinuousTickDeltaMs = 5000;

  static const String kDefaultMissingMp4FallbackMessage =
      '当前离线视频尚未就绪，已为你开启有声绘本分镜模式！';
  static const String kDefaultDecodeErrorFallbackMessage =
      '当前设备暂不支持该视频解码，已自动切换为有声绘本分镜模式！';

  final WebVttParser vttParser;

  /// Returns `true` if [lesson] should be visible and playable in the child
  /// Video Theater (`draft_script` lessons are hidden).
  static bool isVisibleToChildren(VideoLesson lesson) {
    return lesson.productionStatus != kDraftScriptStatus &&
        lesson.scenes.isNotEmpty;
  }

  /// Filters out `draft_script` and malformed empty-scene lessons.
  static List<VideoLesson> filterPlayableLessons(
    Iterable<VideoLesson> lessons,
  ) {
    return List<VideoLesson>.unmodifiable(
      lessons.where(isVisibleToChildren),
    );
  }

  /// Resolves the initial [VideoPlaybackMode] from [lesson.productionStatus],
  /// [lesson.fallbackSlideshowReady], and [localMp4Available].
  static VideoPlaybackMode resolveInitialPlaybackMode({
    required VideoLesson lesson,
    required bool localMp4Available,
  }) {
    if (!isVisibleToChildren(lesson)) {
      throw VideoLessonUnavailableException(
        lesson.productionStatus == kDraftScriptStatus
            ? 'Draft script video lessons are hidden from children'
            : 'Video lesson contains no storyboard scenes',
        videoId: lesson.videoId,
      );
    }

    final hasVideoPath = lesson.mediaOutput.videoPath.trim().isNotEmpty;
    if (kMp4EligibleStatuses.contains(lesson.productionStatus) &&
        localMp4Available &&
        hasVideoPath) {
      return VideoPlaybackMode.offlineMp4;
    }

    if (lesson.fallbackSlideshowReady ||
        kStoryboardStatuses.contains(lesson.productionStatus)) {
      return VideoPlaybackMode.storyboardSlideshow;
    }

    throw VideoLessonUnavailableException(
      'Offline MP4 is unavailable and fallback_slideshow_ready is false',
      videoId: lesson.videoId,
    );
  }

  /// Starts a new immutable [VideoLessonSessionState].
  VideoLessonSessionState start({
    required VideoLesson lesson,
    required bool localMp4Available,
    String? rawSubtitleVtt,
    int startedAtMs = 0,
    bool autoPlay = true,
    bool startInLoading = false,
  }) {
    final mode = resolveInitialPlaybackMode(
      lesson: lesson,
      localMp4Available: localMp4Available,
    );

    final sortedScenes = List<VideoScene>.unmodifiable(
      List<VideoScene>.from(lesson.scenes)
        ..sort((a, b) => a.startSec.compareTo(b.startSec)),
    );

    final parsedCues =
        (rawSubtitleVtt != null && rawSubtitleVtt.trim().isNotEmpty)
            ? vttParser.parse(rawSubtitleVtt)
            : const <WebVttCue>[];
    final subtitlesSynthesized = parsedCues.isEmpty;
    final cues = subtitlesSynthesized
        ? vttParser.synthesizeFromVideoLesson(lesson)
        : parsedCues;

    final totalDurationMs = _computeTotalDurationMs(lesson, sortedScenes);
    final degradedFromMp4 =
        mode == VideoPlaybackMode.storyboardSlideshow &&
            kMp4EligibleStatuses.contains(lesson.productionStatus);

    final firstScene = sortedScenes.first;
    final VideoSessionPhase initialPhase;
    String? activePauseSceneId;

    if (startInLoading) {
      initialPhase = VideoSessionPhase.loading;
    } else if (autoPlay && firstScene.isPauseCheck) {
      initialPhase = VideoSessionPhase.awaitingPauseCheck;
      activePauseSceneId = firstScene.sceneId;
    } else if (autoPlay) {
      initialPhase = VideoSessionPhase.playing;
    } else {
      initialPhase = VideoSessionPhase.paused;
    }

    return VideoLessonSessionState(
      lesson: lesson,
      scenes: sortedScenes,
      playbackMode: mode,
      phase: initialPhase,
      positionMs: 0,
      totalDurationMs: totalDurationMs,
      currentSceneIndex: 0,
      subtitleCues: cues,
      subtitlesSynthesized: subtitlesSynthesized,
      completedPauseSceneIds: const <String>{},
      activePauseSceneId: activePauseSceneId,
      degradedFromMp4: degradedFromMp4,
      fallbackReason:
          degradedFromMp4 ? kDefaultMissingMp4FallbackMessage : null,
      startedAtMs: startedAtMs,
    );
  }

  /// Marks an async MP4 driver initialization complete, moving from
  /// [VideoSessionPhase.loading] to active playback (or pausing immediately if
  /// scene 0 is an uncompleted `pause_check`).
  VideoLessonSessionState markDriverReady(
    VideoLessonSessionState state, {
    int? mediaDurationMs,
    bool autoPlay = true,
  }) {
    if (state.isCompleted) {
      return state;
    }
    final nextDuration = (mediaDurationMs != null && mediaDurationMs > 0)
        ? mediaDurationMs
        : state.totalDurationMs;

    if (!state.isLoading) {
      return state.copyWith(totalDurationMs: nextDuration);
    }

    final scene = state.scenes[state.currentSceneIndex];
    if (autoPlay &&
        scene.isPauseCheck &&
        !state.completedPauseSceneIds.contains(scene.sceneId)) {
      return state.copyWith(
        totalDurationMs: nextDuration,
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: scene.sceneId,
      );
    }

    return state.copyWith(
      totalDurationMs: nextDuration,
      phase: autoPlay ? VideoSessionPhase.playing : VideoSessionPhase.paused,
      clearActivePauseSceneId: true,
    );
  }

  /// Smoothly degrades from [VideoPlaybackMode.offlineMp4] to
  /// [VideoPlaybackMode.storyboardSlideshow] when native decoding fails.
  VideoLessonSessionState fallbackToStoryboard(
    VideoLessonSessionState state, {
    String? reason,
    bool autoPlay = true,
  }) {
    if (state.isCompleted) {
      return state;
    }
    if (!state.lesson.fallbackSlideshowReady) {
      throw VideoLessonUnavailableException(
        'Cannot fallback to storyboard because fallback_slideshow_ready is false',
        videoId: state.lesson.videoId,
      );
    }

    // If decoding fails during an end-of-video catch-up check, the media
    // position may already be past the unanswered question.
    final sceneIndex = state.isPausedForCheck
        ? state.currentSceneIndex
        : _sceneIndexForPositionMs(state.scenes, state.positionMs);
    final scene = state.scenes[sceneIndex];
    final shouldPauseForCheck = autoPlay &&
        scene.isPauseCheck &&
        !state.completedPauseSceneIds.contains(scene.sceneId);

    return state.copyWith(
      playbackMode: VideoPlaybackMode.storyboardSlideshow,
      degradedFromMp4: true,
      fallbackReason: reason ?? kDefaultDecodeErrorFallbackMessage,
      currentSceneIndex: sceneIndex,
      positionMs: scene.startMs,
      totalDurationMs: _computeTotalDurationMs(state.lesson, state.scenes),
      phase: shouldPauseForCheck
          ? VideoSessionPhase.awaitingPauseCheck
          : (autoPlay ? VideoSessionPhase.playing : VideoSessionPhase.paused),
      activePauseSceneId: shouldPauseForCheck ? scene.sceneId : null,
      clearActivePauseSceneId: !shouldPauseForCheck,
    );
  }

  /// Resumes playback when paused (never bypasses an active `pause_check`).
  VideoLessonSessionState play(VideoLessonSessionState state) {
    if (state.isCompleted || state.isLoading || state.isPausedForCheck) {
      return state;
    }
    final scene = state.scenes[state.currentSceneIndex];
    if (scene.isPauseCheck &&
        !state.completedPauseSceneIds.contains(scene.sceneId)) {
      return state.copyWith(
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: scene.sceneId,
      );
    }
    return state.copyWith(phase: VideoSessionPhase.playing);
  }

  /// Pauses active playback (no-op if completed, loading, or awaiting check).
  VideoLessonSessionState pause(VideoLessonSessionState state) {
    if (!state.isPlaying) {
      return state;
    }
    return state.copyWith(phase: VideoSessionPhase.paused);
  }

  /// Toggles between [VideoSessionPhase.playing] and [VideoSessionPhase.paused].
  VideoLessonSessionState togglePlayPause(VideoLessonSessionState state) {
    if (state.isPlaying) {
      return pause(state);
    }
    if (state.isPaused) {
      return play(state);
    }
    return state;
  }

  /// Handles continuous playback clock updates (primarily from offline MP4
  /// driver ticks). Automatically triggers uncompleted `pause_check` scenes
  /// when entering/crossing them, and triggers any skipped `pause_check` once
  /// before finalizing at the end of the video.
  VideoLessonSessionState onPositionUpdated(
    VideoLessonSessionState state,
    int newPositionMs, {
    int? nowMs,
  }) {
    if (!state.isPlaying) {
      return state;
    }

    final clampedMs = newPositionMs.clamp(0, state.totalDurationMs);
    final delta = clampedMs - state.positionMs;
    final addedWatchMs =
        (delta > 0 && delta <= _kMaxContinuousTickDeltaMs) ? delta : 0;
    final nextWatchedMs = state.watchedDurationMs + addedWatchMs;

    // 1) Check if playback crossed or entered any uncompleted `pause_check`.
    final crossedPauseIndex = _findTriggeredPauseCheckOnAdvance(
      scenes: state.scenes,
      previousPositionMs: state.positionMs,
      newPositionMs: clampedMs,
      completedPauseSceneIds: state.completedPauseSceneIds,
    );
    if (crossedPauseIndex != null) {
      final pauseScene = state.scenes[crossedPauseIndex];
      return state.copyWith(
        positionMs: clampedMs,
        currentSceneIndex: crossedPauseIndex,
        watchedDurationMs: nextWatchedMs,
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: pauseScene.sceneId,
        pendingCompletionAfterPauseChecks: clampedMs >= state.totalDurationMs,
      );
    }

    final nextSceneIndex = _sceneIndexForPositionMs(state.scenes, clampedMs);

    // 2) Reached end of video: trigger any earlier skipped `pause_check` once
    //    before allowing completion, otherwise complete cleanly.
    if (state.totalDurationMs > 0 && clampedMs >= state.totalDurationMs) {
      final pendingIndex = _findFirstUncompletedPauseCheckIndex(
        state.scenes,
        state.completedPauseSceneIds,
      );
      if (pendingIndex != null) {
        final pendingScene = state.scenes[pendingIndex];
        return state.copyWith(
          positionMs: clampedMs,
          currentSceneIndex: pendingIndex,
          watchedDurationMs: nextWatchedMs,
          phase: VideoSessionPhase.awaitingPauseCheck,
          activePauseSceneId: pendingScene.sceneId,
          pendingCompletionAfterPauseChecks: true,
        );
      }
      return _completeSession(
        state.copyWith(
          positionMs: clampedMs,
          currentSceneIndex: state.scenes.length - 1,
          watchedDurationMs: nextWatchedMs,
        ),
        nowMs: nowMs,
      );
    }

    return state.copyWith(
      positionMs: clampedMs,
      currentSceneIndex: nextSceneIndex,
      watchedDurationMs: nextWatchedMs,
    );
  }

  /// Handles explicit user seek / scrubber jumps.
  ///
  /// Scrubbing past an uncompleted `pause_check` into a later non-check scene
  /// is permitted for smooth scrubbing, and the skipped check is guaranteed to
  /// be triggered once before lesson completion via [onPositionUpdated] or
  /// [onPlaybackEnded]. Seeking directly into an uncompleted `pause_check`
  /// pauses immediately for that check.
  VideoLessonSessionState seekTo(
    VideoLessonSessionState state,
    int targetPositionMs, {
    int? nowMs,
  }) {
    if (state.isCompleted || state.isLoading || state.isPausedForCheck) {
      return state;
    }

    final clampedMs = targetPositionMs.clamp(0, state.totalDurationMs);

    if (state.totalDurationMs > 0 && clampedMs >= state.totalDurationMs) {
      return onPlaybackEnded(
        state.copyWith(positionMs: clampedMs),
        nowMs: nowMs,
      );
    }

    final targetIndex = _sceneIndexForPositionMs(state.scenes, clampedMs);
    final targetScene = state.scenes[targetIndex];
    if (targetScene.isPauseCheck &&
        !state.completedPauseSceneIds.contains(targetScene.sceneId)) {
      return state.copyWith(
        positionMs: clampedMs,
        currentSceneIndex: targetIndex,
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: targetScene.sceneId,
      );
    }

    return state.copyWith(
      positionMs: clampedMs,
      currentSceneIndex: targetIndex,
    );
  }

  /// Handles native MP4 end-of-stream completion event.
  VideoLessonSessionState onPlaybackEnded(
    VideoLessonSessionState state, {
    int? nowMs,
  }) {
    if (state.isCompleted || state.isLoading || state.isPausedForCheck) {
      return state;
    }

    final pendingIndex = _findFirstUncompletedPauseCheckIndex(
      state.scenes,
      state.completedPauseSceneIds,
    );
    if (pendingIndex != null) {
      final pendingScene = state.scenes[pendingIndex];
      return state.copyWith(
        positionMs: state.totalDurationMs,
        currentSceneIndex: pendingIndex,
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: pendingScene.sceneId,
        pendingCompletionAfterPauseChecks: true,
      );
    }

    return _completeSession(
      state.copyWith(
        positionMs: state.totalDurationMs,
        currentSceneIndex: state.scenes.length - 1,
      ),
      nowMs: nowMs,
    );
  }

  /// Jumps directly to [sceneIndex] in storyboard or segmented-bar navigation.
  VideoLessonSessionState goToScene(
    VideoLessonSessionState state,
    int sceneIndex, {
    int? nowMs,
  }) {
    if (state.isCompleted || state.isLoading || state.isPausedForCheck) {
      return state;
    }

    final clampedIndex = sceneIndex.clamp(0, state.scenes.length - 1);
    final targetScene = state.scenes[clampedIndex];

    if (targetScene.isPauseCheck &&
        !state.completedPauseSceneIds.contains(targetScene.sceneId)) {
      return state.copyWith(
        currentSceneIndex: clampedIndex,
        positionMs: targetScene.startMs,
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: targetScene.sceneId,
      );
    }

    return state.copyWith(
      currentSceneIndex: clampedIndex,
      positionMs: targetScene.startMs,
    );
  }

  /// Advances one scene forward (primarily in storyboard mode), triggering any
  /// uncompleted `pause_check` or completing the lesson after the final scene.
  VideoLessonSessionState nextScene(
    VideoLessonSessionState state, {
    int? nowMs,
  }) {
    if (state.isCompleted || state.isLoading || state.isPausedForCheck) {
      return state;
    }

    // A manual jump is a seek. Never credit the skipped scene's nominal
    // duration in addition to the actual player ticks already recorded.
    if (state.currentSceneIndex + 1 < state.scenes.length) {
      return goToScene(state, state.currentSceneIndex + 1, nowMs: nowMs);
    }

    // Reached end of final scene: ensure no uncompleted `pause_check` was skipped.
    final pendingIndex = _findFirstUncompletedPauseCheckIndex(
      state.scenes,
      state.completedPauseSceneIds,
    );
    if (pendingIndex != null) {
      final pendingScene = state.scenes[pendingIndex];
      return state.copyWith(
        currentSceneIndex: pendingIndex,
        positionMs: pendingScene.startMs,
        phase: VideoSessionPhase.awaitingPauseCheck,
        activePauseSceneId: pendingScene.sceneId,
        pendingCompletionAfterPauseChecks: true,
      );
    }

    return _completeSession(
      state.copyWith(positionMs: state.totalDurationMs),
      nowMs: nowMs,
    );
  }

  /// Navigates one scene backward without re-locking already-completed
  /// `pause_check` scenes.
  VideoLessonSessionState previousScene(VideoLessonSessionState state) {
    if (!state.canGoPreviousScene) {
      return state;
    }
    return goToScene(state, state.currentSceneIndex - 1);
  }

  /// Only foreground ticks from the active question count towards learning
  /// time. The playback position stays frozen throughout an interaction.
  VideoLessonSessionState onInteractionTick(
    VideoLessonSessionState state,
    Duration elapsed,
  ) {
    final ms = elapsed.inMilliseconds;
    if (!state.isPausedForCheck || ms <= 0 || ms > _kMaxContinuousTickDeltaMs) {
      return state;
    }
    return state.copyWith(watchedDurationMs: state.watchedDurationMs + ms);
  }

  /// Count a newly unlocked hint once. Replaying its narration is free.
  VideoLessonSessionState recordHintUnlocked(VideoLessonSessionState state) {
    if (!state.isPausedForCheck) return state;
    return state.copyWith(hintsUsed: state.hintsUsed + 1);
  }

  /// Records a non-punitive wrong attempt during an interactive `pause_check`,
  /// keeping the player on the prompt and capturing a deduplicated
  /// [MistakeDraft] for local SRS persistence upon completion.
  VideoLessonSessionState recordPauseCheckWrongAttempt(
    VideoLessonSessionState state, {
    required String sceneId,
    required String questionId,
    required String kpId,
    required String wrongAnswerJson,
    List<String> errorTags = const <String>[],
  }) {
    if (state.isCompleted || !state.isPausedForCheck) {
      return state;
    }
    if (state.activePauseSceneId != sceneId) {
      return state;
    }

    final nextWrongScenes = <String>{
      ...state.wrongAttemptPauseSceneIds,
      sceneId,
    };
    final alreadyDrafted = state.mistakeDrafts.any(
      (draft) => draft.questionId == questionId,
    );
    final nextDrafts = alreadyDrafted
        ? state.mistakeDrafts
        : <MistakeDraft>[
            ...state.mistakeDrafts,
            MistakeDraft(
              questionId: questionId,
              kpId: kpId,
              wrongAnswerJson: wrongAnswerJson,
              errorTags: List<String>.unmodifiable(errorTags),
            ),
          ];

    return state.copyWith(
      pauseCheckAttempts: state.pauseCheckAttempts + 1,
      wrongAttemptPauseSceneIds: nextWrongScenes,
      mistakeDrafts: nextDrafts,
    );
  }

  /// Marks [sceneId]'s `pause_check` completed, records it in
  /// [VideoLessonSessionState.completedPauseSceneIds] so it never deadlocks on
  /// future playback/scrubbing, and smoothly resumes playback (or finalizes if
  /// this was a pre-completion catch-up check or the final scene).
  VideoLessonSessionState completePauseCheck(
    VideoLessonSessionState state,
    String sceneId, {
    int? nowMs,
  }) {
    if (state.isCompleted) {
      return state;
    }
    if (state.completedPauseSceneIds.contains(sceneId) &&
        state.activePauseSceneId != sceneId) {
      return state;
    }

    final sceneIndex = state.scenes.indexWhere((s) => s.sceneId == sceneId);
    if (sceneIndex < 0) {
      return state;
    }
    final scene = state.scenes[sceneIndex];
    if (!scene.isPauseCheck) {
      return state;
    }

    final newlyCompleted = !state.completedPauseSceneIds.contains(sceneId);
    final nextCompletedIds = <String>{
      ...state.completedPauseSceneIds,
      sceneId,
    };
    final nextAttempts =
        newlyCompleted ? state.pauseCheckAttempts + 1 : state.pauseCheckAttempts;
    final nextCorrect = newlyCompleted
        ? state.pauseCheckCorrectCount + 1
        : state.pauseCheckCorrectCount;
    final wasFirstTry = !state.wrongAttemptPauseSceneIds.contains(sceneId);
    final nextFirstTryCorrect = (newlyCompleted && wasFirstTry)
        ? state.pauseCheckFirstTryCorrectCount + 1
        : state.pauseCheckFirstTryCorrectCount;

    final baseUpdated = state.copyWith(
      completedPauseSceneIds: nextCompletedIds,
      clearActivePauseSceneId: true,
      pauseCheckAttempts: nextAttempts,
      pauseCheckCorrectCount: nextCorrect,
      pauseCheckFirstTryCorrectCount: nextFirstTryCorrect,
    );

    // 1) If triggered at end-of-video catch-up, check for any remaining check
    //    before finalizing.
    if (state.pendingCompletionAfterPauseChecks) {
      final remainingIndex = _findFirstUncompletedPauseCheckIndex(
        state.scenes,
        nextCompletedIds,
      );
      if (remainingIndex != null) {
        final remaining = state.scenes[remainingIndex];
        return baseUpdated.copyWith(
          currentSceneIndex: remainingIndex,
          positionMs: state.playbackMode == VideoPlaybackMode.storyboardSlideshow
              ? remaining.startMs
              : state.positionMs,
          phase: VideoSessionPhase.awaitingPauseCheck,
          activePauseSceneId: remaining.sceneId,
          pendingCompletionAfterPauseChecks: true,
        );
      }
      return _completeSession(
        baseUpdated.copyWith(
          positionMs: state.totalDurationMs,
          currentSceneIndex: state.scenes.length - 1,
          pendingCompletionAfterPauseChecks: false,
        ),
        nowMs: nowMs,
      );
    }

    // 2) Storyboard mode: auto-advance directly to the next scene (e.g., `sc04`
    //    summary chant) or finish if this check was the final scene.
    if (state.playbackMode == VideoPlaybackMode.storyboardSlideshow) {
      if (sceneIndex + 1 < state.scenes.length) {
        final nextIndex = sceneIndex + 1;
        final nextSceneObj = state.scenes[nextIndex];
        if (nextSceneObj.isPauseCheck &&
            !nextCompletedIds.contains(nextSceneObj.sceneId)) {
          return baseUpdated.copyWith(
            currentSceneIndex: nextIndex,
            positionMs: nextSceneObj.startMs,
            phase: VideoSessionPhase.awaitingPauseCheck,
            activePauseSceneId: nextSceneObj.sceneId,
          );
        }
        return baseUpdated.copyWith(
          currentSceneIndex: nextIndex,
          positionMs: nextSceneObj.startMs,
          phase: VideoSessionPhase.playing,
        );
      }
      return _completeSession(
        baseUpdated.copyWith(positionMs: state.totalDurationMs),
        nowMs: nowMs,
      );
    }

    // 3) Offline MP4 mode: resume playback cleanly at current position.
    return baseUpdated.copyWith(
      phase: VideoSessionPhase.playing,
    );
  }

  /// Restarts the micro-lesson from `0 ms` for replay. Preserves
  /// [VideoLessonSessionState.completedPauseSceneIds] by default so rewatching
  /// never force-locks already solved pause checks.
  VideoLessonSessionState restart(
    VideoLessonSessionState state, {
    bool preserveCompletedPauseChecks = true,
    int? nowMs,
  }) {
    final completedIds = preserveCompletedPauseChecks
        ? state.completedPauseSceneIds
        : const <String>{};
    final firstScene = state.scenes.first;
    final pauseAtStart =
        firstScene.isPauseCheck && !completedIds.contains(firstScene.sceneId);

    return state.copyWith(
      positionMs: 0,
      currentSceneIndex: 0,
      phase: pauseAtStart
          ? VideoSessionPhase.awaitingPauseCheck
          : VideoSessionPhase.playing,
      completedPauseSceneIds: completedIds,
      activePauseSceneId: pauseAtStart ? firstScene.sceneId : null,
      clearActivePauseSceneId: !pauseAtStart,
      pendingCompletionAfterPauseChecks: false,
      clearCompletionResult: true,
      startedAtMs: nowMs ?? state.startedAtMs,
    );
  }

  VideoLessonSessionState _completeSession(
    VideoLessonSessionState state, {
    int? nowMs,
  }) {
    final effectiveCompletedAtMs = nowMs ?? state.startedAtMs;
    // Wall clock also includes loading, screen locks, eye breaks and pauses.
    // It is useful for dating a completion, never as a learning duration.
    final watchedSec = math.max(1, state.watchedDurationMs ~/ 1000);

    final result = VideoLessonCompletionResult(
      videoId: state.lesson.videoId,
      subject: state.lesson.subject,
      kpIds: List<String>.unmodifiable(state.lesson.kpIds),
      playbackMode: state.playbackMode,
      degradedFromMp4: state.degradedFromMp4,
      xpEarned: kDefaultExploreXp,
      stardustEarned: kDefaultExploreStardust,
      companionBondEarned: kDefaultCompanionBond,
      kpMasteryBonus: kDefaultKpMasteryBonus,
      watchedDurationSec: watchedSec,
      pauseCheckCorrectCount: state.pauseCheckCorrectCount,
      pauseCheckFirstTryCorrectCount: state.pauseCheckFirstTryCorrectCount,
      pauseCheckTotalCount: state.totalPauseChecks,
      pauseCheckAttempts: state.pauseCheckAttempts,
      hintsUsed: state.hintsUsed,
      mistakeDrafts: state.mistakeDrafts,
      completedAtMs: effectiveCompletedAtMs,
    );

    return state.copyWith(
      phase: VideoSessionPhase.completed,
      clearActivePauseSceneId: true,
      pendingCompletionAfterPauseChecks: false,
      completionResult: result,
    );
  }

  static int _computeTotalDurationMs(
    VideoLesson lesson,
    List<VideoScene> sortedScenes,
  ) {
    var maxEndMs = 0;
    for (final scene in sortedScenes) {
      if (scene.endMs > maxEndMs) {
        maxEndMs = scene.endMs;
      }
    }
    if (maxEndMs > 0) {
      return maxEndMs;
    }
    return math.max(1000, lesson.targetDurationSec * 1000);
  }

  static int _sceneIndexForPositionMs(
    List<VideoScene> sortedScenes,
    int positionMs,
  ) {
    if (sortedScenes.isEmpty) {
      return 0;
    }
    for (var i = 0; i < sortedScenes.length; i++) {
      final scene = sortedScenes[i];
      if (positionMs >= scene.startMs && positionMs < scene.endMs) {
        return i;
      }
    }
    if (positionMs < sortedScenes.first.startMs) {
      return 0;
    }
    // Fallback for gaps between scenes: choose the latest scene started <= positionMs.
    var latestStarted = 0;
    for (var i = 0; i < sortedScenes.length; i++) {
      if (sortedScenes[i].startMs <= positionMs) {
        latestStarted = i;
      } else {
        break;
      }
    }
    return latestStarted;
  }

  static int? _findTriggeredPauseCheckOnAdvance({
    required List<VideoScene> scenes,
    required int previousPositionMs,
    required int newPositionMs,
    required Set<String> completedPauseSceneIds,
  }) {
    for (var i = 0; i < scenes.length; i++) {
      final scene = scenes[i];
      if (!scene.isPauseCheck ||
          completedPauseSceneIds.contains(scene.sceneId)) {
        continue;
      }
      final enteredWindow =
          newPositionMs >= scene.startMs && newPositionMs < scene.endMs;
      final crossedStart =
          previousPositionMs < scene.startMs && newPositionMs >= scene.startMs;
      if (enteredWindow || crossedStart) {
        return i;
      }
    }
    return null;
  }

  static int? _findFirstUncompletedPauseCheckIndex(
    List<VideoScene> scenes,
    Set<String> completedPauseSceneIds,
  ) {
    for (var i = 0; i < scenes.length; i++) {
      final scene = scenes[i];
      if (scene.isPauseCheck &&
          !completedPauseSceneIds.contains(scene.sceneId)) {
        return i;
      }
    }
    return null;
  }
}
