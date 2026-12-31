import '../models/domain_entities.dart';
import '../pack_models/gamification_models.dart';
import '../pack_models/shop_forge_models.dart';
import '../repositories/game_storage_bundle.dart';
import 'forge_engine.dart';

/// Thrown when a shop configuration or item violates child-safety anti-monetization
/// invariants (non-compliant declaration, non-stardust currency, or negative price).
class ShopSafetyException implements Exception {
  const ShopSafetyException(this.message, {this.shopItemId});

  final String message;
  final String? shopItemId;

  @override
  String toString() => shopItemId == null
      ? 'ShopSafetyException: $message'
      : 'ShopSafetyException ($shopItemId): $message';
}

/// Reason why a [ShopItem] cannot currently be purchased.
enum ShopBlockReason {
  none,
  unknownReward,
  alreadyOwned,
  levelTooLow,
  weeklyLimitReached,
  insufficientStardust,
}

/// Immutable daily featured deal selected deterministically offline from
/// `shop.daily_rotation_pool` for a given local date `YYYY-MM-DD`.
class DailyShopDeal {
  const DailyShopDeal({
    required this.shopItemId,
    required this.item,
    required this.originalPrice,
    required this.discountPct,
    required this.discountedPrice,
  });

  final String shopItemId;
  final ShopItem item;
  final int originalPrice;
  final int discountPct;
  final int discountedPrice;

  int get savings => originalPrice - discountedPrice;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyShopDeal &&
          shopItemId == other.shopItemId &&
          originalPrice == other.originalPrice &&
          discountPct == other.discountPct &&
          discountedPrice == other.discountedPrice;

  @override
  int get hashCode =>
      Object.hash(shopItemId, originalPrice, discountPct, discountedPrice);
}

/// Immutable validated purchase plan produced by [StarlightShopEngine] that
/// converts directly to a [ShopPurchaseTransactionRequest] for atomic storage.
class ShopPurchasePlan {
  const ShopPurchasePlan({
    required this.shopItemId,
    required this.shelf,
    required this.rewardId,
    required this.rewardCategory,
    required this.quantity,
    required this.originalPrice,
    required this.discountPct,
    required this.stardustPrice,
    required this.weekKey,
    this.stockLimitPerWeek,
  });

  final String shopItemId;
  final String shelf;
  final String rewardId;
  final String rewardCategory;
  final int quantity;
  final int originalPrice;
  final int discountPct;
  final int stardustPrice;
  final String weekKey;
  final int? stockLimitPerWeek;

  /// Converts this validated plan into an atomic storage transaction request.
  ShopPurchaseTransactionRequest toTransactionRequest({
    required String profileId,
    required int nowMs,
  }) {
    return ShopPurchaseTransactionRequest(
      profileId: profileId,
      weekKey: weekKey,
      shopItemId: shopItemId,
      rewardId: rewardId,
      rewardCategory: rewardCategory,
      quantity: quantity,
      stardustPrice: stardustPrice,
      stockLimitPerWeek: stockLimitPerWeek,
      nowMs: nowMs,
    );
  }
}

/// Immutable evaluation of a [ShopItem] for the current local date & ISO week.
class ShopItemEvaluation {
  const ShopItemEvaluation({
    required this.item,
    required this.reward,
    required this.weekKey,
    required this.originalPrice,
    required this.discountPct,
    required this.effectivePrice,
    required this.isDailyDeal,
    required this.weeklyPurchasedCount,
    required this.remainingWeeklyStock,
    required this.stardustShortfall,
    required this.canPurchase,
    required this.blockReason,
    required this.friendlyMessage,
    this.plan,
  });

  final ShopItem item;
  final RewardItem? reward;
  final String weekKey;
  final int originalPrice;
  final int discountPct;
  final int effectivePrice;
  final bool isDailyDeal;
  final int weeklyPurchasedCount;
  final int? remainingWeeklyStock;
  final int stardustShortfall;
  final bool canPurchase;
  final ShopBlockReason blockReason;
  final String friendlyMessage;
  final ShopPurchasePlan? plan;
}

