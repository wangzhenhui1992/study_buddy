import 'common_models.dart';

class ForgeIngredient {
  const ForgeIngredient({
    required this.rewardId,
    required this.quantity,
  });

  final String rewardId;
  final int quantity;

  factory ForgeIngredient.fromJson(Map<String, dynamic> json) {
    return ForgeIngredient(
      rewardId: readRequiredString(json, 'reward_id'),
      quantity: readRequiredInt(json, 'quantity'),
    );
  }
}

class ForgeOutput {
  const ForgeOutput({
    required this.rewardId,
    required this.quantity,
    this.targetLevel,
  });

  final String rewardId;
  final int quantity;
  final int? targetLevel;

  factory ForgeOutput.fromJson(Map<String, dynamic> json) {
    return ForgeOutput(
      rewardId: readRequiredString(json, 'reward_id'),
      quantity: readRequiredInt(json, 'quantity'),
      targetLevel: readOptionalInt(json, 'target_level'),
    );
  }
}

class ForgeRecipe {
  const ForgeRecipe({
    required this.recipeId,
    required this.recipeType,
    required this.name,
    required this.description,
    required this.guaranteedSuccess,
    this.stardustCost = 0,
    required this.ingredients,
    required this.output,
    this.unlockLevel,
  });

  final String recipeId;
  final String recipeType;
  final String name;
  final String description;
  final bool guaranteedSuccess;
  final int stardustCost;
  final List<ForgeIngredient> ingredients;
  final ForgeOutput output;
  final int? unlockLevel;

  factory ForgeRecipe.fromJson(Map<String, dynamic> json) {
    return ForgeRecipe(
      recipeId: readRequiredString(json, 'recipe_id'),
      recipeType: readRequiredString(json, 'recipe_type'),
      name: readRequiredString(json, 'name'),
      description: readRequiredString(json, 'description'),
      guaranteedSuccess: readRequiredBool(json, 'guaranteed_success'),
      stardustCost: readOptionalInt(json, 'stardust_cost') ?? 0,
      ingredients: List<ForgeIngredient>.unmodifiable(
        readRequiredMapList(json, 'ingredients').map(ForgeIngredient.fromJson),
      ),
      output: ForgeOutput.fromJson(readRequiredMap(json, 'output')),
      unlockLevel: readOptionalInt(json, 'unlock_level'),
    );
  }
}

class ForgeConfig {
  const ForgeConfig({
    required this.npcName,
    required this.npcVisual,
    required this.greetingVoice,
    required this.hammerTaps,
    required this.recipes,
  });

  final String npcName;
  final MediaRef npcVisual;
  final VoiceScript greetingVoice;
  final int hammerTaps;
  final List<ForgeRecipe> recipes;

  factory ForgeConfig.fromJson(Map<String, dynamic> json) {
    return ForgeConfig(
      npcName: readRequiredString(json, 'npc_name'),
      npcVisual: MediaRef.fromJson(readRequiredMap(json, 'npc_visual')),
      greetingVoice:
          VoiceScript.fromJson(readRequiredMap(json, 'greeting_voice')),
      hammerTaps: readRequiredInt(json, 'hammer_taps'),
      recipes: List<ForgeRecipe>.unmodifiable(
        readRequiredMapList(json, 'recipes').map(ForgeRecipe.fromJson),
      ),
    );
  }
}

class AntiMonetizationDeclaration {
  const AntiMonetizationDeclaration({
    required this.noRealMoney,
    required this.noGachaOrLootbox,
    required this.noAdsUnlock,
  });

  final bool noRealMoney;
  final bool noGachaOrLootbox;
  final bool noAdsUnlock;

  bool get isFullyCompliant =>
      noRealMoney && noGachaOrLootbox && noAdsUnlock;

  factory AntiMonetizationDeclaration.fromJson(Map<String, dynamic> json) {
    return AntiMonetizationDeclaration(
      noRealMoney: readRequiredBool(json, 'no_real_money'),
      noGachaOrLootbox: readRequiredBool(json, 'no_gacha_or_lootbox'),
      noAdsUnlock: readRequiredBool(json, 'no_ads_unlock'),
    );
  }
}

class ShopItem {
  const ShopItem({
    required this.shopItemId,
    required this.shelf,
    required this.rewardId,
    required this.quantity,
    required this.currency,
    required this.price,
    this.stockLimitPerWeek,
    this.unlockLevel,
  });

  final String shopItemId;
  final String shelf;
  final String rewardId;
  final int quantity;
  final String currency;
  final int price;
  final int? stockLimitPerWeek;
  final int? unlockLevel;

  factory ShopItem.fromJson(Map<String, dynamic> json) {
    return ShopItem(
      shopItemId: readRequiredString(json, 'shop_item_id'),
      shelf: readRequiredString(json, 'shelf'),
      rewardId: readRequiredString(json, 'reward_id'),
      quantity: readRequiredInt(json, 'quantity'),
      currency: readRequiredString(json, 'currency'),
      price: readRequiredInt(json, 'price'),
      stockLimitPerWeek: readOptionalInt(json, 'stock_limit_per_week'),
      unlockLevel: readOptionalInt(json, 'unlock_level'),
    );
  }
}

class DailyRotationEntry {
  const DailyRotationEntry({
    required this.shopItemId,
    required this.discountPct,
  });

  final String shopItemId;
  final int discountPct;

  factory DailyRotationEntry.fromJson(Map<String, dynamic> json) {
    return DailyRotationEntry(
      shopItemId: readRequiredString(json, 'shop_item_id'),
      discountPct: readRequiredInt(json, 'discount_pct'),
    );
  }
}

class ShopConfig {
  const ShopConfig({
    required this.npcName,
    required this.npcVisual,
    required this.greetingVoice,
    required this.antiMonetizationDeclaration,
    required this.items,
    required this.dailyRotationPool,
  });

  final String npcName;
  final MediaRef npcVisual;
  final VoiceScript greetingVoice;
  final AntiMonetizationDeclaration antiMonetizationDeclaration;
  final List<ShopItem> items;
  final List<DailyRotationEntry> dailyRotationPool;

  factory ShopConfig.fromJson(Map<String, dynamic> json) {
    return ShopConfig(
      npcName: readRequiredString(json, 'npc_name'),
      npcVisual: MediaRef.fromJson(readRequiredMap(json, 'npc_visual')),
      greetingVoice:
          VoiceScript.fromJson(readRequiredMap(json, 'greeting_voice')),
      antiMonetizationDeclaration: AntiMonetizationDeclaration.fromJson(
        readRequiredMap(json, 'anti_monetization_declaration'),
      ),
      items: List<ShopItem>.unmodifiable(
        readRequiredMapList(json, 'items').map(ShopItem.fromJson),
      ),
      dailyRotationPool: List<DailyRotationEntry>.unmodifiable(
        readRequiredMapList(json, 'daily_rotation_pool')
            .map(DailyRotationEntry.fromJson),
      ),
    );
  }
}

class ShopForgeDocument {
  const ShopForgeDocument({
    required this.schemaVersion,
    required this.packId,
    required this.forge,
    required this.shop,
  });

  final String schemaVersion;
  final String packId;
  final ForgeConfig forge;
  final ShopConfig shop;

  factory ShopForgeDocument.fromJson(Map<String, dynamic> json) {
    return ShopForgeDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      forge: ForgeConfig.fromJson(readRequiredMap(json, 'forge')),
      shop: ShopConfig.fromJson(readRequiredMap(json, 'shop')),
    );
  }
}
