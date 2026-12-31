import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../data/media/media.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/video/video.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'theater_art.dart';
import 'video_pause_check.dart';
import 'video_playback_stage.dart';

class VideoLessonPlayerScreen extends ConsumerWidget {
  const VideoLessonPlayerScreen({
    super.key,
    required this.videoId,
    this.fromPreview = false,
  });

  final String videoId;
  final bool fromPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gameSessionControllerProvider).valueOrNull;
    final lesson = game?.pack.videosById[videoId];
    final hub = fromPreview ? '/videos?from=preview' : '/videos';
    return Scaffold(
      key: const ValueKey('video_player'),
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: game == null || lesson == null || !lesson.isPlayableForChild
              ? _Unavailable(onBack: () => context.go(hub))
              : _Session(
                  key: ValueKey(videoId),
                  game: game,
                  lesson: lesson,
                  onBack: () => context.go(hub),
                ),
        ),
      ),
    );
  }
}

class _Session extends ConsumerStatefulWidget {
  const _Session({
    super.key,
    required this.game,
    required this.lesson,
    required this.onBack,
  });
  final AppGameState game;
  final VideoLesson lesson;
  final VoidCallback onBack;

  @override
  ConsumerState<_Session> createState() => _SessionState();
}

class _SessionState extends ConsumerState<_Session> {
  late final _fsm = ref.read(videoLessonSessionFsmProvider);
  late final AudioVoiceService _voice;
  late final PacingNotifier _pacing;
  late final _now = ref.read(clockProvider);
  late final _location =
      _pack.locationForVideo(widget.lesson.videoId) ?? _pack.primaryLocation;
  LoadedContentPack get _pack => widget.game.pack;
  bool get _voiceAuto => widget.game.settings?.voiceAutoPlay ?? true;

  late bool _showPinyin = widget.game.showPinyinByDefault;
  bool _suspended = false;
  bool _unavailable = false;
  bool _saveFailed = false;
  PreviewCompletionPersistenceResult? _reward;
  VideoLessonSessionState? _session;
  VideoPlaybackDriver? _driver;
  StreamSubscription<VideoPlaybackState>? _events;
  Timer? _timer;
  Future<void> _commands = Future.value();
  int _pendingCommands = 0;

