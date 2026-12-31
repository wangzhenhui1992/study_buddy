import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/audio/audio_voice_service.dart';
import '../../domain/pack_models/pack_models.dart';
import '../island_map/course_picker.dart';
import '../island_map/course_unavailable.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Independent Picture-Book Literacy Exploration Island ("综合素养探索岛" — `/literacy`).
///
/// Displays all 7 schema literacy domains (`daily_habits`, `science`,
/// `safety_health`, `logic_thinking`, `reading`, `art_aesthetics`,
/// `geography_history`), dynamically matching all `subject == 'literacy'`
/// dungeons and story materials from `LoadedContentPack` with zero hardcoded IDs.
class LiteracyExploreScreen extends ConsumerStatefulWidget {
  const LiteracyExploreScreen({super.key});

  @override
  ConsumerState<LiteracyExploreScreen> createState() =>
      _LiteracyExploreScreenState();
}

class _LiteracyExploreScreenState extends ConsumerState<LiteracyExploreScreen> {
  bool? _showPinyinOverride;

  void _speak(VoiceScript script, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            script,
            packRootPath: packRoot,
          ),
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(
            cue,
            packRootPath: packRoot,
          ),
    );
  }

  void _navigateToRoute(String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _enterDungeon(AppGameState gameState, Dungeon dungeon) {
    _playSfx(SfxCue.stageAdvance, gameState.pack.packRoot);
    final preStoryId = dungeon.storyTriggers?.beforeStoryId;
    if (preStoryId != null &&
        gameState.pack.storiesById.containsKey(preStoryId) &&
        !gameState.isStoryCompleted(preStoryId)) {
      _navigateToRoute(
        '/story/$preStoryId?next=/dungeon/${dungeon.dungeonId}',
      );
      return;
    }
    _navigateToRoute('/dungeon/${dungeon.dungeonId}');
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在扬帆驶向综合素养探索岛……')),
      );
    }

    final pack = gameState.pack;
    final scope = gameState.courseScope;
    if (!scope.allowsSubject('literacy')) return const CourseUnavailable();
    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;

    final materials = gameState.availableMaterials.where((m) => m.subject == 'literacy');
    final dungeons = pack.dungeons.where(
      (d) => d.subject == 'literacy' && scope.allowsDungeon(d),
    );
    // Some books contain just story cards or just challenges.
    final shelf = CourseShelf.of(
      <CourseBook>[
        for (final m in materials) (grade: m.grade, semester: m.semester),
        for (final d in dungeons) (grade: d.grade, semester: d.semester),
      ],
      (book) => book,
      preferred: gameState.preferredBook,
      selection: ref.watch(selectedCourseBookProvider),
    );
    final literacyMaterials = materials.where(
      (m) => shelf.book == (grade: m.grade, semester: m.semester),
    );
    final literacyDungeons = dungeons.where(
      (d) => shelf.book == (grade: d.grade, semester: d.semester),
    );

    // Order the 7 literacy domains so domains with active content appear first!
    final orderedDomains = List<LiteracyDomainMeta>.from(
      CurriculumMetadataStyle.kAllLiteracyDomains,
    )..sort((a, b) {
        final aHas = literacyMaterials.any(
              (m) => m.literacyDomain == a.domainCode,
            ) ||
            literacyDungeons.any((d) => d.literacyDomain == a.domainCode);
        final bHas = literacyMaterials.any(
              (m) => m.literacyDomain == b.domainCode,
            ) ||
            literacyDungeons.any((d) => d.literacyDomain == b.domainCode);
        if (aHas != bHas) {
          return aHas ? -1 : 1;
        }
        return 0;
      });

    const greetingScript = VoiceScript(
      text: '欢迎来到综合素养探索岛！这里有七大生活与科学宝藏岛屿，先去看看已经开放的小故事和趣味挑战吧！',
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );

    return Scaffold(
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
                  _buildTopBar(
                    shelf: shelf,
                    packRoot: pack.packRoot,
                    showPinyin: showPinyin,
                    greetingScript: greetingScript,
                    openStoryCount: literacyMaterials.length,
                    openDungeonCount: literacyDungeons.length,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  Expanded(
                    key: ValueKey(shelf.book),
                    child: SingleChildScrollView(
                      key: const ValueKey<String>(
                        'literacy_explore_scroll_view',
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Companion island welcome banner
                          _buildIslandWelcomeBanner(
                            companionId: companionId,
                            evolutionStage: evoStage,
                            showPinyin: showPinyin,
                            compact: compact,
                          ),
                          SizedBox(height: compact ? 10 : 14),
                          // 7 Literacy Domain Cards
                          LayoutBuilder(
                            builder: (context, gridConstraints) {
                              final cols = gridConstraints.maxWidth >= 820
                                  ? 2
                                  : 1;
                              final itemWidth = cols == 1
                                  ? gridConstraints.maxWidth
                                  : (gridConstraints.maxWidth - 14) / 2;

                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: <Widget>[
                                  for (final domain in orderedDomains)
                                    Builder(
                                      builder: (context) {
                                        final domainMaterials = literacyMaterials
                                            .where(
                                              (m) =>
                                                  m.literacyDomain ==
                                                  domain.domainCode,
                                            )
                                            .toList(growable: false);
                                        final domainDungeons = literacyDungeons
                                            .where(
                                              (d) =>
                                                  d.literacyDomain ==
                                                  domain.domainCode,
                                            )
                                            .toList(growable: false);
                                        final hasContent =
                                            domainMaterials.isNotEmpty ||
                                                domainDungeons.isNotEmpty;

                                        return SizedBox(
                                          width: hasContent
                                              ? gridConstraints.maxWidth
                                              : itemWidth,
                                          child: _buildDomainCard(
                                            gameState: gameState,
                                            domain: domain,
                                            materials: domainMaterials,
                                            dungeons: domainDungeons,
                                            showPinyin: showPinyin,
                                            compact: compact,
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required CourseShelf<CourseBook> shelf,
    required String packRoot,
    required bool showPinyin,
    required VoiceScript greetingScript,
    required int openStoryCount,
    required int openDungeonCount,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('literacy_back_map_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, packRoot);
            _navigateToRoute('/island');
          },
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.arrow_back_rounded, size: 22),
              SizedBox(width: 4),
              Text('地图'),
            ],
          ),
        ),
        if (shelf.books.length > 1) ...[
          const SizedBox(width: 12),
          CourseBookButton(shelf: shelf),
        ],
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 8 : 10,
            ),
            decoration: BoxDecoration(
              color: StudyBuddyColors.warmPaper,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: StudyBuddyColors.outlineWarm,
                width: 2,
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.eco_rounded,
                  color: StudyBuddyColors.forestEmerald,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PinyinTextDisplay(
                    text: '综合素养探索岛 · 七大成长领域',
                    pinyinText: 'zōng hé sù yǎng tàn suǒ dǎo',
                    showPinyin: showPinyin,
                    textStyle: TextStyle(
                      fontSize: compact ? 17 : 19,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                    pinyinStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.forestEmerald,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.forestSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$openStoryCount 故事 · $openDungeonCount 副本',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.forestDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        VoiceSpeakerButton(
          key: const ValueKey<String>('literacy_voice_btn'),
          size: StudyBuddyColors.minButtonHeight,
          onPressed: () => _speak(greetingScript, packRoot),
        ),
        const SizedBox(width: 8),
        TactileGameButton(
          key: const ValueKey<String>('literacy_pinyin_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, packRoot);
            setState(() => _showPinyinOverride = !showPinyin);
          },
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: showPinyin
              ? StudyBuddyColors.forestSoft
              : StudyBuddyColors.softParchment,
          shadowColor: showPinyin
              ? StudyBuddyColors.forestLeaf
              : StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          debounceDuration: Duration.zero,
          child: Text(showPinyin ? '拼音开' : '拼音关'),
        ),
      ],
    );
  }

  Widget _buildIslandWelcomeBanner({
    required String companionId,
    required int evolutionStage,
    required bool showPinyin,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 16,
        vertical: compact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[
            StudyBuddyColors.forestSoft,
            StudyBuddyColors.skySoft,
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.forestLeaf, width: 2),
      ),
      child: Row(
        children: <Widget>[
          CompanionIllustration(
            companionId: companionId,
            expression: CompanionExpression.happy,
            evolutionStage: evolutionStage,
            size: compact ? 52 : 64,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PinyinTextDisplay(
              text: '学课本，更要懂生活！在七大素养岛屿里读绘本故事、玩环保挑战，变身小小生活家！',
              pinyinText: 'zài qī dà sù yǎng dǎo yǔ lǐ kuài lè tàn suǒ',
              showPinyin: showPinyin,
              textStyle: TextStyle(
                fontSize: compact ? 14.5 : 16,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.forestDeep,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDomainCard({
    required AppGameState gameState,
    required LiteracyDomainMeta domain,
    required List<LearningMaterial> materials,
    required List<Dungeon> dungeons,
    required bool showPinyin,
    required bool compact,
  }) {
    final pack = gameState.pack;
    final hasContent = materials.isNotEmpty || dungeons.isNotEmpty;

    return Container(
      key: ValueKey<String>('literacy_domain_${domain.domainCode}'),
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: hasContent
            ? StudyBuddyColors.warmPaper
            : StudyBuddyColors.warmPaper.withAlpha(220),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: hasContent ? domain.accentColor : StudyBuddyColors.outlineWarm,
          width: hasContent ? 2.8 : 2,
        ),
        boxShadow: hasContent
            ? const <BoxShadow>[
                BoxShadow(
                  color: StudyBuddyColors.warmSand,
                  offset: Offset(0, 4),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: domain.softBgColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: domain.accentColor.withAlpha(140),
                    width: 2,
                  ),
                ),
                child: Icon(domain.icon, color: domain.accentColor, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    PinyinTextDisplay(
                      text: domain.title,
                      pinyinText: domain.pinyin,
                      showPinyin: showPinyin,
                      textStyle: TextStyle(
                        fontSize: compact ? 17 : 18.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                      pinyinStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: domain.accentColor,
                      ),
                    ),
                    Text(
                      domain.subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: hasContent
                      ? domain.softBgColor
                      : StudyBuddyColors.softParchment,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  hasContent ? '已开放探索' : '新岛筹备中',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: hasContent
                        ? domain.shadowColor
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (hasContent) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final mat in materials)
                  _buildLiteracyMaterialTile(
                    gameState: gameState,
                    material: mat,
                    domain: domain,
                  ),
                for (final dng in dungeons)
                  _buildLiteracyDungeonTile(
                    gameState: gameState,
                    dungeon: dng,
                    domain: domain,
                  ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TactileGameButton(
                key: ValueKey<String>(
                  'literacy_domain_teaser_${domain.domainCode}',
                ),
                onPressed: () {
                  _playSfx(SfxCue.tap, pack.packRoot);
                  _speak(
                    VoiceScript(
                      text: '${domain.title}小岛正在搭建故事小屋，敬请期待更多离线内容包哦！',
                      locale: 'zh-CN',
                      speed: 'slow',
                      audioStatus: 'tts_only',
                    ),
                    pack.packRoot,
                  );
                },
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: StudyBuddyColors.softParchment,
                shadowColor: StudyBuddyColors.warmSand,
                foregroundColor: StudyBuddyColors.inkPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.volume_up_rounded, size: 20),
                    SizedBox(width: 6),
                    Text('听听小岛预告'),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiteracyMaterialTile({
    required AppGameState gameState,
    required LearningMaterial material,
    required LiteracyDomainMeta domain,
  }) {
    final pack = gameState.pack;
    final visual = material.slides.isNotEmpty ? material.slides.first.visual : null;
    final previewed = gameState.isMaterialPreviewed(material.materialId);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 460),
      child: Container(
        key: ValueKey<String>('literacy_material_${material.materialId}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StudyBuddyColors.creamCanvas,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
        ),
        child: Row(
          children: <Widget>[
            PackArtworkView(
              mediaRef: visual,
              fallbackKey: visual?.path ?? material.materialId,
              packLocation: pack.locationForMaterial(material.materialId),
              packRootPath: pack.packRoot,
              width: 82,
              height: 68,
              borderRadius: 14,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    material.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                  Text(bookLabel(material.grade, material.semester)),
                  const SizedBox(height: 6),
                  TactileGameButton(
                    key: ValueKey<String>(
                      'literacy_open_material_${material.materialId}',
                    ),
                    onPressed: () {
                      _playSfx(SfxCue.tap, pack.packRoot);
                      _navigateToRoute('/preview/${material.materialId}');
                    },
                    minHeight: StudyBuddyColors.minButtonHeight,
                    backgroundColor: StudyBuddyColors.starlightGold,
                    shadowColor: StudyBuddyColors.starlightDeep,
                    foregroundColor: StudyBuddyColors.inkPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(previewed ? '重温故事卡' : '看绘本故事'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiteracyDungeonTile({
    required AppGameState gameState,
    required Dungeon dungeon,
    required LiteracyDomainMeta domain,
  }) {
    final pack = gameState.pack;
    final progress = gameState.dungeonProgressById[dungeon.dungeonId];
    final bestStars = progress?.bestStars ?? 0;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 460),
      child: Container(
        key: ValueKey<String>('literacy_dungeon_${dungeon.dungeonId}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: domain.softBgColor.withAlpha(180),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: domain.accentColor, width: 2),
        ),
        child: Row(
          children: <Widget>[
            PackArtworkView(
              mediaRef: dungeon.gameMode?.visualProp,
              fallbackKey:
                  dungeon.gameMode?.visualProp?.path ?? dungeon.dungeonId,
              packLocation: pack.locationForDungeon(dungeon.dungeonId),
              packRootPath: pack.packRoot,
              width: 82,
              height: 68,
              borderRadius: 14,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    dungeon.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                  Text(bookLabel(dungeon.grade, dungeon.semester)),
                  if (bestStars > 0)
                    Row(
                      children: <Widget>[
                        for (var s = 1; s <= 3; s++)
                          Icon(
                            s <= bestStars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 16,
                            color: StudyBuddyColors.starlightGold,
                          ),
                      ],
                    )
                  else
                    Text(
                      dungeon.storyTheme,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  const SizedBox(height: 6),
                  TactileGameButton(
                    key: ValueKey<String>(
                      'literacy_open_dungeon_${dungeon.dungeonId}',
                    ),
                    onPressed: () => _enterDungeon(gameState, dungeon),
                    minHeight: StudyBuddyColors.minButtonHeight,
                    backgroundColor: domain.accentColor,
                    shadowColor: domain.shadowColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.play_arrow_rounded, size: 22),
                        SizedBox(width: 4),
                        Text('去玩探索副本'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
