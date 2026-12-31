import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/pack_models/pack_models.dart';
import '../island_map/course_picker.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Hub listing all offline preview guides & picture-book study materials from
/// the loaded content pack (`/preview`), filterable by subject with previewed
/// badges and >= 56dp touch targets.
class PreviewGuideHubScreen extends ConsumerStatefulWidget {
  const PreviewGuideHubScreen({super.key});

  @override
  ConsumerState<PreviewGuideHubScreen> createState() =>
      _PreviewGuideHubScreenState();
}

class _PreviewGuideHubScreenState extends ConsumerState<PreviewGuideHubScreen> {
  String _selectedSubject = 'all';
  bool? _showPinyinOverride;

  void _speak(VoiceScript script, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(script, packRootPath: packRoot),
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(cue, packRootPath: packRoot),
    );
  }

  void _navigateTo(String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  CurriculumUnit? _unitForMaterial(
    LoadedContentPack pack,
    LearningMaterial material,
  ) {
    final kpSet = material.kpIds.toSet();
    return pack.units.firstWhereOrNull(
      (u) => u.knowledgePoints.any((kp) => kpSet.contains(kp.kpId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在打开预习侦察书架……')),
      );
    }

    final pack = gameState.pack;
    final shelf = CourseShelf.of(
      gameState.availableMaterials,
      (m) => (grade: m.grade, semester: m.semester),
      preferred: gameState.preferredBook,
      selection: ref.watch(selectedCourseBookProvider),
    );
    final materials = shelf.items;
    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;

    final availableSubjects = <String>{
      for (final s in CurriculumMetadataStyle.kPreferredSubjectOrder)
        if (materials.any((m) => m.subject == s)) s,
      for (final m in materials)
        if (!CurriculumMetadataStyle.kPreferredSubjectOrder.contains(m.subject))
          m.subject,
    }.toList();

    if (!availableSubjects.contains(_selectedSubject)) _selectedSubject = 'all';
    final filteredMaterials = _selectedSubject == 'all'
        ? materials
        : materials
              .where((m) => m.subject == _selectedSubject)
              .toList(growable: false);

    final previewedCount = materials
        .where((m) => gameState.isMaterialPreviewed(m.materialId))
        .length;

    const greetingScript = VoiceScript(
      text: '欢迎来到预习侦察站！出发前，选一张绘本卡，或者去微课剧场，边看边答吧！',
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
                    packRoot: pack.packRoot,
                    showPinyin: showPinyin,
                    previewedCount: previewedCount,
                    shelf: shelf,
                    greetingScript: greetingScript,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  _buildCompanionAndFilterBar(
                    companionId: companionId,
                    evolutionStage: evoStage,
                    showPinyin: showPinyin,
                    packRoot: pack.packRoot,
                    availableSubjects: availableSubjects,
                    totalMaterials: materials.length,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  Expanded(
                    key: ValueKey((shelf.book, _selectedSubject)),
                    child: filteredMaterials.isEmpty
                        ? _buildEmptyState()
                        : LayoutBuilder(
                            builder: (context, gridConstraints) {
                              final columns = gridConstraints.maxWidth >= 780
                                  ? 2
                                  : 1;
                              final cardWidth = columns == 1
                                  ? gridConstraints.maxWidth
                                  : (gridConstraints.maxWidth - 14) / 2;
                              return SingleChildScrollView(
                                key: const ValueKey<String>(
                                  'preview_hub_scroll_view',
                                ),
                                child: Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: <Widget>[
                                    for (final material in filteredMaterials)
                                      SizedBox(
                                        width: cardWidth,
                                        child: _buildMaterialCard(
                                          pack: pack,
                                          material: material,
                                          unit: _unitForMaterial(
                                            pack,
                                            material,
                                          ),
                                          isPreviewed: gameState
                                              .isMaterialPreviewed(
                                                material.materialId,
                                              ),
                                          showPinyin: showPinyin,
                                          compact: compact,
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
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
    required String packRoot,
    required bool showPinyin,
    required int previewedCount,
    required CourseShelf<LearningMaterial> shelf,
    required VoiceScript greetingScript,
    required bool compact,
  }) {
    final totalCount = shelf.items.length;
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('preview_hub_back_map_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, packRoot);
            _navigateTo(AppRoutes.island);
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
              border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.menu_book_rounded,
                  color: StudyBuddyColors.forestEmerald,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PinyinTextDisplay(
                    text: '预习侦察 · 绘本导学卡',
                    pinyinText: 'yù xí zhēn chá · huì běn dǎo xué kǎ',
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
                  key: const ValueKey<String>('preview_hub_progress_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.forestSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '已侦察 $previewedCount/$totalCount',
                    style: const TextStyle(
                      fontSize: 13.5,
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
          key: const ValueKey<String>('preview_hub_voice_btn'),
          size: StudyBuddyColors.minButtonHeight,
          onPressed: () => _speak(greetingScript, packRoot),
        ),
        const SizedBox(width: 8),
        TactileGameButton(
          key: const ValueKey<String>('preview_hub_pinyin_btn'),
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

  Widget _buildCompanionAndFilterBar({
    required String companionId,
    required int evolutionStage,
    required bool showPinyin,
    required String packRoot,
    required List<String> availableSubjects,
    required int totalMaterials,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 16,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Wrap(
        spacing: StudyBuddyColors.minTouchSpacing,
        runSpacing: StudyBuddyColors.minTouchSpacing,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          CompanionIllustration(
            companionId: companionId,
            expression: CompanionExpression.curious,
            evolutionStage: evolutionStage,
            size: compact ? 46 : 54,
          ),
          TactileGameButton(
            key: const ValueKey<String>('preview_filter_all'),
            onPressed: () {
              _playSfx(SfxCue.tap, packRoot);
              setState(() => _selectedSubject = 'all');
            },
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: _selectedSubject == 'all'
                ? StudyBuddyColors.forestEmerald
                : StudyBuddyColors.softParchment,
            shadowColor: _selectedSubject == 'all'
                ? StudyBuddyColors.forestDeep
                : StudyBuddyColors.warmSand,
            foregroundColor: _selectedSubject == 'all'
                ? Colors.white
                : StudyBuddyColors.inkPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            debounceDuration: Duration.zero,
            child: Text('全部 ($totalMaterials)'),
          ),
          for (final subject in availableSubjects) ...<Widget>[
            Builder(
              builder: (context) {
                final meta = CurriculumMetadataStyle.subjectMeta(subject);
                final selected = _selectedSubject == subject;
                return TactileGameButton(
                  key: ValueKey<String>('preview_filter_$subject'),
                  onPressed: () {
                    _playSfx(SfxCue.tap, packRoot);
                    setState(() => _selectedSubject = subject);
                  },
                  minHeight: StudyBuddyColors.minButtonHeight,
                  backgroundColor: selected
                      ? meta.accentColor
                      : meta.softBgColor,
                  shadowColor: selected ? meta.shadowColor : meta.accentColor,
                  foregroundColor: selected
                      ? Colors.white
                      : StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  debounceDuration: Duration.zero,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(meta.icon, size: 20),
                      const SizedBox(width: 6),
                      Text(meta.label),
                    ],
                  ),
                );
              },
            ),
          ],
          TactileGameButton(
            key: const ValueKey<String>('preview_hub_videos_btn'),
            onPressed: () {
              _playSfx(SfxCue.tap, packRoot);
              _navigateTo('${AppRoutes.videos}?from=preview');
            },
            backgroundColor: StudyBuddyColors.coralSoft,
            shadowColor: StudyBuddyColors.warmCoral,
            foregroundColor: StudyBuddyColors.inkPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.movie_rounded, color: StudyBuddyColors.coralDeep),
                SizedBox(width: 6),
                Text('微课剧场'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMaterialCard({
    required LoadedContentPack pack,
    required LearningMaterial material,
    required CurriculumUnit? unit,
    required bool isPreviewed,
    required bool showPinyin,
    required bool compact,
  }) {
    final subjectMeta = CurriculumMetadataStyle.subjectMeta(material.subject);
    final firstVisual = material.slides.firstOrNull?.visual;
    final unitTitle =
        unit?.title ??
        (material.kpIds.isNotEmpty
            ? (pack
                      .knowledgePointsById[material.kpIds.first]
                      ?.kidFriendlyTitle ??
                  '')
            : '');

    return Container(
      key: ValueKey<String>('preview_material_card_${material.materialId}'),
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isPreviewed
              ? StudyBuddyColors.forestLeaf
              : StudyBuddyColors.outlineWarm,
          width: 2.5,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: StudyBuddyColors.warmSand,
            offset: Offset(0, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PackArtworkView(
                mediaRef: firstVisual,
                fallbackKey: firstVisual?.path ?? material.materialId,
                packRootPath: pack.packRoot,
                packLocation: pack.locationForMaterial(material.materialId),
                width: compact ? 116 : 136,
                height: compact ? 88 : 102,
                borderRadius: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: subjectMeta.softBgColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${subjectMeta.label} · ${bookLabel(material.grade, material.semester)} · ${CurriculumMetadataStyle.materialTypeLabel(material.materialType)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: subjectMeta.shadowColor,
                            ),
                          ),
                        ),
                        if (isPreviewed)
                          Container(
                            key: ValueKey<String>(
                              'preview_done_badge_${material.materialId}',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: StudyBuddyColors.forestSoft,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: StudyBuddyColors.forestEmerald,
                                width: 1.5,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 14,
                                  color: StudyBuddyColors.forestEmerald,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '已侦察',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: StudyBuddyColors.forestDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      material.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 16.5 : 18,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                        height: 1.25,
                      ),
                    ),
                    if (unitTitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        unitTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: StudyBuddyColors.inkSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    _buildMetaChip(
                      Icons.auto_stories_rounded,
                      '${material.slides.length} 张绘本卡',
                    ),
                    if (material.quickCheckQuestionIds.isNotEmpty)
                      _buildMetaChip(
                        Icons.quiz_rounded,
                        '${material.quickCheckQuestionIds.length} 道微自测',
                      ),
                    _buildMetaChip(
                      Icons.schedule_rounded,
                      '约 ${material.estimatedMinutes} 分钟',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              TactileGameButton(
                key: ValueKey<String>('preview_open_${material.materialId}'),
                onPressed: () {
                  _playSfx(SfxCue.tap, pack.packRoot);
                  _navigateTo('/preview/${material.materialId}');
                },
                minHeight: StudyBuddyColors.minButtonHeight,
                backgroundColor: isPreviewed
                    ? StudyBuddyColors.starlightGold
                    : StudyBuddyColors.forestEmerald,
                shadowColor: isPreviewed
                    ? StudyBuddyColors.starlightDeep
                    : StudyBuddyColors.forestDeep,
                foregroundColor: isPreviewed
                    ? StudyBuddyColors.inkPrimary
                    : Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      isPreviewed
                          ? Icons.replay_rounded
                          : Icons.explore_rounded,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(isPreviewed ? '再去看看' : '开始侦察'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: StudyBuddyColors.softParchment,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: StudyBuddyColors.inkSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: StudyBuddyColors.warmPaper,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
        ),
        child: const Text(
          '这个学科的新导学绘本正在制作中，先看看其他学科的侦察卡吧！',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: StudyBuddyColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
