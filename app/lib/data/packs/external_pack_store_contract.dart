import 'dart:typed_data';

import '../../content_engine/content_engine.dart';
import '../../domain/models/domain_entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/sbp/sbp.dart';

/// `installed_packs.source` value for the bundled starter pack.
const String kBuiltinPackSource = 'builtin';

/// `installed_packs.source` value for parent-imported external `.sbp` packs.
const String kExternalSbpPackSource = 'external_sbp';

/// Dedicated Web `localStorage` namespace for external `.sbp` payloads so they
/// never bloat or pollute the `.sbk` progress snapshot (`study_buddy_preview_v1`).
const String kWebExternalPacksNamespace = 'study_buddy_external_packs_v1';

/// Metadata for a discoverable local `.sbp` package file in the inbox directory.
class SbpFileEntry {
  const SbpFileEntry({
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedAtMs,
  });

  final String path;
  final String fileName;
  final int sizeBytes;
  final int modifiedAtMs;
}

/// Platform-agnostic file gateway for scanning and reading local `.sbp` files.
abstract class SbpFileGateway {
  /// Returns the default local directory/namespace path scanned for `.sbp` files.
  Future<String> getInboxDirectoryPath();

  /// Lists discoverable `.sbp` files sorted newest first.
  Future<List<SbpFileEntry>> listSbpFiles();

  /// Reads raw `.sbp` archive bytes from [path].
  Future<Uint8List> readSbpFile(String path);

  /// Persists `.sbp` bytes into [customPath] or `<inbox>/<fileName>` (mainly
  /// used by headless tests and local staging helpers).
  Future<String> writeSbpFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  });
}

/// Pure-Dart in-memory [SbpFileGateway] used on Web preview and headless tests.
class InMemorySbpFileGateway implements SbpFileGateway {
  InMemorySbpFileGateway({
    this.namespace = 'memory://study_buddy/sbp_inbox',
    int Function()? clockMs,
  }) : _clockMs = clockMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final String namespace;
  final int Function() _clockMs;
  final Map<String, ({Uint8List bytes, int modifiedAtMs, String fileName})>
      _files =
      <String, ({Uint8List bytes, int modifiedAtMs, String fileName})>{};

  /// Synchronous helper for seeding `.sbp` fixtures in unit & widget tests.
  String putSbpFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
    int? modifiedAtMs,
  }) {
    final path = customPath ?? '$namespace/$fileName';
    _files[path] = (
      bytes: Uint8List.fromList(bytes),
      modifiedAtMs: modifiedAtMs ?? _clockMs(),
      fileName: fileName,
    );
    return path;
  }

  @override
  Future<String> getInboxDirectoryPath() async => namespace;

  @override
  Future<List<SbpFileEntry>> listSbpFiles() async {
    final entries = _files.entries
        .map(
          (e) => SbpFileEntry(
            path: e.key,
            fileName: e.value.fileName,
            sizeBytes: e.value.bytes.length,
            modifiedAtMs: e.value.modifiedAtMs,
          ),
        )
        .toList()
      ..sort((a, b) => b.modifiedAtMs.compareTo(a.modifiedAtMs));
    return List<SbpFileEntry>.unmodifiable(entries);
  }

  @override
  Future<Uint8List> readSbpFile(String path) async {
    final record = _files[path];
    if (record == null) {
      throw SbpPackException(
        code: SbpFailureCode.packNotFound,
        filePath: path,
        message: '未找到指定的内容包文件：$path。',
      );
    }
    return Uint8List.fromList(record.bytes);
  }

  @override
  Future<String> writeSbpFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  }) async {
    return putSbpFile(
      fileName: fileName,
      bytes: bytes,
      customPath: customPath,
    );
  }
}

/// Parent-facing summary of an installed content pack (builtin or external).
class InstalledPackSummary {
  const InstalledPackSummary({
    required this.packId,
    required this.version,
    required this.editionYear,
    required this.source,
    required this.checksum,
    required this.installedAt,
    required this.title,
    required this.description,
    required this.grades,
    required this.semesters,
    required this.subjects,
    required this.dependencies,
    required this.dependentPackIds,
    this.isMissingLocalFiles = false,
    this.loadError,
    this.unitCount = 0,
    this.dungeonCount = 0,
    this.videoCount = 0,
    this.questionCount = 0,
    this.islandCount = 0,
  });

