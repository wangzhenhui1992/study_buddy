import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/economy/economy.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

enum _ForgeTabMode {
  craft(
    recipeType: 'craft',
    label: '锻造装备',
    actionLabel: '开始敲锤锻造',
    icon: Icons.auto_fix_high_rounded,
  ),
  upgrade(
    recipeType: 'upgrade',
    label: '装备升星',
    actionLabel: '开始敲锤升星',
    icon: Icons.upgrade_rounded,
  ),
  synthesize(
    recipeType: 'synthesize',
    label: '材料合成',
    actionLabel: '开始敲锤合成',
    icon: Icons.join_inner_rounded,
  );

  const _ForgeTabMode({
    required this.recipeType,
    required this.label,
    required this.actionLabel,
    required this.icon,
  });

  final String recipeType;
  final String label;
  final String actionLabel;
  final IconData icon;
}

/// Dingdang Bear's 100%-Guaranteed-Success Starlight Forge (`/forge`).
///
/// Data-driven workshop reading `pack.forge` and validating every recipe via
/// [ForgeEngine] (zero failure rate, zero equipment breaking):
/// - Left column: Dingdang Bear illustration, slow voice greeting button,
///   explicit `100% 必定成功 · 绝不失败碎装备！` banner, and dynamic
///   `craft_material` backpack strip.
/// - Right column: `craft` / `upgrade` / `synthesize` tabs (`>= 56dp`),
///   ingredient & stardust chips, interactive `hammer_taps` forging ritual
///   dialog (`>= 72dp` hammer button), and 100% celebration card with quick
///   treehouse equip/place shortcut.
class StarlightForgeScreen extends ConsumerStatefulWidget {
  const StarlightForgeScreen({
    super.key,
    this.onBackToIsland,
    this.onGoToTreehouse,
    this.onGoToIslandForMaterials,
  });

  final VoidCallback? onBackToIsland;
  final VoidCallback? onGoToTreehouse;
  final VoidCallback? onGoToIslandForMaterials;

  @override
  ConsumerState<StarlightForgeScreen> createState() =>
      _StarlightForgeScreenState();
}

class _StarlightForgeScreenState extends ConsumerState<StarlightForgeScreen> {
  _ForgeTabMode _activeTab = _ForgeTabMode.craft;
  CompanionExpression _bearExpression = CompanionExpression.happy;
  bool _isHammeringPreview = false;
  bool _isSubmitting = false;
  int _burstNonce = 0;
  String? _speechOverride;
  String? _feedbackError;

