import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/economy/economy.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/quests/quests.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

enum _ShopShelfTab {
  petSupplies(
    shelfKey: 'pet_supplies',
    shortLabel: '宠物零食',
    fullLabel: '宠物零食用品',
    icon: Icons.cookie_rounded,
  ),
  equipmentCosmetics(
    shelfKey: 'equipment_cosmetics',
    shortLabel: '装备装扮',
    fullLabel: '装备装扮',
    icon: Icons.auto_awesome_rounded,
  ),
  forgeBlueprints(
    shelfKey: 'forge_blueprints',
    shortLabel: '锻造材料',
    fullLabel: '锻造蓝图材料',
    icon: Icons.construction_rounded,
  ),
  treehouseDecor(
    shelfKey: 'treehouse_decor',
    shortLabel: '树屋摆件',
    fullLabel: '树屋摆件',
    icon: Icons.chair_rounded,
  );

  const _ShopShelfTab({
    required this.shelfKey,
    required this.shortLabel,
    required this.fullLabel,
    required this.icon,
  });

  final String shelfKey;
  final String shortLabel;
  final String fullLabel;
  final IconData icon;
}

/// Squirrel Ali's Pure-StarDust Starlight Adventure Shop (`/shop`).
///
/// Child-safety & anti-monetization design:
/// - Validates `shop.anti_monetization_declaration` and `currency == 'stardust'`
///   at runtime via [StarlightShopEngine].
/// - Displays an explicit `纯学习星尘兑换 · 零真钱 · 零盲盒 · 零广告` badge.
/// - Shows deterministic offline daily deals computed from local `YYYY-MM-DD`
///   (`discount <= 50%`, zero FOMO countdown timers).
/// - Provides 4 kid-safe (`>= 56dp`) shelf tabs (`pet_supplies`,
///   `equipment_cosmetics`, `forge_blueprints`, `treehouse_decor`), weekly stock
///   remaining indicators, gentle confirmation dialog, and atomic stardust
///   exchange protected by `try / catch / finally`.
class StarlightShopScreen extends ConsumerStatefulWidget {
  const StarlightShopScreen({
    super.key,
    this.onBackToIsland,
    this.onGoToTreehouse,
  });

  final VoidCallback? onBackToIsland;
  final VoidCallback? onGoToTreehouse;

  @override
  ConsumerState<StarlightShopScreen> createState() =>
      _StarlightShopScreenState();
}

class _StarlightShopScreenState extends ConsumerState<StarlightShopScreen> {
  _ShopShelfTab _activeShelf = _ShopShelfTab.petSupplies;
  CompanionExpression _aliExpression = CompanionExpression.happy;
  bool _isPurchasing = false;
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

