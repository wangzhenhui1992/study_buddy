import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_router.dart';
import 'features/providers/providers.dart';
import 'features/shared/theme/theme.dart';

/// Root widget applying Study Buddy's warm picture-book theme, GoRouter
/// navigation tree, and audio pause-on-background lifecycle management.
class StudyBuddyApp extends ConsumerStatefulWidget {
  const StudyBuddyApp({super.key});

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
    return MaterialApp.router(
      title: '学伴冒险 · Study Buddy',
      debugShowCheckedModeBanner: false,
      theme: buildStudyBuddyTheme(),
      routerConfig: router,
    );
  }
}