  void _navigateTo(
    BuildContext context,
    String route,
    VoidCallback? callbackOverride,
  ) {
    if (callbackOverride != null) {
      callbackOverride();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _playVoice(VoiceScript script, String packRoot) {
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

  Future<void> _openHammerRitual({
    required ForgeConfig forge,
    required ForgeEvaluation evaluation,
    required String packRoot,
  }) async {
    if (_isSubmitting || !evaluation.canExecute) {
      return;
    }

    setState(() {
      _isHammeringPreview = true;
      _bearExpression = CompanionExpression.happy;
      _feedbackError = null;
    });

    ForgeExecutionResult? completedResult;

    try {
      completedResult = await showDialog<ForgeExecutionResult>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return _ForgeHammerRitualDialog(
            forge: forge,
            evaluation: evaluation,
            packRoot: packRoot,
            onHammerTap: () => _playSfx(SfxCue.stageAdvance, packRoot),
            onExecuteForge: () async {
              if (_isSubmitting) {
                return null;
              }
              if (mounted) {
                setState(() {
                  _isSubmitting = true;
                });
              }
              try {
                return await ref
                    .read(gameSessionControllerProvider.notifier)
                    .executeForgeRecipe(evaluation.recipe.recipeId);
              } finally {
                if (mounted) {
                  setState(() {
                    _isSubmitting = false;
                  });
                }
              }
            },
          );
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _feedbackError = '敲锤锻造时遇到一点小状况，你的材料和星尘都完好无损，请再试一次吧！';
        });
        _playSfx(SfxCue.gentleRetry, packRoot);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isHammeringPreview = false;
        });
      }
    }

    if (!mounted || completedResult == null) {
      return;
    }

    if (!completedResult.succeeded) {
      setState(() {
        _feedbackError = completedResult!.evaluation.friendlyMessage;
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
      return;
    }

    final outputReward = evaluation.outputReward;
    final outputName = outputReward?.name ?? evaluation.recipe.name;
    final targetLv = evaluation.targetUpgradeLevel;

    setState(() {
      _bearExpression = CompanionExpression.celebrate;
      _burstNonce += 1;
      _feedbackError = null;
      _speechOverride = targetLv != null
          ? '叮当大成功！「$outputName」已经 100% 闪亮升到 Lv.$targetLv 啦！'
          : '叮当大成功！「$outputName」闪亮出炉啦！';
    });

    _playSfx(SfxCue.victory, packRoot);

    await _showSuccessCelebrationDialog(
      evaluation: evaluation,
      packRoot: packRoot,
    );
  }

  Future<void> _showSuccessCelebrationDialog({
    required ForgeEvaluation evaluation,
    required String packRoot,
  }) async {
    final outputReward = evaluation.outputReward;
    final outputName = outputReward?.name ?? evaluation.recipe.name;
    final outputCategory = outputReward?.category ?? '';
    final canGoTreehouse = outputCategory == 'equipment' ||
        outputCategory == 'room_decor' ||
        outputCategory == 'outfit';
    final targetLevel = evaluation.targetUpgradeLevel;
    final bonusLabels = _describeEquipmentBonuses(outputReward);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: const ValueKey<String>('forge_success_dialog'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 490),
            child: Stack(
              children: <Widget>[
                Padding(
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
                                Icons.verified_rounded,
                                color: StudyBuddyColors.starlightDeep,
                                size: 20,
                              ),
                              SizedBox(width: 6),
                              Text(
                                '100% 锻造成功 · 闪亮出炉！',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                  color: StudyBuddyColors.inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const DingdangBearIllustration(
                              size: 98,
                              expression: CompanionExpression.celebrate,
                            ),
                            const SizedBox(width: 14),
                            _RewardIconBadge(
                              reward: outputReward,
                              fallbackKey: evaluation.recipe.output.rewardId,
                              packRoot: packRoot,
                              size: 82,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          targetLevel != null
                              ? '$outputName · Lv.$targetLevel'
                              : evaluation.recipe.output.quantity > 1
                                  ? '$outputName ×${evaluation.recipe.output.quantity}'
                                  : outputName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: StudyBuddyColors.forestDeep,
                          ),
                        ),
                        if (outputReward != null) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            outputReward.description,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: StudyBuddyColors.inkSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                        if (bonusLabels.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: <Widget>[
                              for (final label in bonusLabels)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: StudyBuddyColors.forestSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: StudyBuddyColors.forestLeaf,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: StudyBuddyColors.forestDeep,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            if (canGoTreehouse)
                              TactileGameButton(
                                key: const ValueKey<String>(
                                  'forge_go_treehouse_btn',
                                ),
                                onPressed: () {
                                  Navigator.of(dialogContext).pop();
                                  _navigateTo(
                                    context,
                                    AppRoutes.treehouse,
                                    widget.onGoToTreehouse,
                                  );
                                },
                                backgroundColor: StudyBuddyColors.starlightGold,
                                shadowColor: StudyBuddyColors.starlightDeep,
                                foregroundColor: StudyBuddyColors.inkPrimary,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(Icons.cabin_rounded, size: 22),
                                    const SizedBox(width: 6),
                                    Text(
                                      outputCategory == 'room_decor'
                                          ? '去树屋摆放'
                                          : '去树屋穿戴',
                                    ),
                                  ],
                                ),
                              ),
                            TactileGameButton(
                              key: const ValueKey<String>(
                                'forge_success_close_btn',
                              ),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              backgroundColor: StudyBuddyColors.forestEmerald,
                              shadowColor: StudyBuddyColors.forestDeep,
                              child: const Text('继续逛工坊'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: StarlightBurstOverlay(
                    burstNonce: _burstNonce,
                    includeHearts: false,
                  ),
                ),
              ],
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
        body: Center(child: Text('叮当熊正在点燃星光炉火……')),
      );
    }

    final forge = gameState.pack.forge;
    if (forge == null) {
      return _buildMissingForgeScaffold(context);
    }

    List<ForgeEvaluation> allEvaluations;
    String? safetyErrorMessage;
    try {
      allEvaluations = ref.read(forgeEngineProvider).evaluateAll(
            forge: forge,
            profile: profile,
            inventoryByRewardId: gameState.inventoryByRewardId,
            rewardsById: gameState.pack.rewardsById,
          );
    } on ForgeSafetyException catch (error) {
      allEvaluations = const <ForgeEvaluation>[];
      safetyErrorMessage = '儿童安全守卫已暂停不合规配方：${error.message}';
    }

    final filteredEvaluations = allEvaluations
        .where((e) => e.recipe.recipeType == _activeTab.recipeType)
        .toList();

    final countByType = <String, int>{
      for (final mode in _ForgeTabMode.values)
        mode.recipeType: allEvaluations
            .where((e) => e.recipe.recipeType == mode.recipeType)
            .length,
    };

    final craftMaterials = gameState.pack.rewards
        .where((r) => r.category == 'craft_material')
        .toList();

    return Scaffold(
      key: const ValueKey<String>('starlight_forge_screen'),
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
                    context: context,
                    profile: profile,
                    forge: forge,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  if (_feedbackError != null ||
                      safetyErrorMessage != null) ...<Widget>[
                    _buildGentleAlertBanner(
                      key: const ValueKey<String>('forge_error_banner'),
                      message: safetyErrorMessage ?? _feedbackError!,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                flex: 9,
                                child: _buildLeftWorkshopPanel(
                                  gameState: gameState,
                                  forge: forge,
                                  craftMaterials: craftMaterials,
                                  compact: compact,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 13,
                                child: _buildRightRecipesPanel(
                                  gameState: gameState,
                                  forge: forge,
                                  evaluations: filteredEvaluations,
                                  countByType: countByType,
                                  compact: compact,
                                ),
                              ),
                            ],
                          )
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _buildLeftWorkshopPanel(
                                  gameState: gameState,
                                  forge: forge,
                                  craftMaterials: craftMaterials,
                                  compact: true,
                                  isScrollEmbedded: true,
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 480,
                                  child: _buildRightRecipesPanel(
                                    gameState: gameState,
                                    forge: forge,
                                    evaluations: filteredEvaluations,
                                    countByType: countByType,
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

  Widget _buildMissingForgeScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: StudyBuddyColors.warmPaper,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: StudyBuddyColors.outlineWarm,
                width: 2.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const DingdangBearIllustration(size: 112),
                const SizedBox(height: 12),
                const Text(
                  '当前内容包还没有开启星光铁匠铺配方哦！',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                TactileGameButton(
                  onPressed: () => _navigateTo(
                    context,
                    AppRoutes.island,
                    widget.onBackToIsland,
                  ),
                  child: const Text('返回橡果森林岛'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required BuildContext context,
    required ChildProfile profile,
    required ForgeConfig forge,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('forge_back_island_btn'),
          onPressed: () => _navigateTo(
            context,
            AppRoutes.island,
            widget.onBackToIsland,
          ),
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
          Icons.hardware_rounded,
          color: StudyBuddyColors.barkBrown,
          size: 26,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '星光铁匠铺 · ${forge.npcName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 19 : 22,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          key: const ValueKey<String>('forge_level_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: StudyBuddyColors.forestSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: StudyBuddyColors.forestLeaf,
              width: 2,
            ),
          ),
          child: Text(
            'Lv.${profile.level}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.forestDeep,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          key: const ValueKey<String>('forge_stardust_badge'),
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
      ],
    );
  }

  Widget _buildLeftWorkshopPanel({
    required AppGameState gameState,
    required ForgeConfig forge,
    required List<RewardItem> craftMaterials,
    required bool compact,
    bool isScrollEmbedded = false,
  }) {
    final packRoot = gameState.pack.packRoot;
    final speechText = _speechOverride ?? forge.greetingVoice.text;

    final innerContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Guaranteed 100% Success child-safety banner
        Container(
          key: const ValueKey<String>('forge_guaranteed_banner'),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: StudyBuddyColors.forestSoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.forestEmerald,
              width: 2,
            ),
          ),
          child: const Row(
            children: <Widget>[
              Icon(
                Icons.verified_user_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '100% 必定成功 · 绝不失败碎装备！',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.forestDeep,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        // Cozy Forge Stage with Dingdang Bear & Starlight Burst
        Container(
          padding: EdgeInsets.all(compact ? 10 : 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFFFF4DF),
                Color(0xFFF6E7CE),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: StudyBuddyColors.barkSoft,
              width: 2,
            ),
          ),
          child: Stack(
            children: <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    key: const ValueKey<String>('forge_speech_bubble'),
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: compact ? 7 : 9,
                    ),
                    decoration: BoxDecoration(
                      color: StudyBuddyColors.warmPaper,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: StudyBuddyColors.starlightGold,
                        width: 2,
                      ),
                    ),
                    child: Text(
                      speechText,
                      maxLines: compact ? 3 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 13 : 14,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkPrimary,
                        height: 1.35,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      DingdangBearIllustration(
                        key: const ValueKey<String>('forge_dingdang_bear'),
                        size: compact ? 108 : 136,
                        isHammering: _isHammeringPreview,
                        expression: _bearExpression,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            VoiceSpeakerButton(
                              key: const ValueKey<String>(
                                'forge_greeting_voice_btn',
                              ),
                              label: '听叮当熊说',
                              size: StudyBuddyColors.minButtonHeight,
                              onPressed: () {
                                setState(() {
                                  _speechOverride = forge.greetingVoice.text;
                                });
                                _playVoice(forge.greetingVoice, packRoot);
                              },
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '每次敲满 ${forge.hammerTaps} 锤就出炉！',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: StudyBuddyColors.barkBrown,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned.fill(
                child: StarlightBurstOverlay(burstNonce: _burstNonce),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        // Dynamic Craft Materials Backpack Strip
        Container(
          key: const ValueKey<String>('forge_materials_bag'),
          padding: EdgeInsets.all(compact ? 10 : 12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.creamCanvas,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: StudyBuddyColors.outlineWarm,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(
                    Icons.inventory_2_rounded,
                    color: StudyBuddyColors.barkBrown,
                    size: 19,
                  ),
                  SizedBox(width: 6),
                  Text(
                    '我的锻造材料背包',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (craftMaterials.isEmpty)
                const Text(
                  '闯关冒险可以收集各种闪亮锻造材料哦！',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final mat in craftMaterials)
                      _buildMaterialBackpackChip(
                        material: mat,
                        ownedQty:
                            gameState.inventoryByRewardId[mat.rewardId]
                                    ?.quantity ??
                                0,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: isScrollEmbedded
          ? innerContent
          : SingleChildScrollView(child: innerContent),
    );
  }

  Widget _buildMaterialBackpackChip({
    required RewardItem material,
    required int ownedQty,
  }) {
    final hasAny = ownedQty > 0;
    return Container(
      key: ValueKey<String>('forge_material_chip_${material.rewardId}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: hasAny
            ? StudyBuddyColors.warmPaper
            : StudyBuddyColors.softParchment,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasAny
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: 1.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            _iconForReward(material),
            size: 18,
            color: hasAny
                ? StudyBuddyColors.barkBrown
                : StudyBuddyColors.inkSecondary,
          ),
          const SizedBox(width: 5),
          Text(
            '${material.name} ×$ownedQty',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: hasAny
                  ? StudyBuddyColors.inkPrimary
                  : StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightRecipesPanel({
    required AppGameState gameState,
    required ForgeConfig forge,
    required List<ForgeEvaluation> evaluations,
    required Map<String, int> countByType,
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
          // 3 Large Mode Tabs (>= 56dp)
          Row(
            children: <Widget>[
              for (var i = 0; i < _ForgeTabMode.values.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _buildModeTabButton(
                    mode: _ForgeTabMode.values[i],
                    count: countByType[_ForgeTabMode.values[i].recipeType] ?? 0,
                    compact: compact,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          Expanded(
            child: evaluations.isEmpty
                ? Center(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.creamCanvas,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: StudyBuddyColors.outlineWarm,
                          width: 2,
                        ),
                      ),
                      child: const Text(
                        '这个分类暂时还没有新配方，去看看其他分类吧！',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: StudyBuddyColors.inkSecondary,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    key: ValueKey<String>(
                      'forge_recipe_list_${_activeTab.recipeType}',
                    ),
                    itemCount: evaluations.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _buildRecipeCard(
                        gameState: gameState,
                        forge: forge,
                        evaluation: evaluations[index],
                        compact: compact,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTabButton({
    required _ForgeTabMode mode,
    required int count,
    required bool compact,
  }) {
    final isSelected = _activeTab == mode;
    return TactileGameButton(
      key: ValueKey<String>('forge_tab_${mode.recipeType}'),
      onPressed: () {
        setState(() {
          _activeTab = mode;
          _feedbackError = null;
        });
      },
      backgroundColor: isSelected
          ? StudyBuddyColors.forestEmerald
          : StudyBuddyColors.softParchment,
      shadowColor: isSelected
          ? StudyBuddyColors.forestDeep
          : StudyBuddyColors.warmSand,
      foregroundColor:
          isSelected ? Colors.white : StudyBuddyColors.inkPrimary,
      minHeight: StudyBuddyColors.minButtonHeight,
      borderRadius: 18,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: 8,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(mode.icon, size: 20),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '${mode.label} ($count)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 13.5 : 14.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipeCard({
    required AppGameState gameState,
    required ForgeConfig forge,
    required ForgeEvaluation evaluation,
    required bool compact,
  }) {
    final recipe = evaluation.recipe;
    final outputReward = evaluation.outputReward;
    final packRoot = gameState.pack.packRoot;
    final canForge = evaluation.canExecute && !_isSubmitting;
    final isShortOnResources =
        evaluation.blockReason == ForgeBlockReason.insufficientMaterials ||
            evaluation.blockReason == ForgeBlockReason.insufficientStardust;
    final bonusLabels = _describeEquipmentBonuses(outputReward);

    return Container(
      key: ValueKey<String>('forge_recipe_card_${recipe.recipeId}'),
      padding: EdgeInsets.all(compact ? 11 : 14),
      decoration: BoxDecoration(
        color: evaluation.canExecute
            ? StudyBuddyColors.creamCanvas
            : StudyBuddyColors.softParchment.withAlpha(155),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: evaluation.canExecute
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: evaluation.canExecute ? 2.4 : 2.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _RewardIconBadge(
                reward: outputReward,
                fallbackKey: recipe.output.rewardId,
                packRoot: packRoot,
                size: compact ? 58 : 64,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          recipe.name,
                          style: TextStyle(
                            fontSize: compact ? 16 : 17.5,
                            fontWeight: FontWeight.w900,
                            color: StudyBuddyColors.inkPrimary,
                          ),
                        ),
                        if (evaluation.targetUpgradeLevel != null)
                          _buildMiniTag(
                            label: evaluation.currentUpgradeLevel != null
                                ? 'Lv.${evaluation.currentUpgradeLevel} → Lv.${evaluation.targetUpgradeLevel}'
                                : '目标 Lv.${evaluation.targetUpgradeLevel}',
                            bg: StudyBuddyColors.lavenderTint,
                            border: StudyBuddyColors.lavenderSoft,
                            fg: StudyBuddyColors.lavenderDeep,
                          ),
                        if (recipe.recipeType == 'synthesize')
                          _buildMiniTag(
                            label: '产出 ×${recipe.output.quantity}',
                            bg: StudyBuddyColors.skySoft,
                            border: StudyBuddyColors.skyBlue,
                            fg: StudyBuddyColors.skyDeep,
                          ),
                        if (recipe.unlockLevel != null &&
                            recipe.unlockLevel! > 1)
                          _buildMiniTag(
                            label: 'Lv.${recipe.unlockLevel} 解锁',
                            bg: StudyBuddyColors.starlightSoft,
                            border: StudyBuddyColors.starlightGold,
                            fg: StudyBuddyColors.inkPrimary,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      recipe.description,
                      style: TextStyle(
                        fontSize: compact ? 13 : 14,
                        fontWeight: FontWeight.w600,
                        color: StudyBuddyColors.inkSecondary,
                        height: 1.35,
                      ),
                    ),
                    if (bonusLabels.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          for (final label in bonusLabels)
                            _buildMiniTag(
                              label: label,
                              bg: StudyBuddyColors.forestSoft,
                              border: StudyBuddyColors.forestLeaf,
                              fg: StudyBuddyColors.forestDeep,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Required Ingredients + StarDust cost chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final ing in evaluation.ingredientStatuses)
                _buildRequirementChip(
                  icon: _iconForReward(gameState.pack.rewardsById[ing.rewardId]),
                  label:
                      '${gameState.pack.rewardsById[ing.rewardId]?.name ?? ing.rewardId} ${ing.ownedQty}/${ing.requiredQty}',
                  satisfied: ing.isSatisfied,
                ),
              _buildRequirementChip(
                icon: Icons.auto_awesome_rounded,
                label: '星尘 ${gameState.profile!.stardust}/${recipe.stardustCost}',
                satisfied: evaluation.stardustShortfall == 0,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Footer: friendly status + >= 56dp action button
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      evaluation.canExecute
                          ? '100% 成功 · 敲 ${forge.hammerTaps} 锤即可出炉！'
                          : evaluation.friendlyMessage,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: evaluation.canExecute
                            ? StudyBuddyColors.forestDeep
                            : StudyBuddyColors.gentleRetryText,
                      ),
                    ),
                    if (isShortOnResources) ...<Widget>[
                      const SizedBox(height: 3),
                      const Text(
                        '去冒险收集材料与学习星尘就能打造啦！',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: StudyBuddyColors.inkSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (isShortOnResources) ...<Widget>[
                TactileGameButton(
                  key: ValueKey<String>(
                    'forge_collect_btn_${recipe.recipeId}',
                  ),
                  onPressed: () => _navigateTo(
                    context,
                    AppRoutes.island,
                    widget.onGoToIslandForMaterials ?? widget.onBackToIsland,
                  ),
                  backgroundColor: StudyBuddyColors.skySoft,
                  shadowColor: StudyBuddyColors.skyBlue,
                  foregroundColor: StudyBuddyColors.skyDeep,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: const Text(
                    '去冒险收集',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              TactileGameButton(
                key: ValueKey<String>('forge_start_btn_${recipe.recipeId}'),
                onPressed: canForge
                    ? () => _openHammerRitual(
                          forge: forge,
                          evaluation: evaluation,
                          packRoot: packRoot,
                        )
                    : null,
                backgroundColor: StudyBuddyColors.starlightGold,
                shadowColor: StudyBuddyColors.starlightDeep,
                foregroundColor: StudyBuddyColors.inkPrimary,
                minHeight: StudyBuddyColors.minButtonHeight,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      evaluation.canExecute
                          ? Icons.hardware_rounded
                          : Icons.lock_clock_rounded,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      evaluation.canExecute
                          ? _activeTab.actionLabel
                          : _blockedButtonLabel(evaluation.blockReason),
                      style: const TextStyle(fontSize: 14.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _blockedButtonLabel(ForgeBlockReason reason) {
    switch (reason) {
      case ForgeBlockReason.alreadyOwned:
        return '已拥有';
      case ForgeBlockReason.targetNotOwned:
        return '需先打造';
      case ForgeBlockReason.alreadyMaxLevel:
        return '已满星';
      case ForgeBlockReason.alreadyAtOrAboveTargetLevel:
        return '已升星';
      case ForgeBlockReason.levelTooLow:
        return '等级未达';
      case ForgeBlockReason.insufficientMaterials:
        return '材料不足';
      case ForgeBlockReason.insufficientStardust:
        return '星尘不足';
      case ForgeBlockReason.unknownOutputReward:
      case ForgeBlockReason.invalidUpgradeTarget:
      case ForgeBlockReason.none:
        return '暂不可用';
    }
  }

  Widget _buildRequirementChip({
    required IconData icon,
    required String label,
    required bool satisfied,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: satisfied
            ? StudyBuddyColors.forestSoft
            : StudyBuddyColors.gentleRetryBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: satisfied
              ? StudyBuddyColors.forestLeaf
              : StudyBuddyColors.gentleRetryBorder,
          width: 1.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            satisfied ? Icons.check_circle_rounded : icon,
            size: 16,
            color: satisfied
                ? StudyBuddyColors.forestEmerald
                : StudyBuddyColors.gentleRetryText,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: satisfied
                  ? StudyBuddyColors.forestDeep
                  : StudyBuddyColors.gentleRetryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniTag({
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 1.4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildGentleAlertBanner({
    required Key key,
    required String message,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
              message,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.gentleRetryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive `hammer_taps` forging ritual dialog: child taps the large
/// `>= 72dp` starlight hammer button sequentially, creating gentle spark
/// bursts & xylophone SFX before atomically committing the recipe.
class _ForgeHammerRitualDialog extends StatefulWidget {
  const _ForgeHammerRitualDialog({
    required this.forge,
    required this.evaluation,
    required this.packRoot,
    required this.onHammerTap,
    required this.onExecuteForge,
  });

  final ForgeConfig forge;
  final ForgeEvaluation evaluation;
  final String packRoot;
  final VoidCallback onHammerTap;
  final Future<ForgeExecutionResult?> Function() onExecuteForge;

  @override
  State<_ForgeHammerRitualDialog> createState() =>
      _ForgeHammerRitualDialogState();
}

class _ForgeHammerRitualDialogState extends State<_ForgeHammerRitualDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _swingController;
  int _tapsCompleted = 0;
  int _sparkNonce = 0;
  bool _isCommitting = false;
  String? _commitError;

  int get _totalTaps =>
      widget.forge.hammerTaps < 1 ? ForgeEngine.kDefaultHammerTaps : widget.forge.hammerTaps;

  @override
  void initState() {
    super.initState();
    _swingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  @override
  void dispose() {
    _swingController.dispose();
    super.dispose();
  }

  Future<void> _handleTapHammer() async {
    if (_isCommitting) {
      return;
    }

    final nextTap = _tapsCompleted + 1;
    setState(() {
      _tapsCompleted = nextTap > _totalTaps ? _totalTaps : nextTap;
      _sparkNonce += 1;
      _commitError = null;
    });

    unawaited(_swingController.forward(from: 0));
    widget.onHammerTap();

    if (_tapsCompleted < _totalTaps) {
      return;
    }

    setState(() {
      _isCommitting = true;
    });
    try {
      final result = await widget.onExecuteForge();
      if (!mounted) {
        return;
      }
      if (result == null) {
        setState(() {
          _commitError = '铁匠铺正忙，请再轻点一次完成敲锤！';
          _tapsCompleted = _totalTaps - 1;
        });
        return;
      }
      Navigator.of(context).pop(result);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _commitError = '保存锻造结果时遇到一点小状况，你的材料和星尘零损失，请重试！';
        _tapsCompleted = _totalTaps - 1;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCommitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.evaluation.recipe;
    final remaining = (_totalTaps - _tapsCompleted).clamp(0, _totalTaps);

    return Dialog(
      key: const ValueKey<String>('forge_hammer_dialog'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(20),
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
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: StudyBuddyColors.starlightGold,
                      width: 2,
                    ),
                  ),
                  child: const Text(
                    '叮当敲锤仪式 · 100% 必定成功',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  recipe.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                // Animated Dingdang Bear + spark burst canvas
                SizedBox(
                  height: 150,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      AnimatedBuilder(
                        animation: _swingController,
                        builder: (context, child) {
                          final wave = math.sin(_swingController.value * math.pi);
                          return Transform.translate(
                            offset: Offset(0, -wave * 10),
                            child: Transform.scale(
                              scale: 1.0 + wave * 0.08,
                              child: DingdangBearIllustration(
                                size: 136,
                                isHammering:
                                    _swingController.isAnimating ||
                                        _tapsCompleted > 0,
                                expression: _tapsCompleted >= _totalTaps
                                    ? CompanionExpression.celebrate
                                    : CompanionExpression.happy,
                              ),
                            ),
                          );
                        },
                      ),
                      Positioned.fill(
                        child: StarlightBurstOverlay(burstNonce: _sparkNonce),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Tap beats row
                Row(
                  key: const ValueKey<String>('forge_hammer_progress_row'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (var i = 0; i < _totalTaps; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 12),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _tapsCompleted
                              ? StudyBuddyColors.starlightGold
                              : StudyBuddyColors.softParchment,
                          border: Border.all(
                            color: i < _tapsCompleted
                                ? StudyBuddyColors.starlightDeep
                                : StudyBuddyColors.outlineWarm,
                            width: 2.5,
                          ),
                        ),
                        child: Icon(
                          i < _tapsCompleted
                              ? Icons.auto_awesome_rounded
                              : Icons.hardware_rounded,
                          size: 22,
                          color: i < _tapsCompleted
                              ? StudyBuddyColors.inkPrimary
                              : StudyBuddyColors.inkSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  key: const ValueKey<String>('forge_hammer_progress_text'),
                  _isCommitting
                      ? '叮当熊正在注入星光……'
                      : remaining > 0
                          ? '已敲 $_tapsCompleted / $_totalTaps 锤 · 再点 $remaining 下星光小锤！'
                          : '敲满 $_totalTaps / $_totalTaps 锤！闪亮出炉中！',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.barkBrown,
                  ),
                ),
                if (_commitError != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _commitError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.gentleRetryText,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Big >= 72dp kid-safe hammer button!
                TactileGameButton(
                  key: const ValueKey<String>('forge_hammer_tap_btn'),
                  onPressed: _isCommitting ? null : _handleTapHammer,
                  backgroundColor: StudyBuddyColors.starlightGold,
                  shadowColor: StudyBuddyColors.starlightDeep,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  minHeight: 76,
                  minWidth: 240,
                  borderRadius: 24,
                  debounceDuration: const Duration(milliseconds: 100),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.hardware_rounded, size: 30),
                      const SizedBox(width: 10),
                      Text(
                        _isCommitting
                            ? '正在锻造中…'
                            : '叮当！敲一锤 ($_tapsCompleted/$_totalTaps)',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TactileGameButton(
                  key: const ValueKey<String>('forge_hammer_cancel_btn'),
                  onPressed: _isCommitting
                      ? null
                      : () => Navigator.of(context).pop(null),
                  backgroundColor: StudyBuddyColors.softParchment,
                  shadowColor: StudyBuddyColors.warmSand,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  child: const Text('先不敲了'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RewardIconBadge extends ConsumerWidget {
  const _RewardIconBadge({
    required this.reward,
    required this.fallbackKey,
    required this.packRoot,
    required this.size,
  });

  final RewardItem? reward;
  final String fallbackKey;
  final String packRoot;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (reward != null && reward!.visual.isReady)
            PackArtworkView(
              mediaRef: reward!.visual,
              fallbackKey: fallbackKey,
              packRootPath: packRoot,
              packLocation: ref.watch(
                gameSessionControllerProvider.select(
                  (state) => state.valueOrNull?.pack
                      .locationForReward(reward!.rewardId),
                ),
              ),
              width: size - 4,
              height: size - 4,
              borderRadius: 15,
            )
          else
            Container(
              width: size - 8,
              height: size - 8,
              decoration: BoxDecoration(
                color: _bgColorForReward(reward),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                _iconForReward(reward),
                size: size * 0.48,
                color: _fgColorForReward(reward),
              ),
            ),
        ],
      ),
    );
  }
}

IconData _iconForReward(RewardItem? reward) {
  if (reward == null) {
    return Icons.auto_awesome_rounded;
  }
  final slot = reward.equipmentConfig?.slot;
  if (slot == 'weapon_tool') return Icons.auto_fix_high_rounded;
  if (slot == 'cloak') return Icons.shield_rounded;
  if (slot == 'head') return Icons.auto_awesome_rounded;
  if (slot == 'backpack') return Icons.backpack_rounded;
  if (slot == 'pet_gear') return Icons.pets_rounded;

  switch (reward.category) {
    case 'craft_material':
      if (reward.rewardId.contains('ore')) {
        return Icons.diamond_rounded;
      }
      if (reward.rewardId.contains('oak')) {
        return Icons.forest_rounded;
      }
      return Icons.park_rounded;
    case 'room_decor':
      return Icons.chair_rounded;
    case 'outfit':
      return Icons.checkroom_rounded;
    case 'pet_snack':
      return Icons.cookie_rounded;
    default:
      return Icons.star_rounded;
  }
}

Color _bgColorForReward(RewardItem? reward) {
  switch (reward?.category) {
    case 'equipment':
      return StudyBuddyColors.starlightSoft;
    case 'craft_material':
      return StudyBuddyColors.softParchment;
    case 'room_decor':
      return StudyBuddyColors.forestSoft;
    case 'outfit':
      return StudyBuddyColors.lavenderTint;
    default:
      return StudyBuddyColors.skySoft;
  }
}

Color _fgColorForReward(RewardItem? reward) {
  switch (reward?.category) {
    case 'equipment':
      return StudyBuddyColors.starlightDeep;
    case 'craft_material':
      return StudyBuddyColors.barkBrown;
    case 'room_decor':
      return StudyBuddyColors.forestDeep;
    case 'outfit':
      return StudyBuddyColors.lavenderDeep;
    default:
      return StudyBuddyColors.skyDeep;
  }
}

List<String> _describeEquipmentBonuses(RewardItem? reward) {
  final config = reward?.equipmentConfig;
  if (config == null || config.statBonuses.isEmpty) {
    return const <String>[];
  }
  final labels = <String>[];
  for (final bonus in config.statBonuses) {
    switch (bonus.code) {
      case 'free_l1_hint':
        labels.add('免费 L1 方向提示 +${bonus.value.round()}');
        break;
      case 'boss_shield_plus_one':
        labels.add('Boss 安心护盾 +${bonus.value.round()}');
        break;
      case 'mistake_xp_boost':
        labels.add('错题经验 +${(bonus.value * 100).round()}%');
        break;
      case 'stardust_bonus':
        labels.add('通关星尘 +${(bonus.value * 100).round()}%');
        break;
      case 'companion_bond_boost':
        labels.add('伙伴亲密度 +${(bonus.value * 100).round()}%');
        break;
      case 'combo_sparkle_visual':
        labels.add('连击星星特效 Lv.${bonus.value.round()}');
        break;
      default:
        labels.add(bonus.code);
        break;
    }
  }
  return labels;
}
