import '../domain/pack_models/pack_models.dart';

/// Thrown whenever runtime content pack inspection detects a child-safety,
/// offline-integrity, path-traversal, or anti-monetization violation.
class PackSecurityException implements Exception {
  const PackSecurityException(
    this.message, {
    this.sourceFile,
    this.fieldPath,
  });

  final String message;
  final String? sourceFile;
  final String? fieldPath;

  @override
  String toString() {
    final details = <String>[
      if (sourceFile != null) 'file=$sourceFile',
      if (fieldPath != null) 'path=$fieldPath',
    ].join(', ');
    return details.isEmpty
        ? 'PackSecurityException: $message'
        : 'PackSecurityException ($details): $message';
  }
}

/// Runtime child-safety guard enforcing zero external URLs, zero path traversal,
/// 100% guaranteed forge success, pure stardust shop economy, and non-punitive
/// hint rules on all loaded content pack data.
class PackSecurityGuard {
  const PackSecurityGuard();

  // Matches external web URL prefixes without embedding literal URL schemes.
  static final RegExp _externalUrlPattern = RegExp(
    r'[Hh][Tt][Tt][Pp][Ss]?://|[Ww][Ww][Ww]\.',
  );

  static final RegExp _localAssetPathPattern = RegExp(
    r'^assets/[a-zA-Z0-9._/-]+\.(webp|png|svg|mp3|ogg|opus|wav|mp4|vtt|json|riv)$',
  );

  static final RegExp _manifestJsonPathPattern = RegExp(
    r'^[a-zA-Z0-9._/-]+\.json$',
  );

  static const Set<String> _assetPathFieldNames = <String>{
    'path',
    'audio_path',
    'video_path',
    'poster_path',
    'subtitle_vtt_path',
  };

  /// Recursively inspects a raw decoded JSON document for external URLs and
  /// unsafe asset paths before constructing domain objects.
  void validateRawJson(
    Object? value, {
    required String sourceFile,
    String fieldPath = r'$',
    String? keyName,
  }) {
    if (value is String) {
      if (_externalUrlPattern.hasMatch(value)) {
        throw PackSecurityException(
          'External URL detected in content pack text',
          sourceFile: sourceFile,
          fieldPath: fieldPath,
        );
      }
      if (keyName != null && _assetPathFieldNames.contains(keyName)) {
        validateLocalAssetPath(
          value,
          sourceFile: sourceFile,
          fieldPath: fieldPath,
        );
      }
      return;
    }

    if (value is List) {
      for (var i = 0; i < value.length; i++) {
        validateRawJson(
          value[i],
          sourceFile: sourceFile,
          fieldPath: '$fieldPath[$i]',
        );
      }
      return;
    }

    if (value is Map) {
      for (final entry in value.entries) {
        final key = entry.key.toString();
        validateRawJson(
          entry.value,
          sourceFile: sourceFile,
          fieldPath: '$fieldPath.$key',
          keyName: key,
        );
      }
    }
  }