  final String packId;
  final String version;
  final int editionYear;
  final String source;
  final String checksum;
  final int installedAt;
  final String title;
  final String description;
  final List<int> grades;
  final List<String> semesters;
  final List<String> subjects;
  final List<String> dependencies;
  final List<String> dependentPackIds;

  /// True when `installed_packs` contains this external pack (e.g. after `.sbk`
  /// restore on a new tablet) but local extracted files are not present yet.
  final bool isMissingLocalFiles;

  /// Non-null if local files were corrupted/unreadable and safely skipped.
  final String? loadError;

  final int unitCount;
  final int dungeonCount;
  final int videoCount;
  final int questionCount;
  final int islandCount;

  bool get isBuiltin => source == kBuiltinPackSource;
  bool get canUninstall => !isBuiltin && dependentPackIds.isEmpty;
}

/// Receipt returned after an external `.sbp` pack is verified and atomically
/// installed or upgraded.
class ExternalPackImportResult {
  const ExternalPackImportResult({
    required this.installedPack,
    required this.record,
    required this.wasUpgrade,
    this.previousVersion,
    required this.fileCount,
    required this.totalUncompressedBytes,
  });

  final LoadedContentPack installedPack;
  final InstalledPackRecord record;
  final bool wasUpgrade;
  final String? previousVersion;
  final int fileCount;
  final int totalUncompressedBytes;

  String get packId => installedPack.packId;
  String get version => installedPack.manifest.version;
  int get unitCount => installedPack.units.length;
  int get dungeonCount => installedPack.dungeons.length;
  int get videoCount => installedPack.videos.length;
  int get questionCount => installedPack.questions.length;
  int get islandCount => installedPack.islands.length;
}

/// Startup / reload snapshot of all installed external packs and parent summaries.
class LoadedExternalPacksSnapshot {
  const LoadedExternalPacksSnapshot({
    required this.loadedPacks,
    required this.missingPackIds,
    required this.skippedErrorsByPackId,
    required this.summaries,
  });

  final List<LoadedContentPack> loadedPacks;
  final List<String> missingPackIds;
  final Map<String, String> skippedErrorsByPackId;
  final List<InstalledPackSummary> summaries;
}

/// Cross-platform offline external `.sbp` pack store contract.
abstract class ExternalPackStore {
  SbpFileGateway get fileGateway;

  Future<String> getInstalledPacksRootPath();

  Future<List<SbpFileEntry>> listLocalSbpFiles() => fileGateway.listSbpFiles();

  /// Loads all installed external packs registered in [storage], resolving
  /// dependencies in topological order and safely skipping missing/broken packs.
  Future<LoadedExternalPacksSnapshot> loadInstalledExternalPacks({
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
  });

  /// Convenience loader returning the merged [LoadedContentPack] combining
  /// [builtinPack] with all healthy installed external `.sbp` packs.
  Future<LoadedContentPack> loadMergedContentPack({
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
  });

  /// Executes the full 7-step offline verification pipeline and atomically
  /// installs or upgrades an external `.sbp` archive from raw bytes.
  ///
  /// Throws [SbpPackException] on any integrity, security, dependency, conflict,
  /// builtin-protection, or storage commit failure (rolling back automatically).
  Future<ExternalPackImportResult> importSbpBytes({
    required Uint8List bytes,
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
    int? nowMs,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  });

  /// Reads `.sbp` bytes from [filePath] via [fileGateway] and runs [importSbpBytes].
  Future<ExternalPackImportResult> importSbpFile({
    required String filePath,
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
    int? nowMs,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  });

  /// Safely uninstalls an external pack while forbidding removal of `builtin`
  /// packs or packs still required by another installed pack's `dependencies`.
  ///
  /// NEVER deletes historical child learning progress (`kp_mastery`,
  /// `dungeon_progress`, `mistake_records`, `session_logs`, `inventory_items`,
  /// `story_progress`).
  Future<void> uninstallExternalPack({
    required String packId,
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
    Future<void> Function()? beforeCommitHook,
  });
}

/// Shared pure-Dart verification, topological loading, merge validation, and
/// dependency-guard implementation shared by IO and Web [ExternalPackStore]s.
abstract class BaseExternalPackStore implements ExternalPackStore {
  BaseExternalPackStore({
    SbpArchiveCodec? codec,
    PackParser? parser,
  })  : codec = codec ?? const SbpArchiveCodec(),
        parser = parser ?? const PackParser();

