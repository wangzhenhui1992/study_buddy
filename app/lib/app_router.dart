import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/forge/forge.dart';
import 'features/homework_lab/homework_lab.dart';
import 'features/island_map/island_map_screen.dart';
import 'features/literacy_explore/literacy_explore.dart';
import 'features/mistake_station/mistake_station.dart';
import 'features/onboarding/boot_splash_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/parent_hub/parent_hub.dart';
import 'features/play_session/play_session.dart';
import 'features/preview_guide/preview_guide.dart';
import 'features/providers/providers.dart';
import 'features/quests/quests.dart';
import 'features/shop/shop.dart';
import 'features/story_theater/story_theater_screen.dart';
import 'features/treehouse/treehouse_screen.dart';
import 'features/video_theater/video_theater.dart';

/// Canonical application route path constants shared across navigation & tests.
abstract final class AppRoutes {
  static const String boot = '/boot';
  static const String onboarding = '/onboarding';
  static const String island = '/island';
  static const String treehouse = '/treehouse';
  static const String forge = '/forge';
  static const String shop = '/shop';
  static const String quests = '/quests';
  static const String parent = '/parent';
  static const String parentPacks = '$parent?tab=packs';
  static const String preview = '/preview';
  static const String videos = '/videos';
  static String video(String videoId) =>
      '/video/${Uri.encodeComponent(videoId)}';
  static const String homework = '/homework';
  static const String mistakes = '/mistakes';
  static const String mistakeSession = '/mistake-session';
  static const String literacy = '/literacy';

  static String story(String storyId, {String? next}) => next == null
      ? '/story/$storyId'
      : '/story/$storyId?next=${Uri.encodeQueryComponent(next)}';

  static String dungeon(String dungeonId) => '/dungeon/$dungeonId';
}

// Bookmarks and old quests can reach lessons without visiting the map. Keep
// real saved reviews available even while the profile course is missing.
bool _needsCourse(AppGameState game, Uri uri) {
  if (game.currentIsland != null) return false;
  switch (uri.pathSegments.firstOrNull?.toLowerCase()) {
    case 'dungeon':
      final dungeon = game.pack.dungeonsById[uri.pathSegments.last];
      return dungeon?.challengeSource.mode != 'dynamic_mistakes';
    case 'homework':
      final skill = uri.queryParameters['kpId'];
      final subject = uri.queryParameters['subject'];
      return !game.activeMistakes.any(
        (m) =>
            m.kpId == skill &&
            game.pack.questionsById[m.questionId]?.subject == subject,
      );
    case 'preview':
      final guide = game.pack.materialsById[uri.pathSegments.last];
      return guide == null || !game.canOpenGuide(guide);
    case 'video':
    case 'videos':
    case 'literacy':
      return true;
    default:
      return false;
  }
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

// Moving to another page or closing a popup ends the previous reading. A popup
// can start its own narration immediately before it is pushed.
class _VoiceNavigationObserver extends NavigatorObserver {
  _VoiceNavigationObserver(this.stop);
  final VoidCallback stop;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (previousTopRoute != null && topRoute is PageRoute) stop();
  }
}

