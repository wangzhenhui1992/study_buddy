import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_router.dart';
import 'features/pacing/pacing.dart';
import 'features/providers/providers.dart';
import 'features/shared/theme/theme.dart';
import 'features/shared/voice_notice.dart';

/// Root widget applying Study Buddy's warm picture-book theme, GoRouter
/// navigation tree, global eye-care/daily-limit [PacingGuardOverlay], and
/// audio pause-on-background lifecycle management.
class StudyBuddyApp extends ConsumerStatefulWidget {
  const StudyBuddyApp({
    super.key,
    this.enablePacingTimer,
  });

  /// Optional explicit override for [PacingGuardOverlay.enablePeriodicTimer].
  /// When null, reads [pacingPeriodicTimerEnabledProvider] (`true` in
  /// production; `false` in `test_harness.dart`).
  final bool? enablePacingTimer;

  @override
  ConsumerState<StudyBuddyApp> createState() => _StudyBuddyAppState();
}

class _StudyBuddyAppState extends ConsumerState<StudyBuddyApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(ref.read(audioVoiceServiceProvider).stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final voice = ref.watch(audioVoiceServiceProvider);
    final bool enablePacingTimer = widget.enablePacingTimer ??
        ref.watch(pacingPeriodicTimerEnabledProvider);
    return MaterialApp.router(
      title: '学伴冒险 · Study Buddy',
      debugShowCheckedModeBanner: false,
      theme: buildStudyBuddyTheme(),
      routerConfig: router,
      builder: (context, child) => VoiceNotice(
        service: voice,
        child: PacingGuardOverlay(
          enablePeriodicTimer: enablePacingTimer,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