  final SbpArchiveCodec codec;
  final PackParser parser;

  /// Checks whether local extracted files / snapshot exist for [packId].
  Future<bool> hasLocalPackPayload(String packId);

  /// The progress backup restores the installation record separately from
  /// local files. A matching version alone cannot identify the same archive.
  Future<PackAssetSource> openLocalPackSource(
    String packId, {
    required String expectedChecksum,
  });

  /// Atomically writes [decoded] files for [packId] and updates [storage] with
  /// [newRecord], rolling back BOTH local payload and DB metadata on failure.
  ///
  /// Validate the actual persisted location before discarding rollback data.
  Future<LoadedContentPack> persistPackAtomically({
    required Future<LoadedContentPack> Function(PackAssetSource) validate,
    required DecodedSbpArchive decoded,
    required Uint8List archiveBytes,
    required InstalledPackRecord newRecord,
    required InstalledPackRecord? previousRecord,
    required GameStorageBundle storage,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  });

  /// Removes local extracted files / snapshot for [packId] if present.
  Future<void> deleteLocalPackPayload(String packId);

  @override
  Future<List<SbpFileEntry>> listLocalSbpFiles() => fileGateway.listSbpFiles();

  @override
  Future<LoadedExternalPacksSnapshot> loadInstalledExternalPacks({
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
  }) async {
    final allRecords = await storage.profiles.listInstalledPacks();
    final builtinRecord = allRecords
        .where(
          (r) =>
              r.packId == builtinPack.packId || r.source == kBuiltinPackSource,
        )
        .firstOrNull;

    final externalRecords = allRecords
        .where(
          (r) =>
              r.source == kExternalSbpPackSource &&
              r.packId != builtinPack.packId,
        )
        .toList()
      ..sort((a, b) {
        final byTime = a.installedAt.compareTo(b.installedAt);
        return byTime != 0 ? byTime : a.packId.compareTo(b.packId);
      });

    final missingPackIds = <String>[];
    final skippedErrorsByPackId = <String, String>{};
    final candidateSources = <String, PackAssetSource>{};
    final recordByPackId = <String, InstalledPackRecord>{
      for (final rec in externalRecords) rec.packId: rec,
    };

    for (final record in externalRecords) {
      try {
        codec.validateSafePackId(record.packId);
        if (!await hasLocalPackPayload(record.packId)) {
          missingPackIds.add(record.packId);
          continue;
        }
        candidateSources[record.packId] = await openLocalPackSource(
          record.packId,
          expectedChecksum: record.checksum,
        );
      } catch (_) {
        // Decode errors in an individual Web asset or an unreadable directory
        // on Android must not hide other families' installed lessons.
        skippedErrorsByPackId[record.packId] = '无法读取本地内容包，请重新导入。';
      }
    }

    // Multi-pass dependency resolution: parse any pack whose dependencies are
    // already satisfied until fixed point (handles arbitrary dependency chains).
    final loadedById = <String, LoadedContentPack>{};
    final loadedOrder = <LoadedContentPack>[];
    final pendingIds = candidateSources.keys.toList();

    var progressed = true;
    while (progressed && pendingIds.isNotEmpty) {
      progressed = false;
      final remaining = <String>[];

      for (final packId in pendingIds) {
        final source = candidateSources[packId]!;
        final availableDeps = <PackDependencyView>[
          builtinPack,
          ...loadedOrder,
        ];
        try {
          final parsed = await parser.parseFromSource(
            source,
            dependencyPacks: availableDeps,
            packSource: kExternalSbpPackSource,
            verifyReadyAssets: true,
          );
          if (parsed.packId != packId ||
              parsed.manifest.version != recordByPackId[packId]!.version) {
            throw const PackFormatException('本地内容包的标识或版本与安装记录不一致，请重新导入。');
          }
          final loaded = LoadedContentPack.fromParsed(parsed);
          // Ensure this pack does not conflict with already-loaded packs.
          LoadedContentPack.merge(
            builtinPack,
            <LoadedContentPack>[...loadedOrder, loaded],
          );
          loadedById[packId] = loaded;
          loadedOrder.add(loaded);
          progressed = true;
        } on PackFormatException catch (err) {
          if (err.message.contains('Missing required dependency pack')) {
            remaining.add(packId);
          } else {
            skippedErrorsByPackId[packId] = err.message;
          }
        } on PackSecurityException catch (err) {
          skippedErrorsByPackId[packId] = err.message;
        } catch (err) {
          skippedErrorsByPackId[packId] = '$err';
        }
      }

      pendingIds
        ..clear()
        ..addAll(remaining);
    }

    // Any pack left unresolved has a missing or broken dependency.
    for (final unresolvedId in pendingIds) {
      skippedErrorsByPackId[unresolvedId] = '缺少前置依赖内容包，已安全跳过加载。';
    }

    // Compute reverse dependency map for UI uninstall guards.
    final dependentsMap = <String, List<String>>{};
    for (final pack in loadedOrder) {
      for (final dep in pack.manifest.dependencies) {
        dependentsMap.putIfAbsent(dep, () => <String>[]).add(pack.packId);
      }
    }

    final summaries = <InstalledPackSummary>[
      InstalledPackSummary(
        packId: builtinPack.packId,
        version: builtinPack.manifest.version,
        editionYear: builtinPack.manifest.editionYear,
        source: kBuiltinPackSource,
        checksum: builtinRecord?.checksum ?? builtinPack.checksum,
        installedAt: builtinRecord?.installedAt ?? 0,
        title: builtinPack.manifest.title,
        description: builtinPack.manifest.description,
        grades: builtinPack.manifest.grades,
        semesters: builtinPack.manifest.semesters,
        subjects: builtinPack.manifest.subjects,
        dependencies: builtinPack.manifest.dependencies,
        dependentPackIds: List<String>.unmodifiable(
          dependentsMap[builtinPack.packId] ?? const <String>[],
        ),
        unitCount: builtinPack.units.length,
        dungeonCount: builtinPack.dungeons.length,
        videoCount: builtinPack.videos.length,
        questionCount: builtinPack.questions.length,
        islandCount: builtinPack.islands.length,
      ),
    ];

    for (final record in externalRecords) {
      final loaded = loadedById[record.packId];
      if (loaded != null) {
        summaries.add(
          InstalledPackSummary(
            packId: loaded.packId,
            version: loaded.manifest.version,
            editionYear: loaded.manifest.editionYear,
            source: kExternalSbpPackSource,
            checksum: record.checksum,
            installedAt: record.installedAt,
            title: loaded.manifest.title,
            description: loaded.manifest.description,
            grades: loaded.manifest.grades,
            semesters: loaded.manifest.semesters,
            subjects: loaded.manifest.subjects,
            dependencies: loaded.manifest.dependencies,
            dependentPackIds: List<String>.unmodifiable(
              dependentsMap[loaded.packId] ?? const <String>[],
            ),
            unitCount: loaded.units.length,
            dungeonCount: loaded.dungeons.length,
            videoCount: loaded.videos.length,
            questionCount: loaded.questions.length,
            islandCount: loaded.islands.length,
          ),
        );
      } else {
        final isMissing = missingPackIds.contains(record.packId);
        summaries.add(
          InstalledPackSummary(
            packId: record.packId,
            version: record.version,
            editionYear: record.editionYear,
            source: record.source,
            checksum: record.checksum,
            installedAt: record.installedAt,
            title: record.packId,
            description: isMissing
                ? '本地文件缺失（可能来自跨设备备份恢复），请重新导入该 .sbp 内容包。'
                : '内容包校验未通过，已跳过加载。',
            grades: const <int>[],
            semesters: const <String>[],
            subjects: const <String>[],
            dependencies: const <String>[],
            dependentPackIds: const <String>[],
            isMissingLocalFiles: isMissing,
            loadError: skippedErrorsByPackId[record.packId],
          ),
        );
      }
    }

    return LoadedExternalPacksSnapshot(
      loadedPacks: List<LoadedContentPack>.unmodifiable(loadedOrder),
      missingPackIds: List<String>.unmodifiable(missingPackIds),
      skippedErrorsByPackId:
          Map<String, String>.unmodifiable(skippedErrorsByPackId),
      summaries: List<InstalledPackSummary>.unmodifiable(summaries),
    );
  }

