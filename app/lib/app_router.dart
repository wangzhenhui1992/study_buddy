import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/homework_lab/homework_lab.dart';
import 'features/island_map/island_map_screen.dart';
import 'features/literacy_explore/literacy_explore.dart';
import 'features/mistake_station/mistake_station.dart';
import 'features/onboarding/boot_splash_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/play_session/play_session.dart';
import 'features/preview_guide/preview_guide.dart';
import 'features/providers/providers.dart';
import 'features/story_theater/story_theater_screen.dart';
import 'features/treehouse/treehouse_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Application GoRouter implementing the exact boot & onboarding redirect flow
/// from `design.md` plus all M2 declarative learning scenario routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AsyncValue<AppGameState>>(
    gameSessionControllerProvider,
    (_, _) => refreshNotifier.refresh(),
  );

  final router = GoRouter(
    initialLocation: '/boot',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final asyncGame = ref.read(gameSessionControllerProvider);

      if (asyncGame.isLoading || asyncGame.hasError) {
        return location == '/boot' ? null : '/boot';
      }

      final gameState = asyncGame.valueOrNull;
      if (gameState == null) {
        return location == '/boot' ? null : '/boot';
      }

      if (!gameState.hasProfile) {
        return location == '/onboarding' ? null : '/onboarding';
      }

      if (!gameState.onboardingCompleted) {
        final introStoryId = gameState.pack.onboardingStory()?.storyId;
        if (introStoryId != null && introStoryId.isNotEmpty) {
          final target = '/story/$introStoryId';
          return location == target ? null : target;
        }
        return location == '/island' ? null : '/island';
      }

      if (location == '/' || location == '/boot' || location == '/onboarding') {
        return '/island';
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/boot',
        builder: (context, state) {
          final asyncGame = ref.watch(gameSessionControllerProvider);
          return BootSplashScreen(
            errorMessage: asyncGame.hasError ? '加载本地学习绘本时遇到一点小问题，请重试一下吧！' : null,
            onRetry: asyncGame.hasError
                ? () => ref.invalidate(gameSessionControllerProvider)
                : null,
          );
        },
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/story/:storyId',
        builder: (context, state) {
          final storyId = state.pathParameters['storyId'] ?? '';
          final nextRoute = state.uri.queryParameters['next'];
          return StoryTheaterScreen(
            storyId: storyId,
            nextRoute: nextRoute,
          );
        },
      ),
      GoRoute(
        path: '/island',
        builder: (context, state) => const IslandMapScreen(),
      ),
      GoRoute(
        path: '/treehouse',
        builder: (context, state) => const TreehouseScreen(),
      ),
      GoRoute(
        path: '/dungeon/:dungeonId',
        builder: (context, state) {
          final dungeonId = state.pathParameters['dungeonId'] ?? '';
          return PlaySessionScreen(dungeonId: dungeonId);
        },
      ),
      GoRoute(
        path: '/mistake-session',
        builder: (context, state) =>
            const PlaySessionScreen(isAllMistakesStation: true),
      ),
      GoRoute(
        path: '/preview',
        builder: (context, state) => const PreviewGuideHubScreen(),
      ),
      GoRoute(
        path: '/preview/:materialId',
        builder: (context, state) {
          final materialId = state.pathParameters['materialId'] ?? '';
          final nextDungeonId = state.uri.queryParameters['nextDungeon'];
          return PreviewGuideScreen(
            materialId: materialId,
            nextDungeonId: nextDungeonId,
          );
        },
      ),
      GoRoute(
        path: '/homework',
        builder: (context, state) => HomeworkLabScreen(
          initialSubject: state.uri.queryParameters['subject'],
          initialKpId: state.uri.queryParameters['kpId'],
        ),
      ),
      GoRoute(
        path: '/mistakes',
        builder: (context, state) => const MistakeStationScreen(),
      ),
      GoRoute(
        path: '/literacy',
        builder: (context, state) => const LiteracyExploreScreen(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });

  return router;
});
