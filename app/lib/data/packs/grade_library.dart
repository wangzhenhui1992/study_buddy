import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../../domain/sbp/sbp.dart';
import 'external_pack_store_contract.dart';

/// Read-only catalogue metadata. Lessons enter the game only after import.
class GradeEdition {
  GradeEdition._(Map<String, dynamic> entry)
    : packId = entry['pack_id'] as String,
      grade = entry['grade'] as int,
      title = entry['title'] as String,
      description = (entry['description'] as String?) ?? '',
      version = entry['version'] as String,
      units = entry['units'] as int,
      questions = entry['questions'] as int,
      size = entry['size_bytes'] as int,
      digest = entry['sha256'] as String {
    if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+){1,6}$').hasMatch(packId) ||
        entry['file'] != file ||
        title.trim().isEmpty ||
        grade < 1 ||
        grade > 5 ||
        units <= 0 ||
        questions < 4 * units ||
        size <= 0 ||
        size > SbpArchiveCodec.kMaxTotalUncompressedBytes ||
        !RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+$').hasMatch(version) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('年级课程目录有误。');
    }
  }

  final String packId;
  final int grade;
  final String title;
  final String description;
  final String version;
  final int units;
  final int questions;
  final int size;
  final String digest;

  String get file => '$packId.sbp';

  InstalledPackSummary? installedIn(Iterable<InstalledPackSummary> packs) =>
      packs
          .where(
            (p) =>
                p.packId == packId &&
                !p.isMissingLocalFiles &&
                p.loadError == null,
          )
          .firstOrNull;

  bool matches(InstalledPackSummary pack) =>
      pack.packId == packId &&
      pack.version == version &&
      pack.checksum == 'sha256:$digest';
}

class GradeLibrary {
  GradeLibrary({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  static const _root = 'assets/grade_library';

  Future<List<GradeEdition>> readIndex() async {
    final data = jsonDecode(await _bundle.loadString('$_root/catalog.json'));
    if (data is! Map || data['schema_version'] != 1 || data['packs'] is! List) {
      throw const FormatException('无法识别年级课程目录。');
    }
    final result =
        (data['packs'] as List)
            .cast<Map<String, dynamic>>()
            .map(GradeEdition._)
            .toList()
          ..sort((a, b) => a.grade.compareTo(b.grade));
    if (result.length != 5 ||
        result.map((e) => e.grade).toSet().length != result.length ||
        result.map((e) => e.packId).toSet().length != result.length) {
      throw const FormatException('年级课程目录重复或不完整。');
    }
    return List.unmodifiable(result);
  }

  Future<Uint8List> readVerified(GradeEdition edition) async {
    final data = await _bundle.load('$_root/${edition.file}');
    final bytes = Uint8List.sublistView(data);
    if (bytes.length != edition.size ||
        sha256.convert(bytes).toString() != edition.digest) {
      throw const FormatException('课程与目录摘要不一致。');
    }
    final decoded = const SbpArchiveCodec().decodeAndVerify(bytes);
    if (decoded.packId != edition.packId ||
        decoded.packVersion != edition.version) {
      throw const FormatException('课程编号或版本与目录不一致。');
    }
    return bytes;
  }
}
