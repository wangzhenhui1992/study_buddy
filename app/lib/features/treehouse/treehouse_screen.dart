import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Secret Treehouse (v1):
/// - Left stage: warm custom-painted timber cabin + >= 72dp tappable companion
///   triggering bouncy hop, heart/star particles, and `pet_interactions.pet_tap`
///   speech bubble + offline voice playback.
/// - Right panel: "冒险故事绘本" gallery showing all collected `storybook_page`
///   cards with enlarged viewer & offline voice replay.
class TreehouseScreen extends ConsumerStatefulWidget {
  const TreehouseScreen({super.key});

  @override
  ConsumerState<TreehouseScreen> createState() => _TreehouseScreenState();
}

class _TreehouseScreenState extends ConsumerState<TreehouseScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hopController;
  CompanionExpression _expression = CompanionExpression.idle;
  String? _speechBubbleText;
  int _particleNonce = 0;

  @override
  void initState() {
    super.initState();
    _hopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _hopController.dispose();
    super.dispose();
  }

  void _handlePetTap(
    CompanionDefinition companion,
    String packRoot,
  ) {
    final petTapScript =
        companion.petInteractions?.petTap ?? companion.greetingVoice;
    setState(() {
      _expression = _particleNonce.isEven
          ? CompanionExpression.happy
          : CompanionExpression.celebrate;
      _speechBubbleText = petTapScript.text;
      _particleNonce += 1;
    });
    unawaited(_hopController.forward(from: 0));
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            petTapScript,
            packRootPath: packRoot,
          ),
    );
  }

  Future<void> _openStorybookPageDialog(
    StorybookPage page,
    String packRoot,
  ) async {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            page.voiceScript,
            packRootPath: packRoot,
          ),
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    PackArtworkView(
                      mediaRef: page.visual,
                      fallbackKey: page.pageId,
                      packRootPath: packRoot,
                      height: 200,
                      borderRadius: 20,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      page.title,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      page.summaryText,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                        color: StudyBuddyColors.inkSecondary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        VoiceSpeakerButton(
                          key: ValueKey<String>(
                            'treehouse_dialog_voice_${page.pageId}',
                          ),
                          label: '重听朗读',
                          onPressed: () {
                            unawaited(
                              ref.read(audioVoiceServiceProvider).speak(
                                    page.voiceScript,
                                    packRootPath: packRoot,
                                  ),
                            );
                          },
                        ),
                        const Spacer(),
                        TactileGameButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          backgroundColor: StudyBuddyColors.forestEmerald,
                          shadowColor: StudyBuddyColors.forestDeep,
                          child: const Text('合上绘本'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    if (gameState == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在推开秘密树屋的木门……')),
      );
    }

    final companion = gameState.activeCompanionDef ??
        gameState.pack.starterCompanions.first;
    final companionState = gameState.activeCompanionState;
    final bondPoints = companionState?.bondPoints ?? 0;
    final evoStage = companionState?.evolutionStage ?? 1;
    final currentEvoDef = companion.evolutionStages.isEmpty
        ? null
        : companion.evolutionStages.firstWhere(
            (s) => s.stage == evoStage,
            orElse: () => companion.evolutionStages.first,
          );
    final pages = gameState.collectedStorybookPages;

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 740;
            final compact = constraints.maxHeight < 650;

            return Padding(
              padding: EdgeInsets.all(compact ? 12 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopBar(
                    companion: companion,
                    bondPoints: bondPoints,
                    stageTitle: currentEvoDef?.title ?? companion.species,
                  ),
                  SizedBox(height: compact ? 10 : 14),
                  Expanded(
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                flex: 11,
                                child: _buildCompanionStageCard(
                                  companion: companion,
                                  bondPoints: bondPoints,
                                  evoStage: evoStage,
                                  stageTitle:
                                      currentEvoDef?.title ?? companion.species,
                                  packRoot: gameState.pack.packRoot,
                                  compact: compact,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: 10,
                                child: _buildStorybookGalleryCard(
                                  pages: pages,
                                  packRoot: gameState.pack.packRoot,
                                  compact: compact,
                                ),
                              ),
                            ],
                          )
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                SizedBox(
                                  height: 360,
                                  child: _buildCompanionStageCard(
                                    companion: companion,
                                    bondPoints: bondPoints,
                                    evoStage: evoStage,
                                    stageTitle: currentEvoDef?.title ??
                                        companion.species,
                                    packRoot: gameState.pack.packRoot,
                                    compact: true,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  height: 340,
                                  child: _buildStorybookGalleryCard(
                                    pages: pages,
                                    packRoot: gameState.pack.packRoot,
                                    compact: true,
                                  ),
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
    required CompanionDefinition companion,
    required int bondPoints,
    required String stageTitle,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('treehouse_back_island_btn'),
          onPressed: () => context.go('/island'),
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.map_rounded, size: 22),
              SizedBox(width: 6),
              Text('返回地图'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const Icon(
          Icons.cabin_rounded,
          color: StudyBuddyColors.barkBrown,
          size: 28,
        ),
        const SizedBox(width: 8),
        const Text(
          '秘密树屋',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: StudyBuddyColors.inkPrimary,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: StudyBuddyColors.coralSoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.warmCoral,
              width: 2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.favorite_rounded,
                color: StudyBuddyColors.warmCoral,
                size: 20,
              ),
              const SizedBox(width: 6),
              Text(
                '$stageTitle · 亲密度 $bondPoints',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompanionStageCard({
    required CompanionDefinition companion,
    required int bondPoints,
    required int evoStage,
    required String stageTitle,
    required String packRoot,
    required bool compact,
  }) {
    final bubbleText =
        _speechBubbleText ?? '点一点摸摸${companion.name}，听听它想对你说什么吧！';
    return Container(
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(23),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  const CustomPaint(painter: TreehouseBackdropPainter()),
                  // Speech bubble near top
                  Positioned(
                    top: 14,
                    left: 16,
                    right: 16,
                    child: Container(
                      key: const ValueKey<String>('treehouse_speech_bubble'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.warmPaper.withAlpha(242),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: StudyBuddyColors.starlightGold,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        bubbleText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.inkPrimary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                  // Large interactive tappable companion hitbox (>= 140dp)
                  Align(
                    alignment: const Alignment(0, 0.56),
                    child: Semantics(
                      button: true,
                      label: '摸摸${companion.name}',
                      child: GestureDetector(
                        key: const ValueKey<String>(
                          'treehouse_companion_tap_area',
                        ),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _handlePetTap(companion, packRoot),
                        child: AnimatedBuilder(
                          animation: _hopController,
                          builder: (context, child) {
                            final t = _hopController.value;
                            final hopY = -math.sin(t * math.pi) * 24.0;
                            final scale = 1.0 + math.sin(t * math.pi) * 0.10;
                            return Transform.translate(
                              offset: Offset(0, hopY),
                              child: Transform.scale(scale: scale, child: child),
                            );
                          },
                          child: SizedBox(
                            width: compact ? 156 : 186,
                            height: compact ? 156 : 186,
                            child: Center(
                              child: CompanionIllustration(
                                companionId: companion.companionId,
                                expression: _expression,
                                evolutionStage: evoStage,
                                size: compact ? 148 : 176,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  StarlightBurstOverlay(
                    burstNonce: _particleNonce,
                    includeHearts: true,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${companion.species}${companion.name} · 阶段 $evoStage（$stageTitle）',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                      if (companion.petSkill != null)
                        Text(
                          '伙伴技能：${companion.petSkill!.name}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: StudyBuddyColors.forestEmerald,
                          ),
                        ),
                    ],
                  ),
                ),
                TactileGameButton(
                  key: const ValueKey<String>('treehouse_pet_button'),
                  onPressed: () => _handlePetTap(companion, packRoot),
                  backgroundColor: StudyBuddyColors.warmCoral,
                  shadowColor: StudyBuddyColors.coralDeep,
                  debounceDuration: Duration.zero,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.favorite_rounded, size: 20),
                      SizedBox(width: 6),
                      Text('摸摸头'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStorybookGalleryCard({
    required List<StorybookPage> pages,
    required String packRoot,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.menu_book_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 26,
              ),
              const SizedBox(width: 8),
              const Text(
                '冒险故事绘本',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.forestSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '已收藏 ${pages.length} 页',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.forestDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: pages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_stories_outlined,
                            size: 48,
                            color: StudyBuddyColors.barkSoft,
                          ),
                          SizedBox(height: 10),
                          Text(
                            '还没有收藏到故事绘本页哦！去小岛完成故事与冒险，绘本就会一页页亮起来！',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: StudyBuddyColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: pages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final page = pages[index];
                      return InkWell(
                        key: ValueKey<String>(
                          'treehouse_storybook_card_${page.pageId}',
                        ),
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _openStorybookPageDialog(page, packRoot),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: StudyBuddyColors.creamCanvas,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: StudyBuddyColors.outlineWarm,
                              width: 2,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              PackArtworkView(
                                mediaRef: page.visual,
                                fallbackKey: page.pageId,
                                packRootPath: packRoot,
                                width: 92,
                                height: 74,
                                borderRadius: 14,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      page.title,
                                      style: const TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                        color: StudyBuddyColors.inkPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      page.summaryText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: StudyBuddyColors.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              VoiceSpeakerButton(
                                key: ValueKey<String>(
                                  'treehouse_page_voice_${page.pageId}',
                                ),
                                size: StudyBuddyColors.minButtonHeight,
                                onPressed: () {
                                  unawaited(
                                    ref.read(audioVoiceServiceProvider).speak(
                                          page.voiceScript,
                                          packRootPath: packRoot,
                                        ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
