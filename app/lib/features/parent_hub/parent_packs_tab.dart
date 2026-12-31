import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/packs/external_pack_store_contract.dart';
import '../../data/packs/grade_library.dart';
import '../../data/packs/sbp_picker.dart';
import '../../domain/sbp/sbp.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'grade_library_shelf.dart';

/// Parent-only offline library for verified, locally installed lesson packs.
class ParentPacksTab extends ConsumerStatefulWidget {
  const ParentPacksTab({
    super.key,
    required this.gameState,
    this.pickFile = pickLocalSbp,
  });

  final AppGameState gameState;
  final Future<Uint8List?> Function() pickFile;

  @override
  ConsumerState<ParentPacksTab> createState() => _ParentPacksTabState();
}

class _ParentPacksTabState extends ConsumerState<ParentPacksTab> {
  final _path = TextEditingController();
  final _scroll = ScrollController();
  List<SbpFileEntry> _files = const [];
  String? _inbox;
  String? _scanError;
  String? _progress;
  bool _scanning = false;
  ({String message, bool error})? _notice;

  bool get _busy => _progress != null;
  GameSessionController get _controller =>
      ref.read(gameSessionControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Browser file picks must originate from a tap. There is no readable
    // directory (or usable filesystem path) to present in the Web build.
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_scan());
      });
    }
  }

  @override
  void dispose() {
    _path.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // A picker or confirmation may outlive the original parent session.
  bool _authorized({ParentGateToken? session}) {
    final gate = ref.read(parentGateTokenProvider.notifier);
    if (!gate.hasValidToken()) {
      gate.revoke();
      return false;
    }
    return session == null ||
        identical(session, ref.read(parentGateTokenProvider));
  }

  Future<void> _scan() async {
    if (_scanning || _busy || !_authorized()) return;
    setState(() {
      _scanning = true;
      _scanError = null;
    });
    try {
      final (path, files) = await (
        _controller.getSbpInboxDirectoryPath(),
        _controller.listLocalSbpFiles(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _inbox = path;
        _files = files;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _inbox = null;
        _files = const [];
        _scanError = '暂时无法读取收件箱。请重试，或直接选择本机文件。';
      });
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() => _notice = (message: message, error: error));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _run(String label, Future<String?> Function() action) async {
    if (_busy || !_authorized()) return;
    final session = ref.read(parentGateTokenProvider);
    bool stillAuthorized() => mounted && _authorized(session: session);
    FocusScope.of(context).unfocus();
    setState(() {
      _progress = label;
      _notice = null;
    });
    try {
      final message = await action();
      if (message != null && stillAuthorized()) _notify(message);
    } on SbpPackException catch (error) {
      if (stillAuthorized()) _notify(_failureMessage(error), error: true);
    } catch (_) {
      if (stillAuthorized()) {
        _notify('操作未完成。请检查本机文件和剩余空间，然后重试。', error: true);
      }
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _installGrade(GradeEdition book) => _run('等待家长确认…', () async {
    final installed = book.installedIn(widget.gameState.installedPacks);
    if (installed != null) {
      final updating = book.isUpdateFor(installed);
      final repairing = book.isRepairFor(installed);
      final newer =
          (compareCourseVersions(installed.version, book.version) ?? 0) > 0;
      final details = repairing
          ? '将重新安装随应用提供的 v${book.version} 课程。'
          : installed.version == book.version
          ? '两个版本号相同，但文件内容不同。'
          : '当前为 v${installed.version}，随应用提供的是 v${book.version}。';
      if (!await _confirmChange(
        title: repairing
            ? '修复${book.grade}年级课程？'
            : updating
            ? '更新${book.grade}年级课程？'
            : '切换到随应用提供的课程？',
        body:
            '「${book.title}」'
            '${installed.loadError != null ? '暂时无法加载。若缺少前置内容，可先补装后重试。' : '已有其他版本。'}'
            '$details\n\n'
            '${newer ? '本机课程版本更高，切回旧版可能暂时看不到部分课程。' : ''}'
            '将替换当前课程文件，保留学习记录。请保留原文件，以便需要时装回。',
        confirm: repairing
            ? '确认修复'
            : updating
            ? '确认更新'
            : '确认切换',
      )) {
        return null;
      }
    }
    setState(() => _progress = '正在安装年级课程…');
    try {
      return _receipt(
        await _controller.installGradeEdition(
          book,
          replacingChecksum: installed?.checksum,
        ),
      );
    } on FormatException {
      _notify('课程文件与本机目录不符，未安装。请检查应用版本。', error: true);
      return null;
    }
  });

  Future<void> _chooseFile() => _run('正在选择本机文件…', () async {
    final session = ref.read(parentGateTokenProvider);
    final bytes = await widget.pickFile();
    if (bytes == null || !mounted || !_authorized(session: session)) {
      return null;
    }
    setState(() => _progress = '正在校验内容…');
    return _receipt(await _controller.importExternalSbpBytes(bytes));
  });

  Future<void> _importPath(String raw) => _run('正在校验内容…', () async {
    final path = raw.trim();
    // A gateway can provide a private inbox namespace. Outside that inbox
    // accept only local file paths, never network shares or URL schemes.
    final inInbox = _inbox != null && path.startsWith('$_inbox/');
    if (path.isEmpty ||
        !path.toLowerCase().endsWith('.sbp') ||
        path.contains('\u0000') ||
        path.startsWith('//') ||
        path.startsWith(r'\\') ||
        (!inInbox && RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(path))) {
      throw const SbpPackException(
        code: SbpFailureCode.invalidArchive,
        message: '请输入本机 .sbp 内容包的完整路径，或点“选择本机文件”。',
      );
    }
    final receipt = await _controller.importExternalSbpFile(path);
    if (mounted) _path.clear();
    return _receipt(receipt);
  });

  String _receipt(ExternalPackImportResult receipt) {
    final title = receipt.installedPack.manifest.title;
    final upgrading =
        (compareCourseVersions(
              receipt.version,
              receipt.previousVersion ?? '',
            ) ??
            0) >
        0;
    final change = !receipt.wasUpgrade
        ? '已安装「$title」 · v${receipt.version}'
        : receipt.previousVersion == receipt.version
        ? '已重新安装「$title」 · v${receipt.version}'
        : '${upgrading ? '已更新' : '已切换'}「$title」 · v${receipt.previousVersion} → v${receipt.version}';
    return '$change\nSHA-256 校验通过 · ${receipt.fileCount} 个文件 · '
        '${receipt.unitCount} 个单元 · ${receipt.dungeonCount} 个副本 · '
        '${receipt.videoCount} 节微课';
  }

  Future<bool> _confirmChange({
    required String title,
    required String body,
    required String confirm,
  }) async {
    final session = ref.read(parentGateTokenProvider);
    if (session == null || !_authorized(session: session)) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('parent_packs_confirm_dialog'),
        scrollable: true,
        title: Text(title),
        content: SizedBox(width: 400, child: Text(body)),
        actions: [
          TextButton(
            key: const ValueKey('parent_packs_confirm_cancel_btn'),
            style: TextButton.styleFrom(minimumSize: const Size(96, 56)),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('parent_packs_confirm_ok_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: StudyBuddyColors.barkBrown,
              minimumSize: const Size(112, 56),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirm),
          ),
        ],
      ),
    );
    return confirmed == true && mounted && _authorized(session: session);
  }

  Future<void> _remove(InstalledPackSummary pack) async {
    if (_busy || !pack.canUninstall || !_authorized()) return;
    final confirmed = await _confirmChange(
      title: '确认卸载内容包？',
      body:
          '卸载「${pack.title}」后，相关的副本与微课会从冒险地图和剧场移除。'
          '孩子的学习记录、错题和已获得的奖励都会保留。\n\n'
          '重新导入同一内容包后，可以接着学习。',
      confirm: '确认卸载',
    );
    if (!confirmed || !mounted) return;
    await _run('正在卸载内容包…', () async {
      await _controller.uninstallExternalPack(pack.packId);
      return '已卸载「${pack.title}」。学习进度和已获得的奖励均已保留。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(parentGateTokenProvider);
    if (session == null || !session.isValidAt(ref.read(clockProvider)())) {
      return const Center(child: Text('请返回冒险，重新验证家长身份。'));
    }

    final editions = {
      for (final edition
          in ref.watch(gradeEditionsProvider).valueOrNull ??
              const <GradeEdition>[])
        edition.packId: edition,
    };
    final library = _section(
      title: '已安装的内容包',
      icon: Icons.auto_stories_rounded,
      trailing: Text(
        '共 ${widget.gameState.installedPacks.length} 个',
        style: _caption,
      ),
      children: [
        for (final pack in widget.gameState.installedPacks) ...[
          const Divider(height: 26, color: StudyBuddyColors.warmSand),
          _packRow(pack, editions[pack.packId]),
        ],
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 820;
        final importing = _importSection();
        return SingleChildScrollView(
          key: const ValueKey('parent_packs_scroll'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_notice case final notice?) ...[
                _banner(notice.message, error: notice.error),
                const SizedBox(height: 12),
              ],
              GradeLibraryShelf(
                game: widget.gameState,
                busy: _busy,
                install: _installGrade,
              ),
              const SizedBox(height: 14),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 11, child: library),
                    const SizedBox(width: 16),
                    Expanded(flex: 10, child: importing),
                  ],
                )
              else ...[
                importing,
                const SizedBox(height: 16),
                library,
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _importSection() => _section(
    title: '离线导入',
    icon: Icons.folder_open_rounded,
    children: [
      const SizedBox(height: 12),
      const Text(
        '请选择可信的 .sbp 文件并核对版本。校验通过后会自动安装，替换同编号的课程文件。学习记录会保留。',
        style: _caption,
      ),
      const SizedBox(height: 14),
      TactileGameButton(
        key: const ValueKey('parent_packs_picker_btn'),
        onPressed: _busy ? null : _chooseFile,
        debounceDuration: Duration.zero,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_busy ? Icons.hourglass_top_rounded : Icons.file_open_rounded),
            const SizedBox(width: 10),
            Flexible(child: Text(_progress ?? '选择本机文件')),
          ],
        ),
      ),
      if (kIsWeb) ...[
        const SizedBox(height: 16),
        const Text(
          '浏览器空间有限，建议选择较小的内容包。清除网站数据会移除本地内容，请保留原始文件。',
          style: _caption,
        ),
      ] else ...[
        const SizedBox(height: 14),
        _pathImport(),
        const Divider(height: 28, color: StudyBuddyColors.warmSand),
        Row(
          children: [
            const Expanded(child: Text('本地收件箱', style: _title)),
            OutlinedButton.icon(
              key: const ValueKey('parent_packs_scan_btn'),
              onPressed: _busy || _scanning ? null : _scan,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: Text(_scanning ? '扫描中' : '重新扫描'),
              style: _outline(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_scanError case final message?)
          Text(
            message,
            style: _caption.copyWith(color: StudyBuddyColors.gentleRetryText),
          )
        else if (!_scanning && _files.isEmpty)
          const Text('暂未发现 .sbp 文件，复制到下方目录后可重新扫描。', style: _caption),
        if (_inbox case final path?)
          SelectableText(path, style: _caption.copyWith(fontSize: 13)),
        for (var i = 0; i < _files.length; i++) ...[
          const SizedBox(height: 12),
          _fileRow(i),
        ],
      ],
    ],
  );

  Widget _pathImport() {
    final field = TextField(
      key: const ValueKey('parent_packs_manual_path_input'),
      controller: _path,
      enabled: !_busy,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      onSubmitted: _importPath,
      style: const TextStyle(fontSize: 15),
      decoration: const InputDecoration(
        labelText: '或输入 .sbp 文件路径',
        constraints: BoxConstraints(minHeight: 56),
      ),
    );
    final submit = OutlinedButton(
      key: const ValueKey('parent_packs_manual_import_btn'),
      onPressed: _busy ? null : () => _importPath(_path.text),
      style: _outline(),
      child: const Text('验证并导入'),
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 320
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [field, const SizedBox(height: 12), submit],
            )
          : Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: 12),
                submit,
              ],
            ),
    );
  }

  Widget _fileRow(int index) {
    final entry = _files[index];
    return Row(
      children: [
        const Icon(
          Icons.folder_zip_rounded,
          color: StudyBuddyColors.starlightDeep,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.fileName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _body,
              ),
              Text(
                '${_size(entry.sizeBytes)} · ${_when(entry.modifiedAtMs)}',
                style: _caption,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          key: ValueKey('parent_packs_import_entry_$index'),
          onPressed: _busy || _scanning ? null : () => _importPath(entry.path),
          style: _outline(),
          child: const Text('验证并导入'),
        ),
      ],
    );
  }

  Widget _packRow(InstalledPackSummary pack, GradeEdition? edition) {
    final missing = pack.isMissingLocalFiles || pack.loadError != null;
    final action = pack.isMissingLocalFiles
        ? '安装课程'
        : edition?.isRepairFor(pack) == true
        ? '修复课程'
        : '切换版本';
    final subjects = pack.subjects
        .map((code) => CurriculumMetadataStyle.subjectMeta(code).label)
        .join('、');
    final grades = pack.grades.join('、');
    final semester = switch (pack.semesters.singleOrNull) {
      's1' => '上学期',
      's2' => '下学期',
      _ => '',
    };
    return Row(
      key: ValueKey('parent_packs_installed_${pack.packId}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _bookIcon(pack, missing),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                missing && edition != null ? edition.title : pack.title,
                style: _body,
              ),
              const SizedBox(height: 5),
              Text(
                [
                  'v${pack.version}',
                  if (grades.isNotEmpty) '$grades 年级$semester',
                  if (subjects.isNotEmpty) subjects,
                ].join(' · '),
                style: _caption,
              ),
              const SizedBox(height: 5),
              if (missing)
                Text(
                  edition != null
                      ? '${pack.isMissingLocalFiles ? '本地文件缺失' : '课程未能加载'}，'
                            '请在上方选择相应年级并点「$action」。'
                      : pack.isMissingLocalFiles
                      ? '本地文件缺失，请重新导入对应的 .sbp 文件。'
                      : '内容未能加载。请补齐前置包或重新导入。',
                  style: _caption.copyWith(
                    color: StudyBuddyColors.gentleRetryText,
                  ),
                )
              else
                Text(
                  '${pack.unitCount} 个单元 · ${pack.questionCount} 道题 · '
                  '${pack.dungeonCount} 个副本 · ${pack.videoCount} 节微课',
                  style: _caption,
                ),
              const SizedBox(height: 10),
              if (pack.isBuiltin)
                const Text(
                  '系统内置 · 不可卸载',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.forestDeep,
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '安装于 ${_when(pack.installedAt)}',
                        style: _caption,
                      ),
                    ),
                    if (pack.canUninstall) ...[
                      const SizedBox(width: 12),
                      OutlinedButton(
                        key: ValueKey('parent_packs_uninstall_${pack.packId}'),
                        onPressed: _busy ? null : () => _remove(pack),
                        style: _outline(color: StudyBuddyColors.barkBrown),
                        child: const Text('卸载'),
                      ),
                    ],
                  ],
                ),
                if (!pack.canUninstall)
                  Text('请先卸载依赖此包的「${_dependentNames(pack)}」。', style: _caption),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _dependentNames(InstalledPackSummary pack) {
    final titles = {
      for (final item in widget.gameState.installedPacks)
        item.packId: item.title,
    };
    return pack.dependentPackIds.map((id) => titles[id] ?? id).join('」「');
  }

  Widget _bookIcon(InstalledPackSummary pack, bool missing) {
    final background = missing
        ? StudyBuddyColors.gentleRetryBg
        : pack.isBuiltin
        ? StudyBuddyColors.forestSoft
        : StudyBuddyColors.lavenderTint;
    final color = missing
        ? StudyBuddyColors.gentleRetryText
        : pack.isBuiltin
        ? StudyBuddyColors.forestDeep
        : StudyBuddyColors.lavenderDeep;
    return Container(
      width: 48,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(6),
          right: Radius.circular(12),
        ),
        color: background,
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Icon(
        missing
            ? Icons.report_gmailerrorred_rounded
            : pack.isBuiltin
            ? Icons.park_rounded
            : Icons.landscape_rounded,
        color: color,
        size: 28,
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 25, color: StudyBuddyColors.forestDeep),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: _title)),
              ?trailing,
            ],
          ),
          ...children,
        ],
      ),
    ),
  );

  Widget _banner(String message, {required bool error}) {
    final color = error
        ? StudyBuddyColors.gentleRetryText
        : StudyBuddyColors.forestDeep;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey(
          error ? 'parent_packs_error_banner' : 'parent_packs_status_banner',
        ),
        decoration: BoxDecoration(
          color: error
              ? StudyBuddyColors.gentleRetryBg
              : StudyBuddyColors.forestSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: error
                ? StudyBuddyColors.gentleRetryBorder
                : StudyBuddyColors.forestLeaf,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              error ? Icons.shield_outlined : Icons.verified_rounded,
              color: color,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: _body.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }

  static ButtonStyle _outline({Color color = StudyBuddyColors.forestDeep}) =>
      OutlinedButton.styleFrom(
        minimumSize: const Size(56, 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        foregroundColor: color,
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: const BorderSide(color: StudyBuddyColors.outlineWarm, width: 1.6),
      );

  static const _title = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w900,
    color: StudyBuddyColors.inkPrimary,
  );
  static const _body = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: StudyBuddyColors.inkPrimary,
    height: 1.4,
  );
  static const _caption = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: StudyBuddyColors.inkSecondary,
    height: 1.5,
  );
}