  @override
  Future<LoadedContentPack> loadMergedContentPack({
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
  }) async {
    final snapshot = await loadInstalledExternalPacks(
      builtinPack: builtinPack,
      storage: storage,
    );
    return LoadedContentPack.merge(builtinPack, snapshot.loadedPacks);
  }

  @override
  Future<ExternalPackImportResult> importSbpFile({
    required String filePath,
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
    int? nowMs,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  }) async {
    final bytes = await fileGateway.readSbpFile(filePath);
    return importSbpBytes(
      bytes: bytes,
      builtinPack: builtinPack,
      storage: storage,
      nowMs: nowMs,
      beforeCommitHook: beforeCommitHook,
      afterDiskSwapBeforeDbHook: afterDiskSwapBeforeDbHook,
    );
  }

  @override
  Future<ExternalPackImportResult> importSbpBytes({
    required Uint8List bytes,
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
    int? nowMs,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  }) async {
    // Step 1-3: Decode ZIP + Zip-Slip + limits + sbp.checksums.json v1.0 + SHA-256.
    final decoded = codec.decodeAndVerify(bytes);
    final targetPackId = decoded.packId;

    // Step 4: Protect builtin pack from being overwritten.
    final existingRecords = await storage.profiles.listInstalledPacks();
    final existingRecord = existingRecords
        .where((r) => r.packId == targetPackId)
        .firstOrNull;
    if (targetPackId == builtinPack.packId ||
        existingRecord?.source == kBuiltinPackSource) {
      throw SbpPackException(
        code: SbpFailureCode.builtinPackProtected,
        message: '内置启航内容包「$targetPackId」受系统保护，禁止被外部包覆盖。',
      );
    }

    // Load currently installed other external packs (excluding targetPackId on upgrade).
    final currentSnapshot = await loadInstalledExternalPacks(
      builtinPack: builtinPack,
      storage: storage,
    );
    final otherExternals = currentSnapshot.loadedPacks
        .where((p) => p.packId != targetPackId)
        .toList();

    // Step 5: Parse & deep-validate all 9 JSON schemas, cross-refs, DAG, timelines,
    // ready assets, and child-safety guard purely in memory before touching disk.
    final memorySource = MemoryPackAssetSource.fromBytes(
      decoded.filesByPath,
      rootPath: 'memory://staging/$targetPackId',
    );
    final ParsedPackBundle parsed;
    try {
      parsed = await parser.parseFromSource(
        memorySource,
        dependencyPacks: <PackDependencyView>[builtinPack, ...otherExternals],
        packSource: kExternalSbpPackSource,
        verifyReadyAssets: true,
      );
    } on PackSecurityException catch (err) {
      throw SbpPackException(
        code: SbpFailureCode.securityViolation,
        filePath: err.sourceFile,
        message: '内容包未通过儿童安全校验：${err.message}',
        technicalDetail: err.toString(),
      );
    } on PackFormatException catch (err) {
      throw SbpPackException(
        code: SbpFailureCode.contentValidationFailed,
        filePath: err.sourceFile,
        message: '内容包格式、引用或依赖校验失败：${err.message}',
        technicalDetail: err.toString(),
      );
    }

    // Step 6: Verify manifest pack_id & version match sbp.checksums.json.
    if (parsed.manifest.packId != decoded.packId) {
      throw SbpPackException(
        code: SbpFailureCode.packIdMismatch,
        filePath: 'pack.manifest.json',
        message:
            '校验清单中的 pack_id（${decoded.packId}）与 pack.manifest.json（${parsed.manifest.packId}）不一致，已拦截导入。',
      );
    }
    if (parsed.manifest.version != decoded.packVersion) {
      throw SbpPackException(
        code: SbpFailureCode.packVersionMismatch,
        filePath: 'pack.manifest.json',
        message:
            '校验清单中的版本号（${decoded.packVersion}）与 pack.manifest.json（${parsed.manifest.version}）不一致，已拦截导入。',
      );
    }

    // Step 7: Test-merge before touching disk to reject cross-pack ID conflicts.
    final stagedPack = LoadedContentPack.fromParsed(parsed);
    try {
      LoadedContentPack.merge(
        builtinPack,
        <LoadedContentPack>[...otherExternals, stagedPack],
      );
      // A valid replacement can still break an installed lesson by removing
      // an ID. Revalidate direct consumers against the staged version before
      // any disk or metadata changes. Transitive consumers keep the same IDs.
      for (final other in otherExternals) {
        if (!other.manifest.dependencies.contains(targetPackId)) continue;
        await parser.parseFromSource(
          other.primaryLocation.assetSource,
          dependencyPacks: [builtinPack, ...otherExternals, stagedPack],
          packSource: kExternalSbpPackSource,
        );
      }
    } on PackMergeConflictException catch (err) {
      throw SbpPackException(
        code: SbpFailureCode.entityIdConflict,
        message:
            '内容包实体 ID 冲突（${err.entityType}: ${err.entityId} 已存在于「${err.existingPackId}」），已拦截导入。',
        technicalDetail: err.toString(),
      );
    } on PackFormatException catch (err) {
      throw SbpPackException(
        code: SbpFailureCode.contentValidationFailed,
        message: '内容包合并校验失败：${err.message}',
        technicalDetail: err.toString(),
      );
    }

    // Step 8: Atomic install / upgrade with lossless rollback on any error.
    final timestampMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final newRecord = InstalledPackRecord(
      packId: targetPackId,
      version: parsed.manifest.version,
      editionYear: parsed.manifest.editionYear,
      source: kExternalSbpPackSource,
      checksum: decoded.archiveSha256,
      installedAt: timestampMs,
    );

    final livePack = await persistPackAtomically(
      validate: (source) async {
        final live = await parser.parseFromSource(
          source,
          dependencyPacks: [builtinPack, ...otherExternals],
          packSource: kExternalSbpPackSource,
        );
        if (live.packId != targetPackId || live.checksum != parsed.checksum) {
          throw const PackFormatException('安装内容与校验结果不一致。');
        }
        return LoadedContentPack.fromParsed(live);
      },
      decoded: decoded,
      archiveBytes: bytes,
      newRecord: newRecord,
      previousRecord: existingRecord,
      storage: storage,
      beforeCommitHook: beforeCommitHook,
      afterDiskSwapBeforeDbHook: afterDiskSwapBeforeDbHook,
    );

    return ExternalPackImportResult(
      installedPack: livePack,
      record: newRecord,
      wasUpgrade: existingRecord != null,
      previousVersion: existingRecord?.version,
      fileCount: decoded.fileCount,
      totalUncompressedBytes: decoded.totalUncompressedBytes,
    );
  }