  Future<void> _openPurchaseConfirmation({
    required ShopItemEvaluation evaluation,
    required ChildProfile profile,
    required String packRoot,
  }) async {
    if (_isPurchasing || !evaluation.canPurchase) {
      return;
    }

    final reward = evaluation.reward;
    final itemName = reward?.name ?? evaluation.item.rewardId;
    final qtySuffix =
        evaluation.item.quantity > 1 ? ' ×${evaluation.item.quantity}' : '';
    final remainingStardust = profile.stardust - evaluation.effectivePrice;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: const ValueKey<String>('shop_confirm_dialog'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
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
                        color: StudyBuddyColors.forestSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: StudyBuddyColors.forestLeaf,
                          width: 2,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.verified_rounded,
                            color: StudyBuddyColors.forestEmerald,
                            size: 19,
                          ),
                          SizedBox(width: 6),
                          Text(
                            '明码星尘换购确认',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.forestDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const SquirrelAliIllustration(
                          size: 88,
                          expression: CompanionExpression.happy,
                        ),
                        const SizedBox(width: 14),
                        _ShopRewardIcon(
                          reward: reward,
                          fallbackKey: evaluation.item.rewardId,
                          packRoot: packRoot,
                          size: 76,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '$itemName$qtySuffix',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    if (reward != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        reward.description,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: StudyBuddyColors.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.starlightSoft.withAlpha(150),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: StudyBuddyColors.starlightGold,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              const Icon(
                                Icons.auto_awesome_rounded,
                                color: StudyBuddyColors.starlightDeep,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              if (evaluation.isDailyDeal) ...<Widget>[
                                Text(
                                  '${evaluation.originalPrice}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: StudyBuddyColors.inkSecondary,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                '本次消耗 ${evaluation.effectivePrice} 星尘',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: StudyBuddyColors.inkPrimary,
                                ),
                              ),
                              if (evaluation.isDailyDeal) ...<Widget>[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: StudyBuddyColors.warmCoral,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '-${evaluation.discountPct}%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '换购后星尘余额：${profile.stardust} → $remainingStardust 星尘',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: StudyBuddyColors.barkBrown,
                            ),
                          ),
                          if (evaluation.remainingWeeklyStock != null &&
                              evaluation.item.stockLimitPerWeek != null) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              '本周可换余量：${evaluation.remainingWeeklyStock}/${evaluation.item.stockLimitPerWeek}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: StudyBuddyColors.inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        TactileGameButton(
                          key: const ValueKey<String>('shop_confirm_cancel_btn'),
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          backgroundColor: StudyBuddyColors.softParchment,
                          shadowColor: StudyBuddyColors.warmSand,
                          foregroundColor: StudyBuddyColors.inkPrimary,
                          minHeight: StudyBuddyColors.minButtonHeight,
                          child: const Text('先想想'),
                        ),
                        TactileGameButton(
                          key: const ValueKey<String>('shop_confirm_ok_btn'),
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                          backgroundColor: StudyBuddyColors.forestEmerald,
                          shadowColor: StudyBuddyColors.forestDeep,
                          minHeight: StudyBuddyColors.minButtonHeight,
                          child: const Text('确认星尘换购'),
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

    if (!mounted || confirmed != true) {
      return;
    }

    await _executePurchase(
      evaluation: evaluation,
      packRoot: packRoot,
    );
  }

  Future<void> _executePurchase({
    required ShopItemEvaluation evaluation,
    required String packRoot,
  }) async {
    if (_isPurchasing) {
      return;
    }

    setState(() {
      _isPurchasing = true;
      _feedbackError = null;
    });

    ShopPurchaseResult? result;
    try {
      result = await ref
          .read(gameSessionControllerProvider.notifier)
          .purchaseShopItem(evaluation.item.shopItemId);
    } catch (_) {
      if (mounted) {
        setState(() {
          _feedbackError = '换购保存时遇到一点小状况，你的星尘完好无损，请再试一次吧！';
        });
        _playSfx(SfxCue.gentleRetry, packRoot);
      }
      return;
    } finally {
      if (mounted) {
        setState(() {
          _isPurchasing = false;
        });
      }
    }

    if (!mounted) {
      return;
    }

    if (!result.succeeded) {
      setState(() {
        _feedbackError = result!.evaluation.friendlyMessage;
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
      return;
    }

    final reward = evaluation.reward;
    final itemName = reward?.name ?? evaluation.item.rewardId;
    final qtySuffix =
        evaluation.item.quantity > 1 ? ' ×${evaluation.item.quantity}' : '';

    setState(() {
      _aliExpression = CompanionExpression.celebrate;
      _burstNonce += 1;
      _feedbackError = null;
      _speechOverride = '换购成功！「$itemName$qtySuffix」已经放进你的冒险小背包啦！';
    });

    _playSfx(SfxCue.victory, packRoot);

    await _showPurchaseSuccessDialog(
      evaluation: evaluation,
      packRoot: packRoot,
    );
  }

  Future<void> _showPurchaseSuccessDialog({
    required ShopItemEvaluation evaluation,
    required String packRoot,
  }) async {
    final reward = evaluation.reward;
    final itemName = reward?.name ?? evaluation.item.rewardId;
    final qtySuffix =
        evaluation.item.quantity > 1 ? ' ×${evaluation.item.quantity}' : '';
    final cat = reward?.category ?? '';
    final showTreehouseShortcut =
        cat == 'pet_snack' || cat == 'equipment' || cat == 'room_decor';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: const ValueKey<String>('shop_purchase_success_dialog'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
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
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: StudyBuddyColors.starlightGold,
                              width: 2,
                            ),
                          ),
                          child: const Text(
                            '星尘换购成功！',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const SquirrelAliIllustration(
                              size: 92,
                              expression: CompanionExpression.celebrate,
                            ),
                            const SizedBox(width: 14),
                            _ShopRewardIcon(
                              reward: reward,
                              fallbackKey: evaluation.item.rewardId,
                              packRoot: packRoot,
                              size: 76,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '获得 $itemName$qtySuffix',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: StudyBuddyColors.forestDeep,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '本次消耗 ${evaluation.effectivePrice} 学习星尘，宝贝已安全放入背包！',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: StudyBuddyColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            if (showTreehouseShortcut)
                              TactileGameButton(
                                key: const ValueKey<String>(
                                  'shop_go_treehouse_btn',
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
                                child: Text(
                                  cat == 'pet_snack'
                                      ? '去树屋喂伙伴'
                                      : cat == 'room_decor'
                                          ? '去树屋摆放'
                                          : '去树屋穿戴',
                                ),
                              ),
                            TactileGameButton(
                              key: const ValueKey<String>(
                                'shop_success_close_btn',
                              ),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              backgroundColor: StudyBuddyColors.forestEmerald,
                              shadowColor: StudyBuddyColors.forestDeep,
                              child: const Text('继续逛商城'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: StarlightBurstOverlay(burstNonce: _burstNonce),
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
        body: Center(child: Text('松鼠阿栗正在整理星光货架……')),
      );
    }

    final shop = gameState.pack.shop;
    if (shop == null) {
      return _buildMissingShopScaffold(context);
    }

    final nowMs = ref.read(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final dateKey = LocalDateKeys.formatDateKey(localNow);
    final shopEngine = ref.read(starlightShopEngineProvider);
    final weeklyCounts = gameState.weeklyShopPurchaseCountByItemId;

    List<DailyShopDeal> dailyDeals;
    List<ShopItemEvaluation> allEvaluations;
    String? safetyErrorMessage;

    try {
      dailyDeals = shopEngine.computeDailyDeals(
        shop: shop,
        packId: gameState.pack.packId,
        dateKey: dateKey,
      );
      allEvaluations = shopEngine.evaluateCatalog(
        shop: shop,
        packId: gameState.pack.packId,
        dateKey: dateKey,
        profile: profile,
        inventoryByRewardId: gameState.inventoryByRewardId,
        rewardsById: gameState.pack.rewardsById,
        weeklyPurchasedCountByShopItemId: weeklyCounts,
      );
    } on ShopSafetyException catch (error) {
      dailyDeals = const <DailyShopDeal>[];
      allEvaluations = const <ShopItemEvaluation>[];
      safetyErrorMessage = '儿童安全守卫已拦截不合规商城配置：${error.message}';
    }

    final evaluationsById = <String, ShopItemEvaluation>{
      for (final eval in allEvaluations) eval.item.shopItemId: eval,
    };
    final shelfEvaluations = allEvaluations
        .where((eval) => eval.item.shelf == _activeShelf.shelfKey)
        .toList();

    return Scaffold(
      key: const ValueKey<String>('starlight_shop_screen'),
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
                    shop: shop,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  if (_feedbackError != null ||
                      safetyErrorMessage != null) ...<Widget>[
                    _buildGentleBanner(
                      key: const ValueKey<String>('shop_error_banner'),
                      message: safetyErrorMessage ?? _feedbackError!,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: safetyErrorMessage != null
                        ? Center(
                            child: Text(
                              safetyErrorMessage,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: StudyBuddyColors.gentleRetryText,
                              ),
                            ),
                          )
                        : isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Expanded(
                                    flex: 8,
                                    child: _buildLeftShopkeeperPanel(
                                      gameState: gameState,
                                      profile: profile,
                                      shop: shop,
                                      compact: compact,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 14,
                                    child: _buildRightMarketPanel(
                                      gameState: gameState,
                                      profile: profile,
                                      dateKey: dateKey,
                                      dailyDeals: dailyDeals,
                                      evaluationsById: evaluationsById,
                                      shelfEvaluations: shelfEvaluations,
                                      compact: compact,
                                    ),
                                  ),
                                ],
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _buildLeftShopkeeperPanel(
                                      gameState: gameState,
                                      profile: profile,
                                      shop: shop,
                                      compact: true,
                                      isScrollEmbedded: true,
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      height: 540,
                                      child: _buildRightMarketPanel(
                                        gameState: gameState,
                                        profile: profile,
                                        dateKey: dateKey,
                                        dailyDeals: dailyDeals,
                                        evaluationsById: evaluationsById,
                                        shelfEvaluations: shelfEvaluations,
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

  Widget _buildMissingShopScaffold(BuildContext context) {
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
                const SquirrelAliIllustration(size: 112),
                const SizedBox(height: 12),
                const Text(
                  '当前内容包还没有开启星光冒险商城货架哦！',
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
    required ShopConfig shop,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('shop_back_island_btn'),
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
          Icons.storefront_rounded,
          color: StudyBuddyColors.forestEmerald,
          size: 26,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '星光冒险商城 · ${shop.npcName}',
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
          key: const ValueKey<String>('shop_stardust_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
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
                size: 19,
              ),
              const SizedBox(width: 5),
              Text(
                '星尘 ${profile.stardust}',
                style: const TextStyle(
                  fontSize: 15,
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

  Widget _buildLeftShopkeeperPanel({
    required AppGameState gameState,
    required ChildProfile profile,
    required ShopConfig shop,
    required bool compact,
    bool isScrollEmbedded = false,
  }) {
    final packRoot = gameState.pack.packRoot;
    final speechText = _speechOverride ?? shop.greetingVoice.text;

    final innerContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Explicit child-safety anti-monetization declaration badge
        Container(
          key: const ValueKey<String>('shop_safety_declaration_badge'),
          padding: EdgeInsets.symmetric(
            horizontal: 11,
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
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.verified_user_rounded,
                    color: StudyBuddyColors.forestEmerald,
                    size: 20,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '纯学习星尘兑换 · 零真钱 · 零盲盒 · 零广告',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 3),
              Text(
                '明码标价，每一件宝贝都靠认真学习攒星尘换取！',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StudyBuddyColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        // Squirrel Ali cozy market stall stage
        Container(
          padding: EdgeInsets.all(compact ? 10 : 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFECF9EE),
                Color(0xFFFFF5E1),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: StudyBuddyColors.forestLeaf,
              width: 2,
            ),
          ),
          child: Stack(
            children: <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    key: const ValueKey<String>('shop_speech_bubble'),
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 11,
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
                  SquirrelAliIllustration(
                    key: const ValueKey<String>('shop_squirrel_ali'),
                    size: compact ? 116 : 144,
                    expression: _aliExpression,
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  VoiceSpeakerButton(
                    key: const ValueKey<String>('shop_greeting_voice_btn'),
                    label: '听松鼠阿栗介绍',
                    size: StudyBuddyColors.minButtonHeight,
                    onPressed: () {
                      setState(() {
                        _speechOverride = shop.greetingVoice.text;
                      });
                      _playVoice(shop.greetingVoice, packRoot);
                    },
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
        // StarDust wallet summary card
        Container(
          padding: EdgeInsets.all(compact ? 10 : 12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.starlightSoft.withAlpha(140),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 2,
            ),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.savings_rounded,
                color: StudyBuddyColors.starlightDeep,
                size: 26,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '我的学习星尘袋',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                    Text(
                      '${profile.stardust} 星尘',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              TactileGameButton(
                key: const ValueKey<String>('shop_treehouse_shortcut_btn'),
                onPressed: () => _navigateTo(
                  context,
                  AppRoutes.treehouse,
                  widget.onGoToTreehouse,
                ),
                backgroundColor: StudyBuddyColors.warmPaper,
                shadowColor: StudyBuddyColors.outlineWarm,
                foregroundColor: StudyBuddyColors.inkPrimary,
                minHeight: StudyBuddyColors.minButtonHeight,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: const Text(
                  '去树屋',
                  style: TextStyle(fontSize: 13.5),
                ),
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

  Widget _buildRightMarketPanel({
    required AppGameState gameState,
    required ChildProfile profile,
    required String dateKey,
    required List<DailyShopDeal> dailyDeals,
    required Map<String, ShopItemEvaluation> evaluationsById,
    required List<ShopItemEvaluation> shelfEvaluations,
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
          // Deterministic Offline Daily Deals Strip (zero countdown timers!)
          if (dailyDeals.isNotEmpty) ...<Widget>[
            _buildDailyDealsStrip(
              gameState: gameState,
              profile: profile,
              dateKey: dateKey,
              dailyDeals: dailyDeals,
              evaluationsById: evaluationsById,
              compact: compact,
            ),
            SizedBox(height: compact ? 8 : 12),
          ],
          // 4 Shelf Category Tabs (>= 56dp)
          Row(
            children: <Widget>[
              for (var i = 0; i < _ShopShelfTab.values.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _buildShelfTabButton(
                    tab: _ShopShelfTab.values[i],
                    compact: compact,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 8 : 10),
          // Active shelf items list
          Expanded(
            child: shelfEvaluations.isEmpty
                ? Center(
                    child: Text(
                      '${_activeShelf.fullLabel}货架暂时空空的，去看看其他货架吧！',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    key: ValueKey<String>(
                      'shop_shelf_list_${_activeShelf.shelfKey}',
                    ),
                    itemCount: shelfEvaluations.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _buildShopItemCard(
                        gameState: gameState,
                        profile: profile,
                        evaluation: shelfEvaluations[index],
                        compact: compact,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyDealsStrip({
    required AppGameState gameState,
    required ChildProfile profile,
    required String dateKey,
    required List<DailyShopDeal> dailyDeals,
    required Map<String, ShopItemEvaluation> evaluationsById,
    required bool compact,
  }) {
    final packRoot = gameState.pack.packRoot;

    return Container(
      key: const ValueKey<String>('shop_daily_deals_strip'),
      padding: EdgeInsets.all(compact ? 8 : 11),
      decoration: BoxDecoration(
        color: StudyBuddyColors.coralSoft.withAlpha(135),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: StudyBuddyColors.warmCoral,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.local_offer_rounded,
                color: StudyBuddyColors.coralDeep,
                size: 19,
              ),
              const SizedBox(width: 6),
              const Text(
                '今日离线星光特惠',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.warmPaper,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: StudyBuddyColors.outlineWarm,
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    '$dateKey · 每天轻松轮换',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 8),
          Row(
            children: <Widget>[
              for (var i = 0; i < dailyDeals.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _buildDailyDealTile(
                    deal: dailyDeals[i],
                    evaluation: evaluationsById[dailyDeals[i].shopItemId],
                    profile: profile,
                    packRoot: packRoot,
                    compact: compact,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyDealTile({
    required DailyShopDeal deal,
    required ShopItemEvaluation? evaluation,
    required ChildProfile profile,
    required String packRoot,
    required bool compact,
  }) {
    final reward = evaluation?.reward;
    final name = reward?.name ?? deal.item.rewardId;
    final canBuy = (evaluation?.canPurchase ?? false) && !_isPurchasing;

    return Container(
      key: ValueKey<String>('shop_daily_deal_${deal.shopItemId}'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: StudyBuddyColors.starlightGold,
          width: 1.8,
        ),
      ),
      child: Row(
        children: <Widget>[
          _ShopRewardIcon(
            reward: reward,
            fallbackKey: deal.item.rewardId,
            packRoot: packRoot,
            size: compact ? 42 : 48,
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
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 13 : 14,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      key: ValueKey<String>(
                        'shop_deal_discount_${deal.shopItemId}',
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.warmCoral,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '-${deal.discountPct}%',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    Text(
                      '${deal.originalPrice}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${deal.discountedPrice} 星尘',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.coralDeep,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TactileGameButton(
            key: ValueKey<String>('shop_deal_buy_btn_${deal.shopItemId}'),
            onPressed: (canBuy && evaluation != null)
                ? () => _openPurchaseConfirmation(
                      evaluation: evaluation,
                      profile: profile,
                      packRoot: packRoot,
                    )
                : null,
            backgroundColor: StudyBuddyColors.starlightGold,
            shadowColor: StudyBuddyColors.starlightDeep,
            foregroundColor: StudyBuddyColors.inkPrimary,
            minHeight: StudyBuddyColors.minButtonHeight,
            minWidth: StudyBuddyColors.minButtonHeight,
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              evaluation == null
                  ? '查看'
                  : evaluation.canPurchase
                      ? '特惠换'
                      : _blockedShortLabel(evaluation),
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShelfTabButton({
    required _ShopShelfTab tab,
    required bool compact,
  }) {
    final isSelected = _activeShelf == tab;
    return TactileGameButton(
      key: ValueKey<String>('shop_shelf_${tab.shelfKey}'),
      onPressed: () {
        setState(() {
          _activeShelf = tab;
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
        horizontal: compact ? 6 : 10,
        vertical: 8,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(tab.icon, size: 19),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              tab.shortLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 13 : 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopItemCard({
    required AppGameState gameState,
    required ChildProfile profile,
    required ShopItemEvaluation evaluation,
    required bool compact,
  }) {
    final item = evaluation.item;
    final reward = evaluation.reward;
    final packRoot = gameState.pack.packRoot;
    final ownedQty =
        gameState.inventoryByRewardId[item.rewardId]?.quantity ?? 0;
    final canBuy = evaluation.canPurchase && !_isPurchasing;
    final isAlreadyOwned =
        evaluation.blockReason == ShopBlockReason.alreadyOwned;
    final isWeeklySoldOut =
        evaluation.blockReason == ShopBlockReason.weeklyLimitReached;
    final isShortStardust =
        evaluation.blockReason == ShopBlockReason.insufficientStardust;

    return Container(
      key: ValueKey<String>('shop_item_card_${item.shopItemId}'),
      padding: EdgeInsets.all(compact ? 10 : 13),
      decoration: BoxDecoration(
        color: evaluation.canPurchase
            ? StudyBuddyColors.creamCanvas
            : StudyBuddyColors.softParchment.withAlpha(155),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: evaluation.isDailyDeal
              ? StudyBuddyColors.warmCoral
              : evaluation.canPurchase
                  ? StudyBuddyColors.starlightGold
                  : StudyBuddyColors.outlineWarm,
          width: evaluation.canPurchase ? 2.2 : 1.8,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _ShopRewardIcon(
            reward: reward,
            fallbackKey: item.rewardId,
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
                      item.quantity > 1
                          ? '${reward?.name ?? item.rewardId} ×${item.quantity}'
                          : (reward?.name ?? item.rewardId),
                      style: TextStyle(
                        fontSize: compact ? 15.5 : 17,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    if (evaluation.isDailyDeal)
                      _buildTag(
                        label: '今日特惠 -${evaluation.discountPct}%',
                        bg: StudyBuddyColors.coralSoft,
                        border: StudyBuddyColors.warmCoral,
                        fg: StudyBuddyColors.coralDeep,
                      ),
                    if (isAlreadyOwned)
                      _buildTag(
                        label: '已拥有',
                        bg: StudyBuddyColors.forestSoft,
                        border: StudyBuddyColors.forestLeaf,
                        fg: StudyBuddyColors.forestDeep,
                      )
                    else if (item.stockLimitPerWeek != null)
                      _buildTag(
                        label: isWeeklySoldOut
                            ? '本周已换完'
                            : '本周余 ${evaluation.remainingWeeklyStock}/${item.stockLimitPerWeek}',
                        bg: isWeeklySoldOut
                            ? StudyBuddyColors.gentleRetryBg
                            : StudyBuddyColors.skySoft,
                        border: isWeeklySoldOut
                            ? StudyBuddyColors.gentleRetryBorder
                            : StudyBuddyColors.skyBlue,
                        fg: isWeeklySoldOut
                            ? StudyBuddyColors.gentleRetryText
                            : StudyBuddyColors.skyDeep,
                      )
                    else if (ownedQty > 0)
                      _buildTag(
                        label: '背包已有 ×$ownedQty',
                        bg: StudyBuddyColors.forestSoft,
                        border: StudyBuddyColors.forestLeaf,
                        fg: StudyBuddyColors.forestDeep,
                      ),
                  ],
                ),
                if (reward != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    reward.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 12.5 : 13.5,
                      fontWeight: FontWeight.w600,
                      color: StudyBuddyColors.inkSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    // Transparent stardust price tag
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 17,
                          color: StudyBuddyColors.starlightDeep,
                        ),
                        const SizedBox(width: 4),
                        if (evaluation.isDailyDeal) ...<Widget>[
                          Text(
                            '${evaluation.originalPrice}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: StudyBuddyColors.inkSecondary,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          '${evaluation.effectivePrice} 星尘',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: evaluation.isDailyDeal
                                ? StudyBuddyColors.coralDeep
                                : StudyBuddyColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    if (!evaluation.canPurchase)
                      Text(
                        evaluation.friendlyMessage,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isAlreadyOwned
                              ? StudyBuddyColors.forestDeep
                              : StudyBuddyColors.gentleRetryText,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TactileGameButton(
            key: ValueKey<String>('shop_buy_btn_${item.shopItemId}'),
            onPressed: canBuy
                ? () => _openPurchaseConfirmation(
                      evaluation: evaluation,
                      profile: profile,
                      packRoot: packRoot,
                    )
                : null,
            backgroundColor: evaluation.isDailyDeal
                ? StudyBuddyColors.warmCoral
                : StudyBuddyColors.starlightGold,
            shadowColor: evaluation.isDailyDeal
                ? StudyBuddyColors.coralDeep
                : StudyBuddyColors.starlightDeep,
            foregroundColor: evaluation.isDailyDeal
                ? Colors.white
                : StudyBuddyColors.inkPrimary,
            minHeight: StudyBuddyColors.minButtonHeight,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              evaluation.canPurchase
                  ? '星尘换购'
                  : isShortStardust
                      ? '还差 ${evaluation.stardustShortfall} 星尘'
                      : _blockedShortLabel(evaluation),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  String _blockedShortLabel(ShopItemEvaluation evaluation) {
    switch (evaluation.blockReason) {
      case ShopBlockReason.alreadyOwned:
        return '已拥有';
      case ShopBlockReason.weeklyLimitReached:
        return '本周已换完';
      case ShopBlockReason.insufficientStardust:
        return '星尘不足';
      case ShopBlockReason.levelTooLow:
        return 'Lv.${evaluation.item.unlockLevel} 解锁';
      case ShopBlockReason.unknownReward:
      case ShopBlockReason.none:
        return '暂不可换';
    }
  }

  Widget _buildTag({
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 1.4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildGentleBanner({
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

class _ShopRewardIcon extends ConsumerWidget {
  const _ShopRewardIcon({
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Center(
        child: (reward != null && reward!.visual.isReady)
            ? PackArtworkView(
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
                borderRadius: 14,
              )
            : Container(
                width: size - 8,
                height: size - 8,
                decoration: BoxDecoration(
                  color: _bgForCategory(reward?.category),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconForShopReward(reward),
                  size: size * 0.48,
                  color: _fgForCategory(reward?.category),
                ),
              ),
      ),
    );
  }
}

IconData _iconForShopReward(RewardItem? reward) {
  if (reward == null) {
    return Icons.card_giftcard_rounded;
  }
  final slot = reward.equipmentConfig?.slot;
  if (slot == 'head') return Icons.auto_awesome_rounded;
  if (slot == 'backpack') return Icons.backpack_rounded;
  if (slot == 'cloak') return Icons.shield_rounded;
  if (slot == 'weapon_tool') return Icons.auto_fix_high_rounded;
  if (slot == 'pet_gear') return Icons.pets_rounded;

  switch (reward.category) {
    case 'pet_snack':
      return Icons.cookie_rounded;
    case 'craft_material':
      return reward.rewardId.contains('ore')
          ? Icons.diamond_rounded
          : Icons.park_rounded;
    case 'room_decor':
      if (reward.treehouseSlot == 'desk_prop') return Icons.public_rounded;
      if (reward.treehouseSlot == 'floor_rug') return Icons.weekend_rounded;
      return Icons.lightbulb_rounded;
    case 'outfit':
      return Icons.checkroom_rounded;
    default:
      return Icons.star_rounded;
  }
}

Color _bgForCategory(String? category) {
  switch (category) {
    case 'pet_snack':
      return StudyBuddyColors.coralSoft;
    case 'equipment':
      return StudyBuddyColors.starlightSoft;
    case 'craft_material':
      return StudyBuddyColors.softParchment;
    case 'room_decor':
      return StudyBuddyColors.forestSoft;
    default:
      return StudyBuddyColors.skySoft;
  }
}

Color _fgForCategory(String? category) {
  switch (category) {
    case 'pet_snack':
      return StudyBuddyColors.coralDeep;
    case 'equipment':
      return StudyBuddyColors.starlightDeep;
    case 'craft_material':
      return StudyBuddyColors.barkBrown;
    case 'room_decor':
      return StudyBuddyColors.forestDeep;
    default:
      return StudyBuddyColors.skyDeep;
  }
}