/// Immutable output of pure-Dart [StarlightShopEngine.purchase], carrying both
/// the atomic [transactionRequest] and immutably updated in-memory snapshots.
class ShopPurchaseResult {
  const ShopPurchaseResult({
    required this.succeeded,
    required this.evaluation,
    required this.updatedProfile,
    required this.updatedInventoryByRewardId,
    this.plan,
    this.transactionRequest,
    this.updatedWeeklyPurchase,
  });

  final bool succeeded;
  final ShopItemEvaluation evaluation;
  final ChildProfile updatedProfile;
  final Map<String, InventoryItemRecord> updatedInventoryByRewardId;
  final ShopPurchasePlan? plan;
  final ShopPurchaseTransactionRequest? transactionRequest;
  final ShopWeeklyPurchaseRecord? updatedWeeklyPurchase;
}

/// Pure-Dart 100% offline Starlight Shop engine aligned with
/// `content-spec/schemas/shop-forge.schema.json#shop`.
///
/// Hard child-safety invariants:
/// - `anti_monetization_declaration` (`no_real_money`, `no_gacha_or_lootbox`,
///   `no_ads_unlock`) MUST all be `true`.
/// - Every shop item MUST use `currency == 'stardust'` and `price >= 0`.
/// - Daily rotation deals are 100% offline deterministic by local `YYYY-MM-DD`,
///   clamped to `0..50%` discount with floored integer prices `>= 1` for
///   positive base prices (`0` remains `0`).
/// - Weekly purchase limits follow ISO-8601 week keys (`YYYY-Www`).
class StarlightShopEngine {
  const StarlightShopEngine();

  static const String kAllowedCurrency = 'stardust';
  static const int kMaxDiscountPct = 50;
  static const int kDefaultMaxDailyDeals = 2;

  static const Set<String> kSupportedShelves = <String>{
    'pet_supplies',
    'equipment_cosmetics',
    'forge_blueprints',
    'treehouse_decor',
  };

