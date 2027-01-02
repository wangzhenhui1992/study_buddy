import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../content_engine/pack_asset_source.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/equipment/equipment.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

enum _TreehouseTab {
  companion,
  equipment,
  decor,
  gallery,
}

class _SlotDescriptor {
  const _SlotDescriptor({
    required this.slot,
    required this.label,
    required this.icon,
    required this.emptyHint,
  });

  final String slot;
  final String label;
  final IconData icon;
  final String emptyHint;
}

const List<_SlotDescriptor> _kEquipSlotDescriptors = <_SlotDescriptor>[
  _SlotDescriptor(
    slot: 'head',
    label: '头饰',
    icon: Icons.auto_awesome_rounded,
    emptyHint: '去星光商城或铁匠铺探索可爱的冒险头饰吧！',
  ),
  _SlotDescriptor(
    slot: 'cloak',
    label: '披风',
    icon: Icons.shield_rounded,
    emptyHint: '去铁匠铺打造或闯关收集酷酷的冒险披风吧！',
  ),
  _SlotDescriptor(
    slot: 'weapon_tool',
    label: '魔法工具',
    icon: Icons.auto_fix_high_rounded,
    emptyHint: '去铁匠铺打造一件专属的魔法学习工具吧！',
  ),
  _SlotDescriptor(
    slot: 'backpack',
    label: '书包',
    icon: Icons.backpack_rounded,
    emptyHint: '去星光商城兑换或闯关收获轻便的探索书包吧！',
  ),
  _SlotDescriptor(
    slot: 'outfit',
    label: '装扮',
    icon: Icons.checkroom_rounded,
    emptyHint: '通关冒险关卡或完成任务可解锁特别装扮！',
  ),
  _SlotDescriptor(
    slot: 'pet_gear',
    label: '伙伴专属',
    icon: Icons.pets_rounded,
    emptyHint: '去铁匠铺为学习伙伴打造专属装备吧！',
  ),
];

const List<_SlotDescriptor> _kDecorSlotDescriptors = <_SlotDescriptor>[
  _SlotDescriptor(
    slot: 'wall_lantern',
    label: '墙面灯笼',
    icon: Icons.lightbulb_rounded,
    emptyHint: '挑战单元 Boss 或探索岛屿可收获温暖墙面灯饰！',
  ),
  _SlotDescriptor(
    slot: 'desk_prop',
    label: '书桌摆件',
    icon: Icons.public_rounded,
    emptyHint: '去星光商城兑换有趣的书桌摆件装点树屋吧！',
  ),
  _SlotDescriptor(
    slot: 'window_view',
    label: '窗外风景',
    icon: Icons.nights_stay_rounded,
    emptyHint: '探索更多主题窗景摆件即可装扮树屋圆窗！',
  ),
  _SlotDescriptor(
    slot: 'floor_rug',
    label: '树屋地毯',
    icon: Icons.weekend_rounded,
    emptyHint: '去星光商城兑换舒适地毯让秘密树屋更温馨！',
  ),
];

/// Deeply upgraded Secret Treehouse (`/treehouse`) supporting:
/// 1. Live interactive cabin canvas with 4-slot decor, layered hero avatar,
///    tappable 3-stage evolving companion with `pet_gear`, and quick mini shelf.
/// 2. Four kid-safe (`>= 56dp`) interactive tabs:
///    - 伙伴陪伴与进化（摸头、喂食消耗零食加亲密度、进化欢庆弹窗、免费领养切换伙伴、亲密度小剧场）
///    - 5 槽位装备与换装（头饰/披风/魔法工具/书包/装扮/宠物专属 + 实时学习助力总览）
///    - 树屋装扮（4 个 `treehouse_slot` 即时预览与持久化）
///    - 绘本与徽章墙（收藏绘本离线朗读、全部徽章墙与冒险成长时间轴）
class TreehouseScreen extends ConsumerStatefulWidget {
  const TreehouseScreen({super.key});

  @override
  ConsumerState<TreehouseScreen> createState() => _TreehouseScreenState();
}