  /// Validates an offline pack-relative asset path (`assets/...`) and rejects
  /// path traversal (`..`), backslashes, or URI schemes.
  void validateLocalAssetPath(
    String assetPath, {
    required String sourceFile,
    required String fieldPath,
  }) {
    if (assetPath.contains('..') ||
        assetPath.contains(r'\') ||
        assetPath.contains('://') ||
        assetPath.startsWith('/')) {
      throw PackSecurityException(
        'Unsafe or traversing asset path: "$assetPath"',
        sourceFile: sourceFile,
        fieldPath: fieldPath,
      );
    }
    if (!assetPath.startsWith('assets/') ||
        !_localAssetPathPattern.hasMatch(assetPath)) {
      throw PackSecurityException(
        'Asset path must start with "assets/" and use an allowed offline extension: "$assetPath"',
        sourceFile: sourceFile,
        fieldPath: fieldPath,
      );
    }
  }

  /// Validates a manifest file path declared in `pack.manifest.json`.
  void validateManifestFilePath(
    String relativePath, {
    required String fieldPath,
  }) {
    if (relativePath.isEmpty ||
        relativePath.startsWith('/') ||
        relativePath.contains('..') ||
        relativePath.contains(r'\') ||
        relativePath.contains('://') ||
        !_manifestJsonPathPattern.hasMatch(relativePath)) {
      throw PackSecurityException(
        'Unsafe manifest file path: "$relativePath"',
        sourceFile: 'pack.manifest.json',
        fieldPath: fieldPath,
      );
    }
  }

  void validateManifest(PackManifest manifest) {
    final safety = manifest.safetyDeclaration;
    if (!safety.offlineOnly) {
      throw const PackSecurityException(
        'Manifest safety_declaration.offline_only must be true',
        sourceFile: 'pack.manifest.json',
        fieldPath: r'$.safety_declaration.offline_only',
      );
    }
    if (!safety.noExternalUrls) {
      throw const PackSecurityException(
        'Manifest safety_declaration.no_external_urls must be true',
        sourceFile: 'pack.manifest.json',
        fieldPath: r'$.safety_declaration.no_external_urls',
      );
    }
    if (!safety.noAdsOrIap) {
      throw const PackSecurityException(
        'Manifest safety_declaration.no_ads_or_iap must be true',
        sourceFile: 'pack.manifest.json',
        fieldPath: r'$.safety_declaration.no_ads_or_iap',
      );
    }

    validateManifestFilePath(
      manifest.files.curriculum,
      fieldPath: r'$.files.curriculum',
    );
    _validateManifestList(manifest.files.materials, 'materials');
    _validateManifestList(manifest.files.questions, 'questions');
    _validateManifestList(manifest.files.dungeons, 'dungeons');
    _validateManifestList(manifest.files.videos, 'videos');
    _validateManifestList(manifest.files.gamification, 'gamification');
    _validateManifestList(manifest.files.stories, 'stories');
    _validateManifestList(manifest.files.shopForge, 'shop_forge');
  }

  void _validateManifestList(List<String> paths, String section) {
    for (var i = 0; i < paths.length; i++) {
      validateManifestFilePath(
        paths[i],
        fieldPath: '\$.files.$section[$i]',
      );
    }
  }

  void validateQuestions(
    List<QuestionItem> questions, {
    required String sourceFile,
  }) {
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      for (var h = 0; h < q.hintLadder.length; h++) {
        final hint = q.hintLadder[h];
        if ((hint.level == 1 || hint.level == 2) && hint.revealsFinalAnswer) {
          throw PackSecurityException(
            'Hint L${hint.level} in "${q.questionId}" must not reveal final answer',
            sourceFile: sourceFile,
            fieldPath: '\$.questions[$i].hint_ladder[$h].reveals_final_answer',
          );
        }
      }
    }
  }

  void validateDungeons(
    List<Dungeon> dungeons, {
    required String sourceFile,
  }) {
    for (var i = 0; i < dungeons.length; i++) {
      final dungeon = dungeons[i];
      if (dungeon.starRules.hintL1Penalty) {
        throw PackSecurityException(
          'Dungeon "${dungeon.dungeonId}" must enforce star_rules.hint_l1_penalty == false',
          sourceFile: sourceFile,
          fieldPath: '\$.dungeons[$i].star_rules.hint_l1_penalty',
        );
      }
    }
  }

  void validateShopForge(
    ShopForgeDocument doc, {
    required String sourceFile,
  }) {
    for (var i = 0; i < doc.forge.recipes.length; i++) {
      final recipe = doc.forge.recipes[i];
      if (!recipe.guaranteedSuccess) {
        throw PackSecurityException(
          'Forge recipe "${recipe.recipeId}" must enforce guaranteed_success == true',
          sourceFile: sourceFile,
          fieldPath: '\$.forge.recipes[$i].guaranteed_success',
        );
      }
      if (recipe.stardustCost < 0) {
        throw PackSecurityException(
          'Forge recipe "${recipe.recipeId}" has negative stardust_cost',
          sourceFile: sourceFile,
          fieldPath: '\$.forge.recipes[$i].stardust_cost',
        );
      }
    }

    final decl = doc.shop.antiMonetizationDeclaration;
    if (!decl.noRealMoney) {
      throw PackSecurityException(
        'shop.anti_monetization_declaration.no_real_money must be true',
        sourceFile: sourceFile,
        fieldPath: r'$.shop.anti_monetization_declaration.no_real_money',
      );
    }
    if (!decl.noGachaOrLootbox) {
      throw PackSecurityException(
        'shop.anti_monetization_declaration.no_gacha_or_lootbox must be true',
        sourceFile: sourceFile,
        fieldPath: r'$.shop.anti_monetization_declaration.no_gacha_or_lootbox',
      );
    }
    if (!decl.noAdsUnlock) {
      throw PackSecurityException(
        'shop.anti_monetization_declaration.no_ads_unlock must be true',
        sourceFile: sourceFile,
        fieldPath: r'$.shop.anti_monetization_declaration.no_ads_unlock',
      );
    }

    for (var i = 0; i < doc.shop.items.length; i++) {
      final item = doc.shop.items[i];
      if (item.currency != 'stardust') {
        throw PackSecurityException(
          'Shop item "${item.shopItemId}" uses forbidden currency "${item.currency}" (only "stardust" allowed)',
          sourceFile: sourceFile,
          fieldPath: '\$.shop.items[$i].currency',
        );
      }
      if (item.price < 0) {
        throw PackSecurityException(
          'Shop item "${item.shopItemId}" has negative price ${item.price}',
          sourceFile: sourceFile,
          fieldPath: '\$.shop.items[$i].price',
        );
      }
    }
  }
}