  static final RegExp _dateKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Formats a [DateTime] as local calendar date key `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a strict `YYYY-MM-DD` date key into a UTC midnight [DateTime].
  /// Throws [FormatException] for malformed or non-existent calendar dates.
  static DateTime parseDateKey(String dateKey) {
    final match = _dateKeyPattern.firstMatch(dateKey.trim());
    if (match == null) {
      throw FormatException('Invalid YYYY-MM-DD dateKey: "$dateKey"');
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final utcDate = DateTime.utc(year, month, day);
    if (utcDate.year != year || utcDate.month != month || utcDate.day != day) {
      throw FormatException('Non-existent calendar dateKey: "$dateKey"');
    }
    return utcDate;
  }

  /// Computes the ISO-8601 week key (`YYYY-Www`, e.g. `2026-W53`) for [date].
  /// Uses UTC arithmetic to stay immune to local DST shifts.
  static String isoWeekKeyForDate(DateTime date) {
    final utcDate = DateTime.utc(date.year, date.month, date.day);
    final thursday = utcDate.add(
      Duration(days: DateTime.thursday - utcDate.weekday),
    );
    final isoYear = thursday.year;
    final jan1 = DateTime.utc(isoYear, 1, 1);
    final dayOfYearZeroBased = thursday.difference(jan1).inDays;
    final isoWeek = (dayOfYearZeroBased ~/ 7) + 1;
    return '${isoYear.toString().padLeft(4, '0')}-W${isoWeek.toString().padLeft(2, '0')}';
  }

  /// Computes the ISO-8601 week key (`YYYY-Www`) from a `YYYY-MM-DD` [dateKey].
  static String isoWeekKeyFromDateKey(String dateKey) {
    return isoWeekKeyForDate(parseDateKey(dateKey));
  }

  /// Computes floored discounted stardust price with discount clamped to `0..50%`,
  /// guaranteeing a minimum price of `1` stardust for any positive [originalPrice]
  /// (`originalPrice <= 0` returns `0`).
  static int computeDiscountedPrice({
    required int originalPrice,
    required int discountPct,
  }) {
    if (originalPrice <= 0) {
      return 0;
    }
    final clampedPct = discountPct.clamp(0, kMaxDiscountPct);
    final discounted = (originalPrice * (100 - clampedPct)) ~/ 100;
    return discounted < 1 ? 1 : discounted;
  }

  /// Builds a `{shopItemId: purchasedCount}` map for a specific [weekKey] from
  /// persisted [ShopWeeklyPurchaseRecord] rows.
  static Map<String, int> weeklyCountMapFromRecords(
    List<ShopWeeklyPurchaseRecord> records, {
    required String weekKey,
  }) {
    final counts = <String, int>{};
    for (final rec in records) {
      if (rec.weekKey == weekKey && rec.purchasedCount > 0) {
        counts[rec.shopItemId] = rec.purchasedCount;
      }
    }
    return Map<String, int>.unmodifiable(counts);
  }

  /// Validates the shop's anti-monetization declaration and every listed item.
  /// Throws [ShopSafetyException] immediately on any child-safety violation.
  void validateShopConfig(ShopConfig shop) {
    final decl = shop.antiMonetizationDeclaration;
    if (!decl.isFullyCompliant) {
      throw ShopSafetyException(
        'Child-safety violation: anti_monetization_declaration must have '
        'no_real_money=true, no_gacha_or_lootbox=true, and no_ads_unlock=true '
        '(got noRealMoney=${decl.noRealMoney}, '
        'noGachaOrLootbox=${decl.noGachaOrLootbox}, '
        'noAdsUnlock=${decl.noAdsUnlock}).',
      );
    }
    for (final item in shop.items) {
      assertItemSafe(item);
    }
  }

  /// Hard child-safety guard validating a single [ShopItem].
  void assertItemSafe(ShopItem item) {
    if (item.currency != kAllowedCurrency) {
      throw ShopSafetyException(
        'Child-safety violation: shop currency must be "$kAllowedCurrency", '
        'got "${item.currency}".',
        shopItemId: item.shopItemId,
      );
    }
    if (item.price < 0) {
      throw ShopSafetyException(
        'Invalid negative shop price (${item.price}).',
        shopItemId: item.shopItemId,
      );
    }
    if (item.quantity <= 0) {
      throw ShopSafetyException(
        'Invalid non-positive shop quantity (${item.quantity}).',
        shopItemId: item.shopItemId,
      );
    }
    if (item.stockLimitPerWeek != null && item.stockLimitPerWeek! <= 0) {
      throw ShopSafetyException(
        'Invalid non-positive stock_limit_per_week (${item.stockLimitPerWeek}).',
        shopItemId: item.shopItemId,
      );
    }
  }

  /// Deterministically computes up to [maxDeals] offline daily featured deals
  /// for `(packId, dateKey)` using `shop.daily_rotation_pool`.
  ///
  /// Guarantees:
  /// - 100% pure offline, identical output across Dart VM, Android, and Web.
  /// - Discount clamped to `0..50%`, discounted price floored integer `>= 1`
  ///   for positive base prices (`0` remains `0`).
  /// - Rotates fairly across consecutive calendar days whenever
  ///   `pool.length > maxDeals`.
  List<DailyShopDeal> computeDailyDeals({
    required ShopConfig shop,
    required String packId,
    required String dateKey,
    int maxDeals = kDefaultMaxDailyDeals,
  }) {
    validateShopConfig(shop);
    if (maxDeals <= 0 || shop.dailyRotationPool.isEmpty) {
      return const <DailyShopDeal>[];
    }

    final itemsById = <String, ShopItem>{
      for (final item in shop.items) item.shopItemId: item,
    };

    // Deduplicate valid pool entries while preserving determinism.
    final seenIds = <String>{};
    final validEntries = <DailyRotationEntry>[];
    for (final entry in shop.dailyRotationPool) {
      if (itemsById.containsKey(entry.shopItemId) &&
          seenIds.add(entry.shopItemId)) {
        validEntries.add(entry);
      }
    }
    if (validEntries.isEmpty) {
      return const <DailyShopDeal>[];
    }

    // Build a deterministic pack-specific permutation of the pool via 32-bit FNV-1a
    // (bit-exact across 64-bit VM and 53-bit JS/Web).
    final ordered = List<DailyRotationEntry>.from(validEntries)
      ..sort((a, b) {
        final hashA = _fnv1a32('$packId::${a.shopItemId}');
        final hashB = _fnv1a32('$packId::${b.shopItemId}');
        final cmp = hashA.compareTo(hashB);
        return cmp != 0 ? cmp : a.shopItemId.compareTo(b.shopItemId);
      });

    final n = ordered.length;
    final pickCount = maxDeals < n ? maxDeals : n;

    int startIndex;
    try {
      final utcDate = parseDateKey(dateKey);
      final epochDay = utcDate.difference(DateTime.utc(1970, 1, 1)).inDays;
      final packOffset = _fnv1a32(packId) % n;
      final raw = (epochDay + packOffset) % n;
      startIndex = raw < 0 ? raw + n : raw;
    } on FormatException {
      startIndex = _fnv1a32('$packId::$dateKey') % n;
    }

    final deals = <DailyShopDeal>[];
    for (var i = 0; i < pickCount; i++) {
      final entry = ordered[(startIndex + i) % n];
      final item = itemsById[entry.shopItemId]!;
      final clampedPct = entry.discountPct.clamp(0, kMaxDiscountPct);
      final discountedPrice = computeDiscountedPrice(
        originalPrice: item.price,
        discountPct: clampedPct,
      );
      deals.add(
        DailyShopDeal(
          shopItemId: item.shopItemId,
          item: item,
          originalPrice: item.price,
          discountPct: clampedPct,
          discountedPrice: discountedPrice,
        ),
      );
    }

    return List<DailyShopDeal>.unmodifiable(deals);
  }

  /// Evaluates all items in [shop] (optionally filtered by [shelfFilter]) for
  /// the given local [dateKey].
  List<ShopItemEvaluation> evaluateCatalog({
    required ShopConfig shop,
    required String packId,
    required String dateKey,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
    Map<String, int> weeklyPurchasedCountByShopItemId = const <String, int>{},
    String? shelfFilter,
    int maxDailyDeals = kDefaultMaxDailyDeals,
  }) {
    validateShopConfig(shop);
    final deals = computeDailyDeals(
      shop: shop,
      packId: packId,
      dateKey: dateKey,
      maxDeals: maxDailyDeals,
    );
    final dealsById = <String, DailyShopDeal>{
      for (final d in deals) d.shopItemId: d,
    };
    final weekKey = isoWeekKeyFromDateKey(dateKey);

    final results = <ShopItemEvaluation>[];
    for (final item in shop.items) {
      if (shelfFilter != null && item.shelf != shelfFilter) {
        continue;
      }
      results.add(
        _evaluateSingleItem(
          item: item,
          weekKey: weekKey,
          dailyDeal: dealsById[item.shopItemId],
          profile: profile,
          inventoryByRewardId: inventoryByRewardId,
          rewardsById: rewardsById,
          weeklyPurchasedCountByShopItemId: weeklyPurchasedCountByShopItemId,
        ),
      );
    }
    return List<ShopItemEvaluation>.unmodifiable(results);
  }

  /// Evaluates a single [item] for `(packId, dateKey)` after validating shop
  /// and item safety.
  ShopItemEvaluation evaluateItem({
    required ShopConfig shop,
    required ShopItem item,
    required String packId,
    required String dateKey,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
    Map<String, int> weeklyPurchasedCountByShopItemId = const <String, int>{},
    int maxDailyDeals = kDefaultMaxDailyDeals,
  }) {
    validateShopConfig(shop);
    assertItemSafe(item);

    final deals = computeDailyDeals(
      shop: shop,
      packId: packId,
      dateKey: dateKey,
      maxDeals: maxDailyDeals,
    );
    DailyShopDeal? matchedDeal;
    for (final deal in deals) {
      if (deal.shopItemId == item.shopItemId) {
        matchedDeal = deal;
        break;
      }
    }
    final weekKey = isoWeekKeyFromDateKey(dateKey);

    return _evaluateSingleItem(
      item: item,
      weekKey: weekKey,
      dailyDeal: matchedDeal,
      profile: profile,
      inventoryByRewardId: inventoryByRewardId,
      rewardsById: rewardsById,
      weeklyPurchasedCountByShopItemId: weeklyPurchasedCountByShopItemId,
    );
  }

  /// Evaluates and executes a pure-Dart starlight purchase for [item].
  /// Returns an immutable [ShopPurchaseResult] with [transactionRequest] for
  /// atomic persistence and updated in-memory copies. Deducts nothing when
  /// blocked; throws [ShopSafetyException] immediately on unsafe data.
  ShopPurchaseResult purchase({
    required ShopConfig shop,
    required ShopItem item,
    required String packId,
    required String dateKey,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
    Map<String, int> weeklyPurchasedCountByShopItemId = const <String, int>{},
    required int nowMs,
    int maxDailyDeals = kDefaultMaxDailyDeals,
  }) {
    final evaluation = evaluateItem(
      shop: shop,
      item: item,
      packId: packId,
      dateKey: dateKey,
      profile: profile,
      inventoryByRewardId: inventoryByRewardId,
      rewardsById: rewardsById,
      weeklyPurchasedCountByShopItemId: weeklyPurchasedCountByShopItemId,
      maxDailyDeals: maxDailyDeals,
    );

    if (!evaluation.canPurchase || evaluation.plan == null) {
      return ShopPurchaseResult(
        succeeded: false,
        evaluation: evaluation,
        updatedProfile: profile,
        updatedInventoryByRewardId:
            Map<String, InventoryItemRecord>.unmodifiable(inventoryByRewardId),
      );
    }

    final plan = evaluation.plan!;
    final txRequest = plan.toTransactionRequest(
      profileId: profile.id,
      nowMs: nowMs,
    );

    final updatedProfile = profile.copyWith(
      stardust: profile.stardust - plan.stardustPrice,
      updatedAt: nowMs,
    );

    final nextInventory = Map<String, InventoryItemRecord>.from(
      inventoryByRewardId,
    );
    final existing = nextInventory[plan.rewardId];
    if (existing != null) {
      nextInventory[plan.rewardId] = existing.copyWith(
        quantity: existing.quantity + plan.quantity,
        updatedAt: nowMs,
      );
    } else {
      nextInventory[plan.rewardId] = InventoryItemRecord(
        profileId: profile.id,
        rewardId: plan.rewardId,
        category: plan.rewardCategory,
        quantity: plan.quantity,
        upgradeLevel: 1,
        unlockedAt: nowMs,
        updatedAt: nowMs,
      );
    }

    final updatedWeeklyPurchase = ShopWeeklyPurchaseRecord(
      profileId: profile.id,
      weekKey: plan.weekKey,
      shopItemId: plan.shopItemId,
      purchasedCount: evaluation.weeklyPurchasedCount + 1,
      updatedAt: nowMs,
    );

    return ShopPurchaseResult(
      succeeded: true,
      evaluation: evaluation,
      updatedProfile: updatedProfile,
      updatedInventoryByRewardId:
          Map<String, InventoryItemRecord>.unmodifiable(nextInventory),
      plan: plan,
      transactionRequest: txRequest,
      updatedWeeklyPurchase: updatedWeeklyPurchase,
    );
  }

  ShopItemEvaluation _evaluateSingleItem({
    required ShopItem item,
    required String weekKey,
    required DailyShopDeal? dailyDeal,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
    required Map<String, int> weeklyPurchasedCountByShopItemId,
  }) {
    final reward = rewardsById[item.rewardId];
    final ownedQty = inventoryByRewardId[item.rewardId]?.quantity ?? 0;

    final discountPct = dailyDeal?.discountPct ?? 0;
    final effectivePrice = dailyDeal?.discountedPrice ?? item.price;
    final isDailyDeal = dailyDeal != null;

    final rawWeeklyCount =
        weeklyPurchasedCountByShopItemId[item.shopItemId] ?? 0;
    final weeklyPurchasedCount = rawWeeklyCount < 0 ? 0 : rawWeeklyCount;
    final int? remainingWeeklyStock = item.stockLimitPerWeek == null
        ? null
        : (item.stockLimitPerWeek! - weeklyPurchasedCount).clamp(
            0,
            item.stockLimitPerWeek!,
          );

    final currentStardust = profile.stardust < 0 ? 0 : profile.stardust;
    final stardustShortfall = currentStardust >= effectivePrice
        ? 0
        : effectivePrice - currentStardust;

    ShopBlockReason blockReason = ShopBlockReason.none;
    String friendlyMessage = isDailyDeal
        ? '今日星光特惠！可用 $effectivePrice 星尘直接兑换。'
        : '明码标价 $effectivePrice 星尘，随时兑换！';

    if (reward == null) {
      blockReason = ShopBlockReason.unknownReward;
      friendlyMessage = '商品对应的奖励暂未在当前内容包中登记。';
    } else if (ForgeEngine.kUniqueDurableCategories.contains(reward.category) &&
        ownedQty > 0) {
      blockReason = ShopBlockReason.alreadyOwned;
      friendlyMessage = '你已经拥有「${reward.name}」啦，省下星尘换别的宝贝吧！';
    } else if (item.unlockLevel != null && profile.level < item.unlockLevel!) {
      blockReason = ShopBlockReason.levelTooLow;
      friendlyMessage = '冒险家达到 Lv.${item.unlockLevel} 即可解锁兑换！';
    } else if (remainingWeeklyStock != null && remainingWeeklyStock <= 0) {
      blockReason = ShopBlockReason.weeklyLimitReached;
      friendlyMessage = '本周已换完，下周再来找松鼠阿栗补货吧！';
    } else if (stardustShortfall > 0) {
      blockReason = ShopBlockReason.insufficientStardust;
      friendlyMessage = '还差 $stardustShortfall 颗学习星尘，完成任务或闯关就能攒够啦！';
    }

    final canPurchase = blockReason == ShopBlockReason.none;
    final ShopPurchasePlan? plan = canPurchase
        ? ShopPurchasePlan(
            shopItemId: item.shopItemId,
            shelf: item.shelf,
            rewardId: item.rewardId,
            rewardCategory: reward!.category,
            quantity: item.quantity,
            originalPrice: item.price,
            discountPct: discountPct,
            stardustPrice: effectivePrice,
            weekKey: weekKey,
            stockLimitPerWeek: item.stockLimitPerWeek,
          )
        : null;

    return ShopItemEvaluation(
      item: item,
      reward: reward,
      weekKey: weekKey,
      originalPrice: item.price,
      discountPct: discountPct,
      effectivePrice: effectivePrice,
      isDailyDeal: isDailyDeal,
      weeklyPurchasedCount: weeklyPurchasedCount,
      remainingWeeklyStock: remainingWeeklyStock,
      stardustShortfall: stardustShortfall,
      canPurchase: canPurchase,
      blockReason: blockReason,
      friendlyMessage: friendlyMessage,
      plan: plan,
    );
  }
}

/// 32-bit unsigned multiplication split into 16-bit limbs so results are 100%
/// bit-identical on both 64-bit Dart VM and 53-bit JavaScript (Flutter Web).
int _imul32(int a, int b) {
  final aHi = (a >>> 16) & 0xFFFF;
  final aLo = a & 0xFFFF;
  final bHi = (b >>> 16) & 0xFFFF;
  final bLo = b & 0xFFFF;
  return ((aLo * bLo) + (((aHi * bLo + aLo * bHi) & 0xFFFF) << 16)) &
      0xFFFFFFFF;
}

/// Cross-platform deterministic 32-bit FNV-1a hash (pure Dart, zero IO).
int _fnv1a32(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit & 0xFF;
    hash = _imul32(hash, 0x01000193);
    if (unit > 0xFF) {
      hash ^= (unit >>> 8) & 0xFF;
      hash = _imul32(hash, 0x01000193);
    }
  }
  return hash & 0xFFFFFFFF;
}