class _TreehouseScreenState extends ConsumerState<TreehouseScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hopController;
  _TreehouseTab _activeTab = _TreehouseTab.companion;
  CompanionExpression _expression = CompanionExpression.idle;
  String? _speechBubbleText;
  String? _actionFeedbackError;
  bool _isMutating = false;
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

  PackLocation? _locationFor(String entityId) => ref
      .read(gameSessionControllerProvider)
      .valueOrNull
      ?.pack
      .locationForEntity(entityId);

  void _playVoice(
    VoiceScript script,
    String packRoot,
    String ownerId, {
    bool manual = false,
  }) {
    ref.readAloud(
      script,
      manual: manual,
      packRoot: packRoot,
      location: _locationFor(ownerId),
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
      _actionFeedbackError = null;
      _particleNonce += 1;
    });
    unawaited(_hopController.forward(from: 0));
    _playSfx(SfxCue.tap, packRoot);
    _playVoice(petTapScript, packRoot, companion.companionId, manual: true);
  }

  Future<void> _handleFeedSnack({
    required RewardItem snack,
    required CompanionDefinition companion,
    required String packRoot,
  }) async {
    if (_isMutating) {
      return;
    }
    setState(() {
      _isMutating = true;
      _actionFeedbackError = null;
    });
    try {
      final result = await ref
          .read(gameSessionControllerProvider.notifier)
          .feedActiveCompanion(snackRewardId: snack.rewardId);
      if (!mounted) {
        return;
      }
      if (!result.succeeded) {
        setState(() {
          _actionFeedbackError = result.message;
        });
        _playSfx(SfxCue.gentleRetry, packRoot);
        return;
      }

      final feedScript =
          companion.petInteractions?.feedSnack ?? companion.greetingVoice;
      setState(() {
        _expression = result.evolved
            ? CompanionExpression.celebrate
            : CompanionExpression.happy;
        _speechBubbleText = '${feedScript.text}（亲密度 +${result.bondDelta}）';
        _particleNonce += 1;
      });
      unawaited(_hopController.forward(from: 0));
      _playSfx(result.evolved ? SfxCue.victory : SfxCue.correct, packRoot);
      _playVoice(feedScript, packRoot, companion.companionId);

      if (result.evolved) {
        await _showEvolutionCelebrationDialog(
          companion: companion,
          feedResult: result,
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _actionFeedbackError = '喂食保存时遇到一点小状况，请再试一次吧！';
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
    } finally {
      if (mounted) {
        setState(() {
          _isMutating = false;
        });
      }
    }
  }

  Future<void> _showEvolutionCelebrationDialog({
    required CompanionDefinition companion,
    required CompanionFeedResult feedResult,
  }) async {
    final stageTitle =
        feedResult.newEvolutionStage?.title ?? '阶段 ${feedResult.newStage}';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: const ValueKey<String>('companion_evolution_dialog'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.starlightSoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: StudyBuddyColors.starlightGold,
                          width: 2,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: StudyBuddyColors.starlightDeep,
                            size: 20,
                          ),
                          SizedBox(width: 6),
                          Text(
                            '伙伴星光进化啦！',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CompanionIllustration(
                      companionId: companion.companionId,
                      expression: CompanionExpression.celebrate,
                      evolutionStage: feedResult.newStage,
                      size: 152,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '阶段 ${feedResult.newStage} · $stageTitle',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${companion.name}的亲密度达到 ${feedResult.newBondPoints}，变得更加闪亮勇敢啦！',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TactileGameButton(
                      key: const ValueKey<String>(
                        'companion_evolution_close_btn',
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      backgroundColor: StudyBuddyColors.forestEmerald,
                      shadowColor: StudyBuddyColors.forestDeep,
                      child: const Text('太棒啦！继续陪伴'),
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

  Future<void> _handleSwitchCompanion({
    required CompanionDefinition target,
    required String packRoot,
  }) async {
    if (_isMutating) {
      return;
    }
    setState(() {
      _isMutating = true;
      _actionFeedbackError = null;
    });
    try {
      await ref
          .read(gameSessionControllerProvider.notifier)
          .adoptOrSwitchCompanion(target.companionId);
      if (!mounted) {
        return;
      }
      setState(() {
        _expression = CompanionExpression.happy;
        _speechBubbleText = target.greetingVoice.text;
        _particleNonce += 1;
      });
      unawaited(_hopController.forward(from: 0));
      _playSfx(SfxCue.stageAdvance, packRoot);
      _playVoice(target.greetingVoice, packRoot, target.companionId);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _actionFeedbackError = '切换伙伴时遇到一点小状况，请再试一次吧！';
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
    } finally {
      if (mounted) {
        setState(() {
          _isMutating = false;
        });
      }
    }
  }

  Future<void> _handleEquipItem({
    required RewardItem reward,
    required String slot,
    required CompanionDefinition companion,
    required String packRoot,
  }) async {
    if (_isMutating) {
      return;
    }
    setState(() {
      _isMutating = true;
      _actionFeedbackError = null;
    });
    try {
      await ref
          .read(gameSessionControllerProvider.notifier)
          .equipInventoryItem(rewardId: reward.rewardId, slot: slot);
      if (!mounted) {
        return;
      }
      final isPetGear = slot == EquipmentBonusCalculator.kPetGearSlot;
      final isDecor = AppGameState.kTreehouseDecorSlots.contains(slot);
      setState(() {
        _expression = CompanionExpression.celebrate;
        _particleNonce += 1;
        if (isPetGear) {
          _speechBubbleText = companion.petInteractions?.equipGear.text ??
              '戴上「${reward.name}」好神气呀！';
        } else if (isDecor) {
          _speechBubbleText = '哇！「${reward.name}」摆在树屋里真温馨！';
        } else {
          _speechBubbleText = '穿上了「${reward.name}」，冒险能量满满！';
        }
      });
      unawaited(_hopController.forward(from: 0));
      _playSfx(SfxCue.correct, packRoot);
      if (isPetGear && companion.petInteractions?.equipGear != null) {
        _playVoice(
          companion.petInteractions!.equipGear,
          packRoot,
          companion.companionId,
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _actionFeedbackError = '穿戴装备时遇到一点小状况，请再试一次吧！';
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
    } finally {
      if (mounted) {
        setState(() {
          _isMutating = false;
        });
      }
    }
  }

  Future<void> _handleUnequipSlot({
    required String slot,
    required String slotLabel,
    required String packRoot,
  }) async {
    if (_isMutating) {
      return;
    }
    setState(() {
      _isMutating = true;
      _actionFeedbackError = null;
    });
    try {
      await ref.read(gameSessionControllerProvider.notifier).unequipSlot(slot);
      if (!mounted) {
        return;
      }
      setState(() {
        _expression = CompanionExpression.idle;
        _speechBubbleText = '已收起「$slotLabel」槽位的物品，随时可以再换上哦！';
      });
      _playSfx(SfxCue.tap, packRoot);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _actionFeedbackError = '收起物品时遇到一点小状况，请再试一次吧！';
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
    } finally {
      if (mounted) {
        setState(() {
          _isMutating = false;
        });
      }
    }
  }

  Future<void> _openStorybookPageDialog(
    StorybookPage page,
    String packRoot,
  ) async {
    _playVoice(page.voiceScript, packRoot, page.pageId);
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
                      packLocation: _locationFor(page.pageId),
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
                          onPressed: () =>
                              _playVoice(page.voiceScript, packRoot, page.pageId, manual: true),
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
    final profile = gameState?.profile;
    if (gameState == null || profile == null) {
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
    final stageTitle = currentEvoDef?.title ?? companion.species;

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 740;
            final compact = constraints.maxHeight < 650;

            return Padding(
              padding: EdgeInsets.all(compact ? 10 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopBar(
                    profile: profile,
                    companion: companion,
                    bondPoints: bondPoints,
                    stageTitle: stageTitle,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  if (_actionFeedbackError != null) ...<Widget>[
                    Container(
                      key: const ValueKey<String>('treehouse_error_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.gentleRetryBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: StudyBuddyColors.gentleRetryBorder,
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.info_outline_rounded,
                            color: StudyBuddyColors.gentleRetryText,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _actionFeedbackError!,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: StudyBuddyColors.gentleRetryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Expanded(
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                flex: 10,
                                child: _buildCompanionStageCard(
                                  gameState: gameState,
                                  profile: profile,
                                  companion: companion,
                                  bondPoints: bondPoints,
                                  evoStage: evoStage,
                                  stageTitle: stageTitle,
                                  compact: compact,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 12,
                                child: _buildRightTabbedPanel(
                                  gameState: gameState,
                                  profile: profile,
                                  companion: companion,
                                  bondPoints: bondPoints,
                                  evoStage: evoStage,
                                  stageTitle: stageTitle,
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
                                    gameState: gameState,
                                    profile: profile,
                                    companion: companion,
                                    bondPoints: bondPoints,
                                    evoStage: evoStage,
                                    stageTitle: stageTitle,
                                    compact: true,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 440,
                                  child: _buildRightTabbedPanel(
                                    gameState: gameState,
                                    profile: profile,
                                    companion: companion,
                                    bondPoints: bondPoints,
                                    evoStage: evoStage,
                                    stageTitle: stageTitle,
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
    required ChildProfile profile,
    required CompanionDefinition companion,
    required int bondPoints,
    required String stageTitle,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('treehouse_back_island_btn'),
          onPressed: () => context.go(AppRoutes.island),
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.map_rounded, size: 22),
              SizedBox(width: 6),
              Text('返回地图'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const Icon(
          Icons.cabin_rounded,
          color: StudyBuddyColors.barkBrown,
          size: 26,
        ),
        const SizedBox(width: 6),
        Text(
          '秘密树屋',
          style: TextStyle(
            fontSize: compact ? 20 : 22,
            fontWeight: FontWeight.w900,
            color: StudyBuddyColors.inkPrimary,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: StudyBuddyColors.starlightSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 2,
            ),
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
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Container(
            key: const ValueKey<String>('treehouse_bond_header_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: StudyBuddyColors.coralSoft,
              borderRadius: BorderRadius.circular(16),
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
                  size: 18,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    '$stageTitle · 亲密度 $bondPoints',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompanionStageCard({
    required AppGameState gameState,
    required ChildProfile profile,
    required CompanionDefinition companion,
    required int bondPoints,
    required int evoStage,
    required String stageTitle,
    required bool compact,
  }) {
    final packRoot = gameState.pack.packRoot;
    final pages = gameState.collectedStorybookPages;
    final bondStoryId = gameState.availableCompanionBondStoryId;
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
                  CustomPaint(
                    key: const ValueKey<String>('treehouse_backdrop_canvas'),
                    painter: TreehouseBackdropPainter(
                      equippedDecorBySlot: gameState.equippedTreehouseBySlot,
                    ),
                  ),
                  // Speech bubble near top
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Container(
                      key: const ValueKey<String>('treehouse_speech_bubble'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.warmPaper.withAlpha(242),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: StudyBuddyColors.starlightGold,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        bubbleText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: compact ? 14 : 15.5,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.inkPrimary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                  // Live equipped Hero Explorer standing on left side of treehouse rug
                  Positioned(
                    left: 16,
                    bottom: compact ? 14 : 20,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ExplorerAvatarIllustration(
                          key: const ValueKey<String>('treehouse_hero_preview'),
                          avatarId: profile.avatarId,
                          equippedSlots: gameState.equippedHeroBySlot,
                          size: compact ? 76 : 92,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: StudyBuddyColors.warmPaper.withAlpha(235),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: StudyBuddyColors.outlineWarm,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            profile.nickname,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Large interactive tappable companion hitbox (>= 136dp)
                  Align(
                    alignment: const Alignment(0.24, 0.70),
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
                            final hopY = -math.sin(t * math.pi) * 22.0;
                            final scale = 1.0 + math.sin(t * math.pi) * 0.10;
                            return Transform.translate(
                              offset: Offset(0, hopY),
                              child: Transform.scale(scale: scale, child: child),
                            );
                          },
                          child: SizedBox(
                            width: compact ? 140 : 172,
                            height: compact ? 140 : 172,
                            child: Center(
                              child: CompanionIllustration(
                                key: const ValueKey<String>(
                                  'treehouse_companion_illustration',
                                ),
                                companionId: companion.companionId,
                                expression: _expression,
                                evolutionStage: evoStage,
                                equippedPetGearId: gameState.activePetGearId,
                                size: compact ? 132 : 162,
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
          // Companion info + quick pet + optional bond story invite
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: compact ? 8 : 10,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${companion.species}${companion.name} · 阶段 $evoStage（$stageTitle）',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                      if (companion.petSkill != null)
                        Text(
                          '伙伴技能：${companion.petSkill!.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: StudyBuddyColors.forestEmerald,
                          ),
                        ),
                    ],
                  ),
                ),
                if (bondStoryId != null) ...<Widget>[
                  const SizedBox(width: 8),
                  TactileGameButton(
                    key: const ValueKey<String>('treehouse_bond_story_btn'),
                    onPressed: () => context.go(
                      AppRoutes.story(bondStoryId, next: AppRoutes.treehouse),
                    ),
                    backgroundColor: StudyBuddyColors.starlightGold,
                    shadowColor: StudyBuddyColors.starlightDeep,
                    foregroundColor: StudyBuddyColors.inkPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(Icons.auto_stories_rounded, size: 19),
                        const SizedBox(width: 4),
                        Text(
                          gameState.hasNewCompanionBondStory
                              ? '开启伙伴小剧场'
                              : '重温小剧场',
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                TactileGameButton(
                  key: const ValueKey<String>('treehouse_pet_button'),
                  onPressed: () => _handlePetTap(companion, packRoot),
                  backgroundColor: StudyBuddyColors.warmCoral,
                  shadowColor: StudyBuddyColors.coralDeep,
                  debounceDuration: Duration.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.favorite_rounded, size: 19),
                      SizedBox(width: 5),
                      Text('摸摸头', style: TextStyle(fontSize: 14)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Cozy mini bookshelf strip keeping collected storybook pages always reachable
          if (pages.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              decoration: const BoxDecoration(
                color: StudyBuddyColors.softParchment,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(23),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 18,
                      color: StudyBuddyColors.forestEmerald,
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.forestSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '已收藏 ${pages.length} 页',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.forestDeep,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final page in pages) ...<Widget>[
                      InkWell(
                        onTap: () => _openStorybookPageDialog(page, packRoot),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: StudyBuddyColors.warmPaper,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: StudyBuddyColors.outlineWarm,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            page.title,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRightTabbedPanel({
    required AppGameState gameState,
    required ChildProfile profile,
    required CompanionDefinition companion,
    required int bondPoints,
    required int evoStage,
    required String stageTitle,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildTabSelectorBar(gameState: gameState),
          SizedBox(height: compact ? 8 : 12),
          Expanded(
            child: switch (_activeTab) {
              _TreehouseTab.companion => _buildCompanionCareTab(
                  gameState: gameState,
                  companion: companion,
                  bondPoints: bondPoints,
                  evoStage: evoStage,
                  stageTitle: stageTitle,
                ),
              _TreehouseTab.equipment => _buildEquipmentTab(
                  gameState: gameState,
                  companion: companion,
                ),
              _TreehouseTab.decor => _buildDecorTab(
                  gameState: gameState,
                  companion: companion,
                ),
              _TreehouseTab.gallery => _buildGalleryAndBadgesTab(
                  gameState: gameState,
                  profile: profile,
                ),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelectorBar({required AppGameState gameState}) {
    final tabs = <(_TreehouseTab, String, String, IconData, bool)>[
      (
        _TreehouseTab.companion,
        'treehouse_tab_companion',
        '伙伴',
        Icons.pets_rounded,
        gameState.hasNewCompanionBondStory,
      ),
      (
        _TreehouseTab.equipment,
        'treehouse_tab_equipment',
        '装备',
        Icons.shield_rounded,
        false,
      ),
      (
        _TreehouseTab.decor,
        'treehouse_tab_decor',
        '装扮',
        Icons.chair_rounded,
        false,
      ),
      (
        _TreehouseTab.gallery,
        'treehouse_tab_gallery',
        '绘本墙',
        Icons.auto_stories_rounded,
        false,
      ),
    ];

    return Row(
      children: <Widget>[
        for (var i = 0; i < tabs.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _buildTabButton(
              tab: tabs[i].$1,
              keyName: tabs[i].$2,
              label: tabs[i].$3,
              icon: tabs[i].$4,
              showDot: tabs[i].$5,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTabButton({
    required _TreehouseTab tab,
    required String keyName,
    required String label,
    required IconData icon,
    required bool showDot,
  }) {
    final selected = _activeTab == tab;
    return TactileGameButton(
      key: ValueKey<String>(keyName),
      minHeight: StudyBuddyColors.minButtonHeight,
      debounceDuration: Duration.zero,
      onPressed: () {
        if (_activeTab != tab) {
          setState(() {
            _activeTab = tab;
          });
        }
      },
      backgroundColor: selected
          ? StudyBuddyColors.forestEmerald
          : StudyBuddyColors.softParchment,
      shadowColor:
          selected ? StudyBuddyColors.forestDeep : StudyBuddyColors.warmSand,
      foregroundColor: selected ? Colors.white : StudyBuddyColors.inkPrimary,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 19),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
          if (showDot) ...<Widget>[
            const SizedBox(width: 4),
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: StudyBuddyColors.starlightGold,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompanionCareTab({
    required AppGameState gameState,
    required CompanionDefinition companion,
    required int bondPoints,
    required int evoStage,
    required String stageTitle,
  }) {
    final packRoot = gameState.pack.packRoot;
    final stages = List<CompanionEvolutionStage>.from(companion.evolutionStages)
      ..sort((a, b) => a.stage.compareTo(b.stage));
    final nextStage = stages.cast<CompanionEvolutionStage?>().firstWhere(
          (s) => s != null && s.minBondPoints > bondPoints,
          orElse: () => null,
        );
    final prevFloor = stages
        .where((s) => s.minBondPoints <= bondPoints)
        .fold<int>(0, (acc, s) => s.minBondPoints > acc ? s.minBondPoints : acc);
    final double progress = nextStage == null
        ? 1.0
        : ((bondPoints - prevFloor) /
                math.max(1, nextStage.minBondPoints - prevFloor))
            .clamp(0.0, 1.0);

    final snacks = gameState.pack.rewards
        .where((r) => r.category == 'pet_snack')
        .toList();
    final bondStoryId = gameState.availableCompanionBondStoryId;

    return SingleChildScrollView(
      key: const ValueKey<String>('treehouse_companion_tab_list'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
        // 1. Evolution stage progress & pet skill overview
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.creamCanvas,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '阶段 $evoStage / ${math.max(3, stages.length)} · $stageTitle',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                  ),
                  Text(
                    nextStage == null
                        ? '满阶觉醒 ★'
                        : '亲密度 $bondPoints / ${nextStage.minBondPoints}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.warmCoral,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 11,
                  backgroundColor: StudyBuddyColors.softParchment,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    StudyBuddyColors.warmCoral,
                  ),
                ),
              ),
              if (stages.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final s in stages)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: evoStage >= s.stage
                              ? StudyBuddyColors.forestSoft
                              : StudyBuddyColors.softParchment,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: evoStage >= s.stage
                                ? StudyBuddyColors.forestLeaf
                                : StudyBuddyColors.outlineWarm,
                          ),
                        ),
                        child: Text(
                          '阶段${s.stage} ${s.title} (${s.minBondPoints})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: evoStage >= s.stage
                                ? StudyBuddyColors.forestDeep
                                : StudyBuddyColors.inkSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (companion.petSkill != null) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.forestSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '专属技能「${companion.petSkill!.name}」：${companion.petSkill!.description}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.forestDeep,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
              if (bondStoryId != null) ...<Widget>[
                const SizedBox(height: 10),
                TactileGameButton(
                  key: const ValueKey<String>('treehouse_tab_bond_story_btn'),
                  onPressed: () => context.go(
                    AppRoutes.story(bondStoryId, next: AppRoutes.treehouse),
                  ),
                  backgroundColor: StudyBuddyColors.starlightGold,
                  shadowColor: StudyBuddyColors.starlightDeep,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(Icons.auto_stories_rounded, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        gameState.hasNewCompanionBondStory
                            ? '亲密度达标！开启伙伴小剧场'
                            : '重温伙伴树屋小剧场',
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Pet Snacks Feeding Section
        const Text(
          '喂食美味小零食（亲密度只增不减）',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: StudyBuddyColors.inkPrimary,
          ),
        ),
        const SizedBox(height: 8),
        for (final snack in snacks) ...<Widget>[
          _buildSnackRow(
            snack: snack,
            ownedQty:
                gameState.inventoryByRewardId[snack.rewardId]?.quantity ?? 0,
            companion: companion,
            bonuses: gameState.effectiveBonuses,
            packRoot: packRoot,
          ),
          const SizedBox(height: 8),
        ],

        // 3. Free Companion Adoption & Switching
        const SizedBox(height: 4),
        const Text(
          '免费领养与切换星光伙伴',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: StudyBuddyColors.inkPrimary,
          ),
        ),
        const SizedBox(height: 8),
        for (final candidate in gameState.pack.companions) ...<Widget>[
          _buildCompanionSwitchCard(
            candidate: candidate,
            gameState: gameState,
            packRoot: packRoot,
          ),
          const SizedBox(height: 8),
        ],
        ],
      ),
    );
  }

  Widget _buildSnackRow({
    required RewardItem snack,
    required int ownedQty,
    required CompanionDefinition companion,
    required EquipmentBonusSummary bonuses,
    required String packRoot,
  }) {
    final isFav = companion.favoriteSnacks.contains(snack.rewardId);
    final bondGain = bonuses.computeSnackBondGain(isFavorite: isFav);
    final canFeed = ownedQty > 0 && !_isMutating;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isFav
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          PackArtworkView(
            mediaRef: snack.visual,
            fallbackKey: snack.rewardId,
            packRootPath: packRoot,
            packLocation: _locationFor(snack.rewardId),
            width: 54,
            height: 54,
            borderRadius: 14,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        snack.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                    ),
                    if (isFav) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.coralSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '最爱',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: StudyBuddyColors.coralDeep,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '背包 ×$ownedQty · 喂食亲密度 +$bondGain',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TactileGameButton(
            key: ValueKey<String>('treehouse_feed_${snack.rewardId}'),
            onPressed: canFeed
                ? () => _handleFeedSnack(
                      snack: snack,
                      companion: companion,
                      packRoot: packRoot,
                    )
                : null,
            backgroundColor: StudyBuddyColors.forestEmerald,
            shadowColor: StudyBuddyColors.forestDeep,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(ownedQty > 0 ? '喂食' : '暂无'),
          ),
        ],
      ),
    );
  }

  Widget _buildCompanionSwitchCard({
    required CompanionDefinition candidate,
    required AppGameState gameState,
    required String packRoot,
  }) {
    final isActive =
        gameState.profile?.activeCompanionId == candidate.companionId;
    final ownedState = gameState.companionsById[candidate.companionId];
    final canSelect = !isActive &&
        (ownedState != null || candidate.starterAvailable) &&
        !_isMutating;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isActive
            ? StudyBuddyColors.forestSoft
            : StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isActive
              ? StudyBuddyColors.forestEmerald
              : StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          CompanionIllustration(
            companionId: candidate.companionId,
            expression:
                isActive ? CompanionExpression.happy : CompanionExpression.idle,
            evolutionStage: ownedState?.evolutionStage ?? 1,
            equippedPetGearId: ownedState?.equippedPetGearId,
            size: 56,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${candidate.species}${candidate.name}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
                Text(
                  candidate.petSkill != null
                      ? '技能：${candidate.petSkill!.name}'
                      : candidate.personality,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.forestDeep,
                  ),
                ),
                if (ownedState != null)
                  Text(
                    '阶段 ${ownedState.evolutionStage} · 亲密度 ${ownedState.bondPoints}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TactileGameButton(
            key: ValueKey<String>(
              'treehouse_switch_companion_${candidate.companionId}',
            ),
            onPressed: canSelect
                ? () => _handleSwitchCompanion(
                      target: candidate,
                      packRoot: packRoot,
                    )
                : null,
            backgroundColor: isActive
                ? StudyBuddyColors.forestLeaf
                : StudyBuddyColors.skyDeep,
            shadowColor: isActive
                ? StudyBuddyColors.forestDeep
                : const Color(0xFF216D9E),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              isActive
                  ? '陪伴中'
                  : (ownedState != null ? '切换陪伴' : '免费领养'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEquipmentTab({
    required AppGameState gameState,
    required CompanionDefinition companion,
  }) {
    final packRoot = gameState.pack.packRoot;
    final bonuses = gameState.effectiveBonuses;
    final bonusBadges = _formatActiveBonusLabels(bonuses);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Pinned real-time learning helper bonus summary
        Container(
          key: const ValueKey<String>('treehouse_bonus_summary_card'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: StudyBuddyColors.starlightSoft.withAlpha(150),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 19,
                  ),
                  SizedBox(width: 6),
                  Text(
                    '当前学习助力总览',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (bonusBadges.isEmpty)
                const Text(
                  '暂未激活额外助力，穿戴装备即可获得温和学习小帮手（零装备也能轻松拿 3 星哦）！',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final label in bonusBadges)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.warmPaper,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: StudyBuddyColors.forestLeaf,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: StudyBuddyColors.forestDeep,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey<String>('treehouse_equipment_tab_list'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 5 Equipment Slots + Outfit Slot
                for (final descriptor in _kEquipSlotDescriptors) ...<Widget>[
                  _buildEquipmentSlotCard(
                    descriptor: descriptor,
                    gameState: gameState,
                    companion: companion,
                    packRoot: packRoot,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEquipmentSlotCard({
    required _SlotDescriptor descriptor,
    required AppGameState gameState,
    required CompanionDefinition companion,
    required String packRoot,
  }) {
    final isPetGear = descriptor.slot == EquipmentBonusCalculator.kPetGearSlot;
    final equippedRewardId = isPetGear
        ? gameState.activePetGearId
        : gameState.equippedHeroBySlot[descriptor.slot];
    final equippedReward = equippedRewardId == null
        ? null
        : gameState.pack.rewardsById[equippedRewardId];

    final ownedCandidates = gameState.pack.rewards.where((reward) {
      final inv = gameState.inventoryByRewardId[reward.rewardId];
      if (inv == null || inv.quantity <= 0) {
        return false;
      }
      if (descriptor.slot == 'outfit') {
        return reward.category == 'outfit';
      }
      return reward.category == 'equipment' &&
          reward.equipmentConfig?.slot == descriptor.slot;
    }).toList();

    return Container(
      key: ValueKey<String>('treehouse_slot_card_${descriptor.slot}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: equippedReward != null
              ? StudyBuddyColors.forestLeaf
              : StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                descriptor.icon,
                size: 20,
                color: StudyBuddyColors.forestEmerald,
              ),
              const SizedBox(width: 6),
              Text(
                descriptor.label,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  equippedReward != null
                      ? '已穿戴：${equippedReward.name}'
                      : '未穿戴',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: equippedReward != null
                        ? StudyBuddyColors.forestDeep
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
              ),
              if (equippedReward != null)
                TactileGameButton(
                  key: ValueKey<String>('treehouse_unequip_${descriptor.slot}'),
                  onPressed: _isMutating
                      ? null
                      : () => _handleUnequipSlot(
                            slot: descriptor.slot,
                            slotLabel: descriptor.label,
                            packRoot: packRoot,
                          ),
                  backgroundColor: StudyBuddyColors.softParchment,
                  shadowColor: StudyBuddyColors.warmSand,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: const Text('卸下', style: TextStyle(fontSize: 13.5)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (ownedCandidates.isEmpty)
            Text(
              descriptor.emptyHint,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StudyBuddyColors.inkSecondary,
              ),
            )
          else
            for (final reward in ownedCandidates) ...<Widget>[
              _buildEquipItemOptionRow(
                reward: reward,
                inv: gameState.inventoryByRewardId[reward.rewardId]!,
                slot: descriptor.slot,
                isEquipped: equippedRewardId == reward.rewardId,
                companion: companion,
                packRoot: packRoot,
              ),
              const SizedBox(height: 6),
            ],
        ],
      ),
    );
  }

  Widget _buildEquipItemOptionRow({
    required RewardItem reward,
    required InventoryItemRecord inv,
    required String slot,
    required bool isEquipped,
    required CompanionDefinition companion,
    required String packRoot,
  }) {
    final previewBonuses = ref
        .read(equipmentBonusCalculatorProvider)
        .computeItemPreview(reward: reward, upgradeLevel: inv.upgradeLevel);
    final statLabels = _formatActiveBonusLabels(previewBonuses);

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isEquipped
              ? StudyBuddyColors.forestEmerald
              : StudyBuddyColors.outlineWarm,
          width: 1.5,
        ),
      ),
      child: Row(
        children: <Widget>[
          PackArtworkView(
            mediaRef: reward.visual,
            fallbackKey: reward.rewardId,
            packRootPath: packRoot,
            packLocation: _locationFor(reward.rewardId),
            width: 48,
            height: 48,
            borderRadius: 12,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  reward.category == 'equipment'
                      ? '${reward.name} · Lv.${inv.upgradeLevel}'
                      : reward.name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
                Text(
                  statLabels.isNotEmpty
                      ? statLabels.join(' · ')
                      : reward.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.forestEmerald,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TactileGameButton(
            key: ValueKey<String>('treehouse_equip_${reward.rewardId}'),
            onPressed: isEquipped || _isMutating
                ? null
                : () => _handleEquipItem(
                      reward: reward,
                      slot: slot,
                      companion: companion,
                      packRoot: packRoot,
                    ),
            backgroundColor: isEquipped
                ? StudyBuddyColors.forestLeaf
                : StudyBuddyColors.forestEmerald,
            shadowColor: StudyBuddyColors.forestDeep,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(isEquipped ? '已穿戴' : '穿戴'),
          ),
        ],
      ),
    );
  }

  Widget _buildDecorTab({
    required AppGameState gameState,
    required CompanionDefinition companion,
  }) {
    final packRoot = gameState.pack.packRoot;
    return SingleChildScrollView(
      key: const ValueKey<String>('treehouse_decor_tab_list'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              '把收集到的树屋摆件放到 4 个温馨角落，左侧树屋画布会实时亮起来哦！',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: StudyBuddyColors.inkSecondary,
              ),
            ),
          ),
          for (final descriptor in _kDecorSlotDescriptors) ...<Widget>[
            _buildDecorSlotCard(
              descriptor: descriptor,
              gameState: gameState,
              companion: companion,
              packRoot: packRoot,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildDecorSlotCard({
    required _SlotDescriptor descriptor,
    required AppGameState gameState,
    required CompanionDefinition companion,
    required String packRoot,
  }) {
    final placedRewardId = gameState.equippedTreehouseBySlot[descriptor.slot];
    final placedReward = placedRewardId == null
        ? null
        : gameState.pack.rewardsById[placedRewardId];
    final ownedDecors = gameState.pack.rewards.where((reward) {
      final inv = gameState.inventoryByRewardId[reward.rewardId];
      return inv != null &&
          inv.quantity > 0 &&
          reward.category == 'room_decor' &&
          reward.treehouseSlot == descriptor.slot;
    }).toList();

    return Container(
      key: ValueKey<String>('treehouse_decor_slot_${descriptor.slot}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: placedReward != null
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                descriptor.icon,
                size: 20,
                color: StudyBuddyColors.barkBrown,
              ),
              const SizedBox(width: 6),
              Text(
                descriptor.label,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  placedReward != null
                      ? '已摆放：${placedReward.name}'
                      : '暂未摆放',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: placedReward != null
                        ? StudyBuddyColors.forestDeep
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
              ),
              if (placedReward != null)
                TactileGameButton(
                  key: ValueKey<String>(
                    'treehouse_decor_unequip_${descriptor.slot}',
                  ),
                  onPressed: _isMutating
                      ? null
                      : () => _handleUnequipSlot(
                            slot: descriptor.slot,
                            slotLabel: descriptor.label,
                            packRoot: packRoot,
                          ),
                  backgroundColor: StudyBuddyColors.softParchment,
                  shadowColor: StudyBuddyColors.warmSand,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: const Text('收起', style: TextStyle(fontSize: 13.5)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (ownedDecors.isEmpty)
            Text(
              descriptor.emptyHint,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StudyBuddyColors.inkSecondary,
              ),
            )
          else
            for (final decor in ownedDecors) ...<Widget>[
              Builder(
                builder: (context) {
                  final isPlaced = placedRewardId == decor.rewardId;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: StudyBuddyColors.warmPaper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isPlaced
                            ? StudyBuddyColors.starlightGold
                            : StudyBuddyColors.outlineWarm,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        PackArtworkView(
                          mediaRef: decor.visual,
                          fallbackKey: decor.rewardId,
                          packRootPath: packRoot,
                          packLocation: _locationFor(decor.rewardId),
                          width: 48,
                          height: 48,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                decor.name,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                  color: StudyBuddyColors.inkPrimary,
                                ),
                              ),
                              Text(
                                decor.description,
                                maxLines: 2,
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
                        const SizedBox(width: 8),
                        TactileGameButton(
                          key: ValueKey<String>(
                            'treehouse_decor_equip_${decor.rewardId}',
                          ),
                          onPressed: isPlaced || _isMutating
                              ? null
                              : () => _handleEquipItem(
                                    reward: decor,
                                    slot: descriptor.slot,
                                    companion: companion,
                                    packRoot: packRoot,
                                  ),
                          backgroundColor: isPlaced
                              ? StudyBuddyColors.forestLeaf
                              : StudyBuddyColors.starlightGold,
                          shadowColor: isPlaced
                              ? StudyBuddyColors.forestDeep
                              : StudyBuddyColors.starlightDeep,
                          foregroundColor: isPlaced
                              ? Colors.white
                              : StudyBuddyColors.inkPrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Text(isPlaced ? '已摆放' : '摆放'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildGalleryAndBadgesTab({
    required AppGameState gameState,
    required ChildProfile profile,
  }) {
    final packRoot = gameState.pack.packRoot;
    final pages = gameState.collectedStorybookPages;
    final badges = gameState.pack.rewards
        .where((r) => r.category == 'badge')
        .toList();
    final unlockedBadgeCount = badges
        .where(
          (b) => (gameState.inventoryByRewardId[b.rewardId]?.quantity ?? 0) > 0,
        )
        .length;
    final clearedDungeons = gameState.dungeonProgressById.values
        .where((d) => d.clearCount > 0)
        .length;
    final streak = gameState.streakState;

    return SingleChildScrollView(
      key: const ValueKey<String>('treehouse_gallery_tab_list'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
        // 1. Collected Storybook Pages
        Row(
          key: const ValueKey<String>('treehouse_storybook_section'),
          children: <Widget>[
            const Icon(
              Icons.menu_book_rounded,
              color: StudyBuddyColors.forestEmerald,
              size: 22,
            ),
            const SizedBox(width: 6),
            const Text(
              '冒险故事绘本',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '共收藏 ${pages.length} 页',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (pages.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: StudyBuddyColors.creamCanvas,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
            ),
            child: const Text(
              '还没有收藏到故事绘本页哦！去小岛完成故事与冒险，绘本就会一页页亮起来！',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: StudyBuddyColors.inkSecondary,
              ),
            ),
          )
        else
          for (final page in pages) ...<Widget>[
            InkWell(
              key: ValueKey<String>(
                'treehouse_storybook_card_${page.pageId}',
              ),
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openStorybookPageDialog(page, packRoot),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.creamCanvas,
                  borderRadius: BorderRadius.circular(18),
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
                      packLocation: _locationFor(page.pageId),
                      width: 82,
                      height: 66,
                      borderRadius: 12,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            page.title,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            page.summaryText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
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
                      onPressed: () =>
                          _playVoice(page.voiceScript, packRoot, page.pageId, manual: true),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

        const SizedBox(height: 8),
        // 2. Badge Wall (all pack badges with lit / locked states)
        Row(
          key: const ValueKey<String>('treehouse_badges_section'),
          children: <Widget>[
            const Icon(
              Icons.workspace_premium_rounded,
              color: StudyBuddyColors.starlightDeep,
              size: 22,
            ),
            const SizedBox(width: 6),
            const Text(
              '星光徽章墙',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '已点亮 $unlockedBadgeCount / ${badges.length}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.starlightDeep,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final badge in badges)
              _buildBadgeTile(
                badge: badge,
                isUnlocked:
                    (gameState.inventoryByRewardId[badge.rewardId]?.quantity ??
                            0) >
                        0,
                packRoot: packRoot,
              ),
          ],
        ),

        const SizedBox(height: 14),
        // 3. Adventure Growth Timeline
        Container(
          key: const ValueKey<String>('treehouse_timeline_section'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.creamCanvas,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(
                    Icons.timeline_rounded,
                    color: StudyBuddyColors.skyDeep,
                    size: 20,
                  ),
                  SizedBox(width: 6),
                  Text(
                    '冒险成长时间轴',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildTimelineItem(
                icon: Icons.emoji_events_rounded,
                color: StudyBuddyColors.forestEmerald,
                text:
                    '当前称号：${gameState.currentGrowthStage?.title ?? '见习小芽'} · Lv.${profile.level}',
              ),
              _buildTimelineItem(
                icon: Icons.flag_rounded,
                color: StudyBuddyColors.skyDeep,
                text:
                    '已通关 $clearedDungeons 个景点 · 已收藏 ${pages.length} 页故事绘本 · 点亮 $unlockedBadgeCount 枚徽章',
              ),
              _buildTimelineItem(
                icon: Icons.local_fire_department_rounded,
                color: StudyBuddyColors.warmCoral,
                text:
                    '学习打卡：当前连续 ${streak?.currentStreak ?? 0} 天 · 最长纪录 ${streak?.longestStreak ?? 0} 天',
              ),
            ],
          ),
        ),
        ],
      ),
    );
  }

  Widget _buildBadgeTile({
    required RewardItem badge,
    required bool isUnlocked,
    required String packRoot,
  }) {
    return Container(
      key: ValueKey<String>('treehouse_badge_${badge.rewardId}'),
      width: 224,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isUnlocked
            ? StudyBuddyColors.starlightSoft
            : StudyBuddyColors.softParchment,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUnlocked
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          Opacity(
            opacity: isUnlocked ? 1.0 : 0.45,
            child: PackArtworkView(
              mediaRef: badge.visual,
              fallbackKey: badge.rewardId,
              packRootPath: packRoot,
              packLocation: _locationFor(badge.rewardId),
              width: 44,
              height: 44,
              borderRadius: 12,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  badge.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: isUnlocked
                        ? StudyBuddyColors.inkPrimary
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
                Text(
                  isUnlocked ? '已点亮 ★' : '未解锁：${badge.description}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isUnlocked
                        ? StudyBuddyColors.forestDeep
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _formatActiveBonusLabels(EquipmentBonusSummary bonuses) {
    final labels = <String>[];
    if (bonuses.freeL1Hint > 0) {
      labels.add('免费 L1 提示 ×${bonuses.freeL1Hint}');
    }
    if (bonuses.bossShieldPlusOne > 0) {
      labels.add('Boss 护盾 +${bonuses.bossShieldPlusOne}');
    }
    if (bonuses.mistakeXpBoost > 0) {
      labels.add('错题经验 +${(bonuses.mistakeXpBoost * 100).round()}%');
    }
    if (bonuses.stardustBonus > 0) {
      labels.add('星尘加成 +${(bonuses.stardustBonus * 100).round()}%');
    }
    if (bonuses.companionBondBoost > 0) {
      labels.add('亲密度 +${(bonuses.companionBondBoost * 100).round()}%');
    }
    if (bonuses.comboSparkleVisual > 0) {
      labels.add('连击星光 Lv.${bonuses.comboSparkleVisual}');
    }
    if (bonuses.materialDropBoost) {
      labels.add('材料掉落 +1');
    }
    if (bonuses.slowVoiceEcho) {
      labels.add('慢速语音回声');
    }
    return labels;
  }
}