  @override
  void initState() {
    super.initState();
    _voice = ref.read(audioVoiceServiceProvider);
    _pacing = ref.read(pacingNotifierProvider.notifier);
    // Keep the FSM's play/pause intent intact while an eye break or the
    // background app lifecycle temporarily suspends the physical playback.
    ref.listenManual(
      pacingNotifierProvider.select(
        (p) =>
            p?.isPaused == true ||
            p?.isEyeRestOverlayVisible == true ||
            p?.isDailyLimitReached == true,
      ),
      (_, blocked) {
        _suspended = blocked;
        if (!_unavailable &&
            _session != null &&
            !_session!.isLoading &&
            !_session!.isCompleted) {
          _syncPlayback();
        }
      },
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _pacing.setInActivePlaySession(true, sessionToken: this);
      unawaited(_open());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _releaseDriver();
    unawaited(_voice.stop());
    final pacing = _pacing;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      pacing.setInActivePlaySession(false, sessionToken: this);
    });
    super.dispose();
  }

  void _releaseDriver() {
    unawaited(_events?.cancel());
    _events = null;
    final driver = _driver;
    _driver = null;
    unawaited(driver?.dispose());
  }

  Future<VideoMediaSource?> _findMedia() async {
    // Imported Web packs have bytes but no playable asset or filesystem
    // handle. Use their local storyboard without creating a URI or a driver.
    if (!widget.lesson.hasMp4ReadyStatus || _location.isInMemoryBytes) {
      return null;
    }
    final path = widget.lesson.mediaOutput.videoPath;
    try {
      if (path.isEmpty || !await _location.exists(path)) return null;
      final resolved = _location.resolvePath(path);
      final source = _location.isLocalDirectory
          ? VideoMediaSource.file(resolved)
          : VideoMediaSource.asset(resolved);
      source.validateOfflinePath();
      return source;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _subtitles() async {
    final path = widget.lesson.mediaOutput.subtitleVttPath;
    try {
      if (path.isEmpty || !await _location.exists(path)) return null;
      final raw = await _location.readString(path);
      // VTT accompanies the validated JSON as a separate file in an SBP.
      const PackSecurityGuard().validateRawJson(raw, sourceFile: path);
      return raw;
    } catch (_) {
      // The FSM synthesizes captions from the already validated storyboard.
      return null;
    }
  }

  Future<void> _open() async {
    final source = await _findMedia();
    if (!mounted) return;
    final vtt = source == null ? null : await _subtitles();
    if (!mounted) return;
    try {
      final initial = _fsm.start(
        lesson: widget.lesson,
        localMp4Available: source != null,
        rawSubtitleVtt: vtt,
        startedAtMs: _now(),
        startInLoading: source != null,
      );
      _transition(initial);
      if (source == null) return;
      final driver = _driver = ref.read(videoPlaybackDriverFactoryProvider)();
      await driver.initialize(source).timeout(const Duration(seconds: 10));
      if (!mounted || _driver != driver) return;
      if (!driver.currentState.isInitialized) {
        _fallback();
        return;
      }
      _events = driver.stateStream.listen(
        _onMedia,
        onError: (_) => _fallback(),
      );
      _transition(
        _fsm.markDriverReady(
          initial,
          mediaDurationMs: driver.currentState.duration.inMilliseconds,
        ),
      );
    } catch (_) {
      if (mounted) _fallback();
    }
  }

  void _fallback() {
    if (!mounted || _session?.isCompleted == true) return;
    _releaseDriver();
    final session = _session;
    if (session == null || !widget.lesson.fallbackSlideshowReady) {
      setState(() => _unavailable = true);
      return;
    }
    _transition(
      _fsm.fallbackToStoryboard(session, autoPlay: !session.isPaused),
    );
  }

  void _onMedia(VideoPlaybackState event) {
    if (!mounted || _driver == null || _session!.isCompleted) return;
    if (event.hasError) {
      _fallback();
      return;
    }
    // A seek may emit the old paused position before its target. Neither
    // should count as viewing time or trigger additional interactions.
    if (_suspended || _pendingCommands > 0 || !_session!.isPlaying) return;
    if (event.isCompleted) {
      // Count the last continuous playback tick as well. Some platforms only
      // report the final position in their end-of-stream event.
      _transition(
        _fsm.onPositionUpdated(
          _session!,
          _session!.totalDurationMs,
          nowMs: _now(),
        ),
      );
    } else if (event.isPlaying &&
        event.position.inMilliseconds != _session!.positionMs) {
      _transition(
        _fsm.onPositionUpdated(
          _session!,
          event.position.inMilliseconds,
          nowMs: _now(),
        ),
      );
    }
  }

  void _transition(
    VideoLessonSessionState next, {
    bool seek = false,
    bool replay = false,
  }) {
    final previous = _session;
    if (previous?.isCompleted == true) return;
    setState(() => _session = next);
    if (next.isLoading) return;
    final changed =
        previous?.phase != next.phase ||
        previous?.playbackMode != next.playbackMode;
    final newScene = previous?.currentSceneIndex != next.currentSceneIndex;
    if (changed ||
        seek ||
        (newScene && (_driver == null || next.isPausedForCheck))) {
      _syncPlayback(seek: seek, replay: replay);
    }
    if (next.isCompleted) unawaited(_save());
  }

  void _syncPlayback({bool seek = false, bool replay = false}) {
    final state = _session!;
    _timer?.cancel();
    final play = !_suspended && state.isPlaying;
    final driver = _driver;
    if (driver != null) {
      _pendingCommands++;
      // Serialize native commands. In particular, a "next" press followed
      // quickly by a pause must not let a slow seek restart the video.
      _commands = _commands.then((_) async {
        try {
          if (_driver != driver) return;
          if (!play && driver.currentState.isPlaying) await driver.pause();
          if (seek && _driver == driver && !state.isCompleted) {
            await driver.seekTo(Duration(milliseconds: state.positionMs));
          }
          if (play && _driver == driver && !_suspended && _session!.isPlaying) {
            await driver.play();
          }
        } catch (_) {
          if (_driver == driver) _fallback();
        } finally {
          _pendingCommands--;
        }
      });
    }
    if (_suspended || state.isPaused || state.isCompleted) {
      unawaited(_voice.stop());
      return;
    }
    const tick = Duration(milliseconds: 250);
    if (state.isPausedForCheck) {
      _timer = Timer.periodic(tick, (_) {
        _session = _fsm.onInteractionTick(_session!, tick);
      });
      final q = _pack.questionsById[state.activePauseQuestionId];
      if (q != null && _voiceAuto) {
        unawaited(
          _voice.speak(
            q.prompt.voiceScript,
            packLocation: _pack.locationForQuestion(q.questionId),
          ),
        );
      }
      return;
    }
    if (driver != null) {
      unawaited(_voice.stop());
      return;
    }
    final scene = state.currentScene;
    final effect = switch (scene.sfxCue) {
      'pop' || 'page_turn' => SfxCue.tap,
      'sparkle' || 'chime' => SfxCue.stageAdvance,
      'fanfare' => SfxCue.victory,
      _ => null,
    };
    if (effect != null) {
      unawaited(_voice.playSfx(effect, packLocation: _location));
    }
    if (_voiceAuto || replay) {
      unawaited(_voice.speak(scene.narration, packLocation: _location));
    } else {
      unawaited(_voice.stop());
    }
    _timer = Timer.periodic(tick, (_) {
      final current = _session!;
      _transition(
        _fsm.onPositionUpdated(
          current,
          current.positionMs + tick.inMilliseconds,
          nowMs: _now(),
        ),
      );
    });
  }

  void _goTo(int index, {bool replay = false}) {
    final state = _session!;
    if (index >= state.scenes.length) {
      _transition(_fsm.onPlaybackEnded(state, nowMs: _now()));
      return;
    }
    final target = _fsm.goToScene(state, index);
    _transition(
      replay ? _fsm.play(target) : target,
      seek: true,
      replay: replay,
    );
  }

  void _wrong(QuestionItem q, AnswerEvaluation answer) {
    final state = _session!;
    final tag = answer.matchedDiagnosis?.errorTag;
    _transition(
      _fsm.recordPauseCheckWrongAttempt(
        state,
        sceneId: state.activePauseSceneId!,
        questionId: q.questionId,
        kpId: q.kpIds.firstOrNull ?? '',
        wrongAnswerJson: jsonEncode(answer.submittedAnswer),
        errorTags: [if (tag != null && tag.isNotEmpty) tag],
      ),
    );
  }

  Future<void> _save() async {
    if (_saveFailed) setState(() => _saveFailed = false);
    try {
      final reward = await ref
          .read(gameSessionControllerProvider.notifier)
          .completeVideoLesson(
            video: widget.lesson,
            completion: _session!.completionResult!,
          );
      if (!mounted) return;
      setState(() => _reward = reward);
      if (!_suspended) {
        unawaited(_voice.playSfx(SfxCue.victory, packLocation: _location));
      }
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (_unavailable) return _Unavailable(onBack: widget.onBack);
    if (session == null || session.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (session.isCompleted) {
      if (_saveFailed) return _Unavailable(onBack: widget.onBack, retry: _save);
      if (_reward == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return VideoCompletionCard(
        lesson: widget.lesson,
        reward: _reward!,
        onBack: widget.onBack,
        onIsland: () => context.go('/island'),
      );
    }
    final q = _pack.questionsById[session.activePauseQuestionId];
    if (session.isPausedForCheck && q == null) {
      return _Unavailable(onBack: widget.onBack);
    }
    return VideoPlaybackStage(
      session: session,
      pack: _pack,
      showPinyin: _showPinyin,
      onTogglePinyin: () => setState(() => _showPinyin = !_showPinyin),
      onBack: widget.onBack,
      onTogglePlayback: () => _transition(_fsm.togglePlayPause(_session!)),
      onReplay: () => _goTo(session.currentSceneIndex, replay: true),
      onGoTo: _goTo,
      onSeek: (ms) =>
          _transition(_fsm.seekTo(_session!, ms, nowMs: _now()), seek: true),
      media: _driver?.buildVideoView(context),
      question: q == null
          ? null
          : VideoPauseCheck(
              key: ValueKey(session.activePauseSceneId),
              question: q,
              location: _pack.locationForQuestion(q.questionId) ?? _location,
              companionId: widget.lesson.styleGuide.hostCompanionId,
              showPinyin: _showPinyin,
              voiceAutoPlay: _voiceAuto,
              onWrong: (answer) => _wrong(q, answer),
              onHintUnlocked: () =>
                  _transition(_fsm.recordHintUnlocked(_session!)),
              onSolved: () => _transition(
                _fsm.completePauseCheck(
                  _session!,
                  session.activePauseSceneId!,
                  nowMs: _now(),
                ),
              ),
            ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onBack, this.retry});
  final VoidCallback onBack;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            retry == null ? '这节微课还没准备好，先看看其他故事吧。' : '进度还没有保存好，再试一次吧。',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: theaterInk,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            children: [
              TactileGameButton(onPressed: onBack, child: const Text('返回剧场')),
              if (retry != null)
                TactileGameButton(onPressed: retry, child: const Text('重试')),
            ],
          ),
        ],
      ),
    );
  }
}
