import 'dart:async';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../domain/curriculum/lesson_discovery.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../parent_hub/parent_hub.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'chapter_button.dart';
import 'course_picker.dart';
import 'grade_preparation_panel.dart';
import 'island_switcher.dart';
import 'lesson_spotlight.dart';
import 'map_music_scope.dart';

/// Data-driven 2D picture-book fog-of-war map for the active island
/// (e.g. Acorn Forest Island). Renders all map nodes strictly from
/// `LoadedContentPack`, evaluates unlock rules & M1 capability dynamically,
/// and smoothly links to Secret Treehouse, pre-dungeon stories, and dungeons.
class IslandMapScreen extends ConsumerWidget {
  const IslandMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在展开星光群岛大地图……')),
      );
    }

    final island = gameState.currentIsland;
    final shelf = CourseShelf.of(
      island == null
          ? const <Dungeon>[]
          : gameState.dungeonsOnIsland(island.islandId),
      (d) => (grade: d.grade, semester: d.semester),
      preferred: gameState.preferredBook,
      selection: ref.watch(selectedCourseBookProvider),
    );

    final map = Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Padding(
              padding: EdgeInsets.all(compact ? 10 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopHudBar(
                    context: context,
                    gameState: gameState,
                    profile: profile,
                    maxWidth: constraints.maxWidth,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  if (island == null)
                    Expanded(
                      child: GradePreparationPanel(
                        game: gameState,
                        openCourses: () =>
                            unawaited(_openParentGate(context, courses: true)),
                      ),
                    )
                  else ...[
                    Expanded(
                      child: _buildIslandMapCanvas(
                        context: context,
                        ref: ref,
                        gameState: gameState,
                        island: island,
                        shelf: shelf,
                        compact: compact,
                      ),
                    ),
                    SizedBox(height: compact ? 8 : 10),
                    _buildBottomExplorationDock(
                      context: context,
                      gameState: gameState,
                      compact: compact,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
    return MapMusicScope(child: map);
  }

  Widget _buildTopHudBar({
    required BuildContext context,
    required AppGameState gameState,
    required ChildProfile profile,
    required double maxWidth,
    required bool compact,
  }) {
    final stageTitle = gameState.currentGrowthStage?.title ?? '见习小芽';
    final xpTarget = gameState.xpToNextLevel;
    final xpFraction = xpTarget <= 0
        ? 0.0
        : (profile.xp / xpTarget).clamp(0.0, 1.0);
    final companionId = profile.activeCompanionId;
    final claimableQuests = gameState.claimableQuestCount;
    final questBadgeText = claimableQuests > 99 ? '99+' : '$claimableQuests';
    final isNarrow = maxWidth < 940;

    Widget buildCampButton({
      required Key buttonKey,
      required String label,
      required IconData icon,
      required Color bgColor,
      required Color shadowColor,
      required Color fgColor,
      required VoidCallback onPressed,
      String? badge,
      Key? badgeKey,
      String? semanticLabel,
      bool expand = false,
    }) {
      final btn = TactileGameButton(
        key: buttonKey,
        onPressed: onPressed,
        minHeight: StudyBuddyColors.minButtonHeight,
        backgroundColor: bgColor,
        shadowColor: shadowColor,
        foregroundColor: fgColor,
        borderRadius: 18,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: 8,
        ),
        semanticLabel: semanticLabel ?? label,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: compact ? 19 : 21, color: fgColor),
            const SizedBox(width: 5),
            if (expand)
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 13.5 : 14.5,
                    fontWeight: FontWeight.w900,
                    color: fgColor,
                  ),
                ),
              )
            else
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 13.5 : 14.5,
                  fontWeight: FontWeight.w900,
                  color: fgColor,
                ),
              ),
            if (badge != null) ...<Widget>[
              const SizedBox(width: 5),
              Container(
                key: badgeKey,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.warmCoral,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.white, width: 1.6),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
      return expand ? Expanded(child: btn) : btn;
    }

    final profileRowChildren = <Widget>[
      ExplorerAvatarIllustration(
        key: const ValueKey<String>('island_hud_hero_avatar'),
        avatarId: profile.avatarId,
        equippedSlots: gameState.equippedHeroBySlot,
        size: compact ? 42 : 50,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    profile.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 16 : 18.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: StudyBuddyColors.forestSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$stageTitle · Lv.${profile.level}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: xpFraction,
                      minHeight: 9,
                      backgroundColor: StudyBuddyColors.softParchment,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        StudyBuddyColors.forestLeaf,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'XP ${profile.xp}/$xpTarget',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Container(
        key: const ValueKey<String>('hud_stardust_badge'),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: StudyBuddyColors.starlightSoft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: StudyBuddyColors.starlightGold, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.auto_awesome_rounded,
              color: StudyBuddyColors.starlightDeep,
              size: 18,
            ),
            const SizedBox(width: 4),
            Text(
              '星尘 ${profile.stardust}',
              style: TextStyle(
                fontSize: compact ? 13.5 : 15,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      CompanionIllustration(
        key: const ValueKey<String>('island_hud_companion'),
        companionId: companionId,
        expression: CompanionExpression.happy,
        evolutionStage: gameState.activeCompanionState?.evolutionStage ?? 1,
        equippedPetGearId: gameState.activePetGearId,
        size: compact ? 40 : 46,
      ),
    ];

    final campButtons = <Widget>[
      buildCampButton(
        buttonKey: const ValueKey<String>('island_treehouse_btn'),
        label: '秘密树屋',
        icon: Icons.cabin_rounded,
        bgColor: StudyBuddyColors.warmCoral,
        shadowColor: StudyBuddyColors.coralDeep,
        fgColor: Colors.white,
        onPressed: () => context.go(AppRoutes.treehouse),
        expand: isNarrow,
      ),
      const SizedBox(width: StudyBuddyColors.minTouchSpacing),
      buildCampButton(
        buttonKey: const ValueKey<String>('island_forge_btn'),
        label: '铁匠铺',
        icon: Icons.hardware_rounded,
        bgColor: StudyBuddyColors.barkBrown,
        shadowColor: StudyBuddyColors.barkDeep,
        fgColor: Colors.white,
        onPressed: () => context.go(AppRoutes.forge),
        expand: isNarrow,
      ),
      const SizedBox(width: StudyBuddyColors.minTouchSpacing),
      buildCampButton(
        buttonKey: const ValueKey<String>('island_shop_btn'),
        label: '星光商城',
        icon: Icons.storefront_rounded,
        bgColor: StudyBuddyColors.starlightGold,
        shadowColor: StudyBuddyColors.starlightDeep,
        fgColor: StudyBuddyColors.inkPrimary,
        onPressed: () => context.go(AppRoutes.shop),
        expand: isNarrow,
      ),
      const SizedBox(width: StudyBuddyColors.minTouchSpacing),
      buildCampButton(
        buttonKey: const ValueKey<String>('island_quests_btn'),
        label: '冒险任务',
        icon: Icons.checklist_rounded,
        bgColor: StudyBuddyColors.forestEmerald,
        shadowColor: StudyBuddyColors.forestDeep,
        fgColor: Colors.white,
        badge: claimableQuests > 0 ? questBadgeText : null,
        badgeKey: const ValueKey<String>('island_quests_claimable_badge'),
        semanticLabel: claimableQuests > 0
            ? '冒险任务，有 $questBadgeText 项可领奖'
            : '冒险任务',
        onPressed: () => context.go(AppRoutes.quests),
        expand: isNarrow,
      ),
    ];

    return Container(
      key: const ValueKey<String>('island_top_hud_bar'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: StudyBuddyColors.warmSand,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: isNarrow
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(children: profileRowChildren),
                const SizedBox(height: 8),
                Row(children: campButtons),
              ],
            )
          : Row(
              children: <Widget>[
                ...profileRowChildren,
                const SizedBox(width: 10),
                ...campButtons,
              ],
            ),
    );
  }

  Widget _buildBottomExplorationDock({
    required BuildContext context,
    required AppGameState gameState,
    required bool compact,
  }) {
    final activeMistakes = gameState.activeMistakeCount;
    final badgeText = activeMistakes > 99 ? '99+' : '$activeMistakes';

    Widget buildDockItem({
      required Key buttonKey,
      required String title,
      required String subtitle,
      required IconData icon,
      required Color bgColor,
      required Color shadowColor,
      required Color fgColor,
      required VoidCallback onPressed,
      String? badge,
      Key? badgeKey,
    }) {
      return Expanded(
        child: TactileGameButton(
          key: buttonKey,
          onPressed: onPressed,
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: bgColor,
          shadowColor: shadowColor,
          foregroundColor: fgColor,
          borderRadius: 20,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 12,
            vertical: compact ? 6 : 8,
          ),
          semanticLabel: badge == null ? title : '$title，待清雾 $badge 题',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: compact ? 22 : 24, color: fgColor),
              SizedBox(width: compact ? 5 : 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 15 : 16.5,
                        fontWeight: FontWeight.w900,
                        color: fgColor,
                        height: 1.15,
                      ),
                    ),
                    if (!compact)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: fgColor.withAlpha(210),
                          height: 1.1,
                        ),
                      ),
                  ],
                ),
              ),
              if (badge != null) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  key: badgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.warmCoral,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white, width: 1.8),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey<String>('island_exploration_dock'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: StudyBuddyColors.warmSand,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          buildDockItem(
            buttonKey: const ValueKey<String>('island_dock_preview_btn'),
            title: '预习侦察',
            subtitle: '绘本导学卡',
            icon: Icons.menu_book_rounded,
            bgColor: StudyBuddyColors.skySoft,
            shadowColor: StudyBuddyColors.skyDeep,
            fgColor: StudyBuddyColors.inkPrimary,
            onPressed: () => context.go(AppRoutes.preview),
          ),
          const SizedBox(width: StudyBuddyColors.minTouchSpacing),
          buildDockItem(
            buttonKey: const ValueKey<String>('island_dock_videos_btn'),
            title: '微课剧场',
            subtitle: '边看边答',
            icon: Icons.movie_rounded,
            bgColor: StudyBuddyColors.coralSoft,
            shadowColor: StudyBuddyColors.warmCoral,
            fgColor: StudyBuddyColors.inkPrimary,
            onPressed: () => context.go(AppRoutes.videos),
          ),
          const SizedBox(width: StudyBuddyColors.minTouchSpacing),
          buildDockItem(
            buttonKey: const ValueKey<String>('island_dock_homework_btn'),
            title: '学伴实验室',
            subtitle: '3级启发辅导',
            icon: Icons.science_rounded,
            bgColor: StudyBuddyColors.starlightSoft,
            shadowColor: StudyBuddyColors.starlightGold,
            fgColor: StudyBuddyColors.inkPrimary,
            onPressed: () => context.go('/homework'),
          ),
          const SizedBox(width: StudyBuddyColors.minTouchSpacing),
          buildDockItem(
            buttonKey: const ValueKey<String>('island_dock_mistakes_btn'),
            title: '错题清雾站',
            subtitle: 'SRS 智能清雾',
            icon: Icons.auto_fix_high_rounded,
            bgColor: StudyBuddyColors.lavenderTint,
            shadowColor: StudyBuddyColors.lavenderSoft,
            fgColor: StudyBuddyColors.lavenderDeep,
            badge: activeMistakes > 0 ? badgeText : null,
            badgeKey: const ValueKey<String>('island_dock_mistakes_badge'),
            onPressed: () => context.go('/mistakes'),
          ),
          if (gameState.courseScope.allowsSubject('literacy')) ...[
            const SizedBox(width: StudyBuddyColors.minTouchSpacing),
            buildDockItem(
              buttonKey: const ValueKey<String>('island_dock_literacy_btn'),
              title: '素养探索',
              subtitle: '七大成长岛',
              icon: Icons.eco_rounded,
              bgColor: StudyBuddyColors.forestSoft,
              shadowColor: StudyBuddyColors.forestLeaf,
              fgColor: StudyBuddyColors.forestDeep,
              onPressed: () => context.go('/literacy'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIslandMapCanvas({
    required BuildContext context,
    required WidgetRef ref,
    required AppGameState gameState,
    required IslandDefinition island,
    required CourseShelf<Dungeon> shelf,
    required bool compact,
  }) {
    final subjects = shelf.items.map((d) => d.subject).toSet().toList();
    final requested = ref.watch(mapSubjectProvider);
    final subject = subjects.contains(requested) ? requested : null;
    final library = shelf.items.length > 6 || shelf.books.length > 1;
    final missingGrade = !gameState.hasProfileGradeIsland;
    final grade = gameState.profile!.grade;
    final isVisit = island.grade != grade || island.grade != shelf.book?.grade;
    final showTitle =
        !library || (!missingGrade && MediaQuery.sizeOf(context).width >= 980);
    final dungeons = !library || subject == null
        ? shelf.items
        : shelf.items.where((d) => d.subject == subject).toList();
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Only the island layer animates. The parent gate and ferry stay
            // put so the hit areas remain stable even during a quick change.
            TweenAnimationBuilder<double>(
              key: ValueKey<String>('island_canvas_${island.islandId}'),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              tween: Tween(begin: 0.0, end: 1.0),
              curve: Curves.easeOut,
              builder: (_, t, child) => Opacity(opacity: t, child: child),
              child: LayoutBuilder(
                builder: (context, constraints) => _buildIslandScene(
                  context: context,
                  ref: ref,
                  gameState: gameState,
                  island: island,
                  dungeons: dungeons,
                  library: library,
                  hasBookPicker: shelf.books.length > 1,
                  viewport: constraints.biggest,
                  compact: compact,
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (showTitle)
                          Flexible(
                            child: _islandTitle(
                              island,
                              compact,
                              dense:
                                  library &&
                                  compact &&
                                  MediaQuery.textScalerOf(context).scale(17) >
                                      20,
                              visitingBook: !library && isVisit
                                  ? shelf.book
                                  : null,
                            ),
                          ),
                        if (missingGrade) ...[
                          const SizedBox(
                            width: StudyBuddyColors.minTouchSpacing,
                          ),
                          TactileGameButton(
                            key: const ValueKey('return_profile_grade_btn'),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            backgroundColor: StudyBuddyColors.starlightSoft,
                            foregroundColor: StudyBuddyColors.barkDeep,
                            shadowColor: StudyBuddyColors.starlightGold,
                            onPressed: () => ref
                                .read(gameSessionControllerProvider.notifier)
                                .returnToProfileGrade(),
                            child: Text('回到 $grade 年级'),
                          ),
                        ],
                        if (gameState.allIslands.length > 1) ...[
                          const SizedBox(
                            width: StudyBuddyColors.minTouchSpacing,
                          ),
                          IslandSwitcher(gameState: gameState),
                        ],
                        if (shelf.books.length > 1) ...[
                          const SizedBox(
                            width: StudyBuddyColors.minTouchSpacing,
                          ),
                          CourseBookButton(shelf: shelf),
                        ],
                        if (library && subjects.length > 1) ...[
                          const SizedBox(
                            width: StudyBuddyColors.minTouchSpacing,
                          ),
                          MapSubjectButton(
                            subjects: subjects,
                            subject: subject,
                          ),
                        ],
                        if (library && shelf.book != null) ...[
                          const SizedBox(
                            width: StudyBuddyColors.minTouchSpacing,
                          ),
                          ChapterButton(
                            book: shelf.book!,
                            subject: subject,
                            onSelected: (choice) {
                              final game = ref
                                  .read(gameSessionControllerProvider)
                                  .valueOrNull;
                              final lesson = choice.lesson;
                              final d = lesson.dungeon;
                              if (game == null ||
                                  game.pack.dungeonsById[d.dungeonId] != d ||
                                  !game.courseScope.allowsDungeon(d)) {
                                return;
                              }
                              switch (choice.action) {
                                case LessonAction.preview:
                                  context.go(
                                    '/preview/${Uri.encodeComponent(lesson.materialId!)}',
                                  );
                                case LessonAction.video:
                                  context.go(AppRoutes.video(lesson.videoId!));
                                case LessonAction.challenge:
                                  unawaited(
                                    _handleNodeTap(
                                      context: context,
                                      ref: ref,
                                      gameState: game,
                                      allDungeons: shelf.items,
                                      dungeon: d,
                                      unlock: game.unlockStatusFor(d.dungeonId),
                                      capability: game.capabilityFor(
                                        d.dungeonId,
                                      ),
                                    ),
                                  );
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: StudyBuddyColors.minTouchSpacing),
                  ParentGateLongPressButton(
                    key: const ValueKey<String>('island_parent_gate_btn'),
                    onLongPressCompleted: () =>
                        unawaited(_openParentGate(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _islandTitle(
    IslandDefinition island,
    bool compact, {
    bool dense = false,
    CourseBook? visitingBook,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 14, vertical: 8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper.withAlpha(245),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!dense) ...[
            Icon(Icons.park_rounded, color: islandTint(island), size: 24),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  island.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
                if (!compact || visitingBook != null)
                  Text(
                    visitingBook == null
                        ? island.subtitle
                        : '${bookLabel(visitingBook.grade, visitingBook.semester)} · 体验中',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIslandScene({
    required BuildContext context,
    required WidgetRef ref,
    required AppGameState gameState,
    required IslandDefinition island,
    required List<Dungeon> dungeons,
    required bool library,
    required bool hasBookPicker,
    required Size viewport,
    required bool compact,
  }) {
    // Reserve the header's hit area even if a pack places a node at (0, 0).
    const top = 80.0;
    const gap = StudyBuddyColors.minTouchSpacing;
    final width = viewport.width;
    final height = viewport.height;
    final markerWidth = compact ? 156.0 : 176.0;
    final scaler = MediaQuery.textScalerOf(context);
    final markerHeight =
        80 +
        scaler.scale(13.5) * 1.5 +
        math.max(16.0, scaler.scale(11.5) * 1.5);
    final bounds = <String, Rect>{};
    var crowded = library || top + markerHeight + gap > height;
    for (final dungeon in dungeons) {
      if (crowded) break;
      final node = dungeon.mapNode!;
      final target = Rect.fromLTWH(
        (width * node.xPct / 100 - markerWidth / 2).clamp(
          gap,
          math.max(gap, width - markerWidth - gap),
        ),
        (height * node.yPct / 100 - markerHeight * .45).clamp(
          top,
          height - markerHeight - gap,
        ),
        markerWidth,
        markerHeight,
      );
      crowded = bounds.values.any(target.inflate(gap).overlaps);
      bounds[dungeon.dungeonId] = target;
    }
    final trails = <(Offset, Offset)>[];
    if (!crowded) {
      Offset anchor(Rect rect) =>
          Offset(rect.center.dx / width, (rect.top + 31) / height);
      for (final dungeon in dungeons) {
        for (final id in dungeon.mapNode!.connectedDungeonIds) {
          final target = bounds[id];
          if (target != null) {
            trails.add((anchor(bounds[dungeon.dungeonId]!), anchor(target)));
          }
        }
      }
    }

    Widget marker(Dungeon dungeon) {
      final cleared =
          gameState.dungeonProgressById[dungeon.dungeonId]?.isCleared ?? false;
      return SizedBox(
        width: markerWidth,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            if (!cleared)
              _buildFogPatch(
                dungeon: dungeon,
                markerWidth: markerWidth,
                shortestSide: viewport.shortestSide,
              ),
            _buildMapNodeMarker(
              context: context,
              ref: ref,
              gameState: gameState,
              allDungeons: dungeons,
              dungeon: dungeon,
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (island.backgroundVisual.isReady)
          PackArtworkView(
            mediaRef: island.backgroundVisual,
            fallbackKey: island.islandId,
            packLocation: gameState.pack.locationForIsland(island.islandId),
            borderRadius: 0,
          )
        else
          CustomPaint(
            isComplex: true,
            painter: IslandMapBackdropPainter(
              islandKey: island.islandId,
              themeColor: islandTint(island),
              courseShelf: library,
              trailSegments: trails,
            ),
          ),
        if (dungeons.isEmpty)
          const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('这里还没有关卡，先去微课剧场看看吧！'),
              ),
            ),
          )
        else if (library)
          Positioned.fill(
            top: top,
            child: _buildCourseCards(
              context: context,
              ref: ref,
              game: gameState,
              width: width,
              dungeons: dungeons,
              hasBookPicker: hasBookPicker,
            ),
          )
        else if (crowded)
          // Coincident nodes are legal in different packs. Keep each one
          // reachable without shrinking the touch target or hiding the ferry.
          Positioned.fill(
            top: top,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(gap),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: gap,
                runSpacing: gap,
                children: dungeons.map(marker).toList(),
              ),
            ),
          )
        else
          for (final dungeon in dungeons)
            Positioned(
              left: bounds[dungeon.dungeonId]!.left,
              top: bounds[dungeon.dungeonId]!.top,
              child: marker(dungeon),
            ),
      ],
    );
  }

  /// A large library can have many lessons at the same coordinates.
  /// Use the entire card as a target and keep the map header in view.
  Widget _buildCourseCards({
    required BuildContext context,
    required WidgetRef ref,
    required AppGameState game,
    required double width,
    required List<Dungeon> dungeons,
    required bool hasBookPicker,
  }) {
    const gap = StudyBuddyColors.minTouchSpacing;
    final cols = (width / 290).floor().clamp(1, 4);
    final cardWidth = (width - (cols + 1) * gap) / cols;
    final first = dungeons.first;
    final chapters = availableChapters(game, (
      grade: first.grade,
      semester: first.semester,
    ), dungeons);
    final topics = {
      for (final c in chapters)
        for (final l in c.lessons) l.dungeon.dungeonId: l.unit?.title,
    };
    final plan = planLessons(
      chapters,
      isCleared: (id) => game.dungeonProgressById[id]?.isCleared ?? false,
      recentActivities: game.recentSessions.map(
        (s) => (s.scenarioType, s.dungeonId),
      ),
      completedActivities: game.completedLessonKeys,
    );
    return SingleChildScrollView(
      key: ValueKey(
        'island_courses_${dungeons.first.dungeonId}_${dungeons.length}',
      ),
      padding: const EdgeInsets.all(gap),
      child: Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          if (plan.total > 0)
            SizedBox(
              width: width - 2 * gap,
              child: LessonSpotlight(
                game: game,
                plan: plan,
                onChallenge: (d) => _handleNodeTap(
                  context: context,
                  ref: ref,
                  gameState: game,
                  allDungeons: dungeons,
                  dungeon: d,
                  unlock: game.unlockStatusFor(d.dungeonId),
                  capability: game.capabilityFor(d.dungeonId),
                ),
              ),
            ),
          for (final dungeon in dungeons)
            SizedBox(
              width: cardWidth,
              child: _buildMapNodeMarker(
                context: context,
                ref: ref,
                gameState: game,
                allDungeons: dungeons,
                dungeon: dungeon,
                card: true,
                topic: hasBookPicker ? topics[dungeon.dungeonId] : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFogPatch({
    required Dungeon dungeon,
    required double markerWidth,
    required double shortestSide,
  }) {
    final node = dungeon.mapNode!;
    final fogPct = (node.fogRadiusPct ?? 16.0).clamp(10.0, 28.0);
    final diameter = shortestSide * (fogPct / 100.0) * 1.45;
    final cx = markerWidth * 0.5;
    const cy = 31.0;

    return Positioned(
      left: cx - diameter * 0.5,
      top: cy - diameter * 0.5,
      width: diameter,
      height: diameter,
      child: IgnorePointer(
        child: Container(
          key: ValueKey<String>('map_fog_${dungeon.dungeonId}'),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[
                StudyBuddyColors.creamCanvas.withAlpha(180),
                StudyBuddyColors.creamCanvas.withAlpha(115),
                StudyBuddyColors.creamCanvas.withAlpha(0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMapNodeMarker({
    required BuildContext context,
    required WidgetRef ref,
    required AppGameState gameState,
    required List<Dungeon> allDungeons,
    required Dungeon dungeon,
    bool card = false,
    String? topic,
  }) {
    final unlock = gameState.unlockStatusFor(dungeon.dungeonId);
    final capability = gameState.capabilityFor(dungeon.dungeonId);
    final progress = gameState.dungeonProgressById[dungeon.dungeonId];
    final bestStars = progress?.bestStars ?? 0;
    final isCleared = progress?.isCleared ?? false;

    final Color beaconColor;
    final Color beaconShadow;
    final IconData beaconIcon;
    final String statusTag;

    if (!unlock.isUnlocked) {
      beaconColor = const Color(0xFFB5ADA3);
      beaconShadow = const Color(0xFF8C847A);
      beaconIcon = Icons.lock_rounded;
      statusTag = '待解锁';
    } else if (!capability.isPlayable) {
      beaconColor = StudyBuddyColors.lavenderSoft;
      beaconShadow = StudyBuddyColors.lavenderDeep;
      beaconIcon = Icons.auto_awesome_rounded;
      statusTag = '新玩法预告';
    } else if (isCleared) {
      beaconColor = StudyBuddyColors.starlightGold;
      beaconShadow = StudyBuddyColors.starlightDeep;
      beaconIcon = Icons.emoji_events_rounded;
      statusTag = '已通关';
    } else {
      beaconColor = StudyBuddyColors.forestEmerald;
      beaconShadow = StudyBuddyColors.forestDeep;
      beaconIcon = Icons.play_arrow_rounded;
      statusTag = '可挑战';
    }

    void enter() => _handleNodeTap(
      context: context,
      ref: ref,
      gameState: gameState,
      allDungeons: allDungeons,
      dungeon: dungeon,
      unlock: unlock,
      capability: capability,
    );
    if (card) {
      final subject = CurriculumMetadataStyle.subjectMeta(dungeon.subject);
      final book = bookLabel(dungeon.grade, dungeon.semester);
      return TactileGameButton(
        key: ValueKey('map_node_${dungeon.dungeonId}'),
        onPressed: enter,
        minHeight: 86,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        semanticLabel: '$book，${subject.label}，${dungeon.title}，$statusTag',
        backgroundColor: StudyBuddyColors.warmPaper,
        foregroundColor: StudyBuddyColors.inkPrimary,
        borderColor: subject.softBgColor,
        shadowColor: subject.accentColor,
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: subject.softBgColor,
              foregroundColor: subject.shadowColor,
              child: Icon(
                dungeon.bossConfig == null
                    ? subject.icon
                    : Icons.shield_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${subject.label} · ${topic == null || topic == dungeon.title ? book : topic}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: subject.shadowColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dungeon.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            if (bestStars > 0)
              Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: StudyBuddyColors.starlightGold,
                    size: 22,
                  ),
                  Text('$bestStars', style: const TextStyle(fontSize: 16)),
                ],
              )
            else
              Icon(beaconIcon, size: 28, color: beaconShadow),
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TactileGameButton(
          key: ValueKey<String>('map_node_${dungeon.dungeonId}'),
          onPressed: enter,
          minHeight: 62,
          minWidth: 62,
          borderRadius: 31,
          padding: const EdgeInsets.all(10),
          backgroundColor: beaconColor,
          shadowColor: beaconShadow,
          foregroundColor: isCleared
              ? StudyBuddyColors.inkPrimary
              : Colors.white,
          semanticLabel: '${dungeon.title}，$statusTag',
          child: Icon(beaconIcon, size: 30),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: StudyBuddyColors.warmPaper.withAlpha(245),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: unlock.isUnlocked
                  ? beaconColor
                  : StudyBuddyColors.outlineWarm,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                dungeon.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              if (bestStars > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (var s = 1; s <= 3; s++)
                      Icon(
                        s <= bestStars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: s <= bestStars
                            ? StudyBuddyColors.starlightGold
                            : StudyBuddyColors.outlineWarm,
                      ),
                  ],
                )
              else
                Text(
                  statusTag,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: unlock.isUnlocked
                        ? beaconShadow
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openParentGate(
    BuildContext context, {
    bool courses = false,
  }) async {
    final verified = await ParentGateDialog.show(
      context,
      issueSessionToken: true,
    );
    if (!verified || !context.mounted) {
      return;
    }
    context.go(courses ? AppRoutes.parentPacks : AppRoutes.parent);
  }

  Future<void> _handleNodeTap({
    required BuildContext context,
    required WidgetRef ref,
    required AppGameState gameState,
    required List<Dungeon> allDungeons,
    required Dungeon dungeon,
    required DungeonUnlockStatus unlock,
    required DungeonCapabilityResult capability,
  }) async {
    if (!unlock.isUnlocked) {
      await _showCompanionNoticeDialog(
        context: context,
        ref: ref,
        gameState: gameState,
        dialogKey: const ValueKey<String>('map_locked_dialog'),
        title: '${dungeon.title} 还在云雾中',
        message: unlock.reason ?? '先完成前面的冒险，云雾就会散开啦！',
        expression: CompanionExpression.thinking,
      );
      return;
    }

    if (!capability.isPlayable) {
      final firstPlayable = allDungeons.firstWhereOrNull((candidate) {
        final cUnlock = gameState.unlockStatusFor(candidate.dungeonId);
        final cCap = gameState.capabilityFor(candidate.dungeonId);
        return cUnlock.isUnlocked && cCap.isPlayable;
      });
      await _showCompanionNoticeDialog(
        context: context,
        ref: ref,
        gameState: gameState,
        dialogKey: const ValueKey<String>('map_teaser_dialog'),
        title: '${dungeon.title} · 即将开放',
        message: capability.previewMessage ?? '这片新玩法舞台正在精心搭建中，先去已经开放的景点玩吧！',
        expression: CompanionExpression.curious,
        recommendedDungeon: firstPlayable,
      );
      return;
    }

    _enterPlayableDungeon(context, gameState, dungeon);
  }

  void _enterPlayableDungeon(
    BuildContext context,
    AppGameState gameState,
    Dungeon dungeon,
  ) {
    final preStoryId = dungeon.storyTriggers?.beforeStoryId;
    if (preStoryId != null &&
        gameState.pack.storiesById.containsKey(preStoryId) &&
        !gameState.isStoryCompleted(preStoryId)) {
      context.go('/story/$preStoryId?next=/dungeon/${dungeon.dungeonId}');
      return;
    }
    context.go('/dungeon/${dungeon.dungeonId}');
  }

  Future<void> _showCompanionNoticeDialog({
    required BuildContext context,
    required WidgetRef ref,
    required AppGameState gameState,
    required Key dialogKey,
    required String title,
    required String message,
    required CompanionExpression expression,
    Dungeon? recommendedDungeon,
  }) async {
    final voiceScript = VoiceScript(
      text: message,
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );
    unawaited(
      ref
          .read(audioVoiceServiceProvider)
          .speak(voiceScript, packRootPath: gameState.pack.packRoot),
    );

    final companionId =
        gameState.profile?.activeCompanionId ??
        gameState.pack.starterCompanions.first.companionId;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: dialogKey,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      CompanionIllustration(
                        companionId: companionId,
                        expression: expression,
                        evolutionStage:
                            gameState.activeCompanionState?.evolutionStage ?? 1,
                        size: 96,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: StudyBuddyColors.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              message,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: StudyBuddyColors.inkSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      VoiceSpeakerButton(
                        onPressed: () {
                          unawaited(
                            ref
                                .read(audioVoiceServiceProvider)
                                .speak(
                                  voiceScript,
                                  packRootPath: gameState.pack.packRoot,
                                ),
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      if (recommendedDungeon != null) ...<Widget>[
                        Expanded(
                          child: TactileGameButton(
                            key: const ValueKey<String>(
                              'map_teaser_go_playable_btn',
                            ),
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              _enterPlayableDungeon(
                                context,
                                gameState,
                                recommendedDungeon,
                              );
                            },
                            backgroundColor: StudyBuddyColors.forestEmerald,
                            shadowColor: StudyBuddyColors.forestDeep,
                            child: Text('去${recommendedDungeon.title}'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ] else
                        const Spacer(),
                      TactileGameButton(
                        key: const ValueKey<String>('map_dialog_close_btn'),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        backgroundColor: StudyBuddyColors.softParchment,
                        shadowColor: StudyBuddyColors.warmSand,
                        foregroundColor: StudyBuddyColors.inkPrimary,
                        child: const Text('知道啦'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