  @override
  Future<void> uninstallExternalPack({
    required String packId,
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
    Future<void> Function()? beforeCommitHook,
  }) async {
    codec.validateSafePackId(packId);

    if (packId == builtinPack.packId) {
      throw SbpPackException(
        code: SbpFailureCode.builtinPackProtected,
        message: '内置启航内容包「$packId」不可卸载。',
      );
    }

    final existingRecords = await storage.profiles.listInstalledPacks();
    final record = existingRecords.where((r) => r.packId == packId).firstOrNull;
    if (record != null && record.source == kBuiltinPackSource) {
      throw SbpPackException(
        code: SbpFailureCode.builtinPackProtected,
        message: '内置内容包「$packId」受系统保护，不可卸载。',
      );
    }

    final hasLocal = await hasLocalPackPayload(packId);
    if (record == null && !hasLocal) {
      throw SbpPackException(
        code: SbpFailureCode.packNotFound,
        message: '未找到已安装的外部内容包「$packId」。',
      );
    }

    // Check reverse dependencies across all other installed external packs.
    final snapshot = await loadInstalledExternalPacks(
      builtinPack: builtinPack,
      storage: storage,
    );
    final dependents = <String>[
      for (final other in snapshot.loadedPacks)
        if (other.packId != packId &&
            other.manifest.dependencies.contains(packId))
          other.packId,
    ];
    if (dependents.isNotEmpty) {
      throw SbpPackException(
        code: SbpFailureCode.packHasDependents,
        message:
            '无法卸载「$packId」：以下已安装内容包依赖它（${dependents.join('、')}），请先卸载这些依赖包。',
        technicalDetail: 'dependents=${dependents.join(",")}',
      );
    }

    // Remove installed_packs row ONLY — never delete kp_mastery, dungeon_progress,
    // mistake_records, session_logs, inventory_items, or story_progress!
    if (beforeCommitHook != null) await beforeCommitHook();
    await storage.profiles.deleteInstalledPack(packId);
    try {
      await deleteLocalPackPayload(packId);
    } catch (error) {
      if (record != null) await storage.profiles.upsertInstalledPack(record);
      throw SbpPackException(
        code: SbpFailureCode.storageUnavailable,
        message: '未能移除本地文件，已保留安装记录，请稍后重试。',
        technicalDetail: '$error',
      );
    }
  }
}