String _when(int milliseconds) {
  final DateTime date;
  try {
    date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  } on ArgumentError {
    // Older backup metadata may contain an out-of-range timestamp.
    return '时间未知';
  }
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)} '
      '${two(date.hour)}:${two(date.minute)}';
}

String _size(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KiB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
}

// Codec messages are localized. The parser and child-safety guards include
// English diagnostics and untrusted content, so translate their known reasons.
String _failureMessage(SbpPackException error) {
  final message = error.message;
  switch (error.code) {
    case SbpFailureCode.contentValidationFailed:
      final dependency = RegExp(
        r'Missing required dependency pack "([a-z0-9_-]{3,64})"',
      ).firstMatch(message);
      if (dependency != null) {
        return '缺少前置内容包「${dependency[1]}」，请先导入后重试。';
      }
      if (message.contains('asset')) return '缺少必要的本地媒体文件，无法导入。';
      return '内容格式或关联关系校验失败，请重新获取完整的内容包。';
    case SbpFailureCode.securityViolation:
      final lower = message.toLowerCase();
      if (lower.contains('external url')) return '检测到禁止的外部链接，已拦截导入。';
      if (lower.contains('hint')) return '题目提示不符合分级要求或提前透露答案，已拦截导入。';
      if (lower.contains('path')) return '检测到不安全的文件路径，已拦截导入。';
      if (lower.contains('forge')) return '锻造规则不符合儿童保护要求，已拦截导入。';
      if (lower.contains('commercial') || lower.contains('shop')) {
        return '检测到商业诱导或不合规的商城设置，已拦截导入。';
      }
      return '内容未通过儿童安全校验，已拦截导入。';
    case SbpFailureCode.checksumMismatch:
      return 'SHA-256 校验失败，文件可能已损坏或被篡改。请重新获取完整的内容包。';
    case SbpFailureCode.packNotFound:
      return '未找到指定内容包，请核对本机路径或重新选择文件。';
    default:
      return message;
  }
}