/// Application GoRouter implementing the exact boot & onboarding redirect flow
/// from `design.md`, all M2 learning scenario routes, and M3 camp/parent routes
/// with a strict Parent Gate token guard on `/parent`.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AsyncValue<AppGameState>>(
    gameSessionControllerProvider,
    (_, _) => refreshNotifier.refresh(),
  );
  ref.listen<ParentGateToken?>(
    parentGateTokenProvider,
    (_, _) => refreshNotifier.refresh(),
  );

  final router = GoRouter(
    initialLocation: AppRoutes.boot,
    observers: [
      _VoiceNavigationObserver(
        () => unawaited(ref.read(audioVoiceServiceProvider).stop()),
      ),
    ],
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final asyncGame = ref.read(gameSessionControllerProvider);

      if (asyncGame.isLoading || asyncGame.hasError) {
        return location == AppRoutes.boot ? null : AppRoutes.boot;
      }

      final gameState = asyncGame.valueOrNull;
      if (gameState == null) {
        return location == AppRoutes.boot ? null : AppRoutes.boot;
      }

      if (!gameState.hasProfile) {
        return location == AppRoutes.onboarding ? null : AppRoutes.onboarding;
      }

      if (!gameState.onboardingCompleted) {
        final introStoryId = gameState.pack.onboardingStory()?.storyId;
        if (introStoryId != null && introStoryId.isNotEmpty) {
          final target = '/story/$introStoryId';
          return location == target ? null : target;
        }
        return location == AppRoutes.island ? null : AppRoutes.island;
      }

      if (location == '/' ||
          location == AppRoutes.boot ||
          location == AppRoutes.onboarding ||
          _needsCourse(gameState, state.uri)) {
        return AppRoutes.island;
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.boot,
        builder: (context, state) {
          final asyncGame = ref.watch(gameSessionControllerProvider);
          return BootSplashScreen(
            errorMessage: asyncGame.hasError
                ? '加载本地学习绘本时遇到一点小问题，请重试一下吧！'
                : null,
            onRetry: asyncGame.hasError
                ? () => ref.invalidate(gameSessionControllerProvider)
                : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/story/:storyId',
        builder: (context, state) {
          final storyId = state.pathParameters['storyId'] ?? '';
          final nextRoute = state.uri.queryParameters['next'];
          return StoryTheaterScreen(storyId: storyId, nextRoute: nextRoute);
        },
      ),
      GoRoute(
        path: AppRoutes.island,
        builder: (context, state) => const IslandMapScreen(),
      ),
      GoRoute(
        path: AppRoutes.treehouse,
        builder: (context, state) => const TreehouseScreen(),
      ),
      GoRoute(
        path: AppRoutes.forge,
        builder: (context, state) => const StarlightForgeScreen(),
      ),
      GoRoute(
        path: AppRoutes.shop,
        builder: (context, state) => const StarlightShopScreen(),
      ),
      GoRoute(
        path: AppRoutes.quests,
        builder: (context, state) => const QuestBoardScreen(),
      ),
      GoRoute(
        path: AppRoutes.parent,
        // Guard the route itself. GoRouter accepts mixed-case deep links, so
        // checking the raw URL for a lowercase prefix is insufficient.
        redirect: (context, state) =>
            ref.read(parentGateTokenProvider.notifier).hasValidToken()
            ? null
            : AppRoutes.island,
        builder: (context, state) => ParentHubScreen(
          initialTab: state.uri.queryParameters['tab'] == 'packs'
              ? ParentHubTab.packs
              : ParentHubTab.settings,
        ),
        onExit: (context, state) {
          // Browser history and deep links can exit without using the hub's
          // own back button. End the verified session on every route exit.
          if (ref.read(parentGateTokenProvider) != null) {
            ref.read(parentGateTokenProvider.notifier).revoke();
          }
          return true;
        },
      ),
      GoRoute(
        path: '/dungeon/:dungeonId',
        builder: (context, state) {
          final dungeonId = state.pathParameters['dungeonId'] ?? '';
          return PlaySessionScreen(dungeonId: dungeonId);
        },
      ),
      GoRoute(
        path: AppRoutes.mistakeSession,
        builder: (context, state) =>
            const PlaySessionScreen(isAllMistakesStation: true),
      ),
      GoRoute(
        path: AppRoutes.preview,
        builder: (context, state) => const PreviewGuideHubScreen(),
      ),
      GoRoute(
        path: AppRoutes.videos,
        builder: (context, state) => VideoTheaterHubScreen(
          fromPreview: state.uri.queryParameters['from'] == 'preview',
        ),
      ),
      GoRoute(
        path: '/video/:videoId',
        builder: (context, state) => VideoLessonPlayerScreen(
          videoId: state.pathParameters['videoId'] ?? '',
          fromPreview: state.uri.queryParameters['from'] == 'preview',
        ),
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
        path: AppRoutes.homework,
        builder: (context, state) => HomeworkLabScreen(
          initialSubject: state.uri.queryParameters['subject'],
          initialKpId: state.uri.queryParameters['kpId'],
        ),
      ),
      GoRoute(
        path: AppRoutes.mistakes,
        builder: (context, state) => const MistakeStationScreen(),
      ),
      GoRoute(
        path: AppRoutes.literacy,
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
