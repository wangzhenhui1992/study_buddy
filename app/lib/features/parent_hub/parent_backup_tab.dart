import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup/backup_documents.dart';
import '../../data/backup/backup_service_contract.dart';
import '../../domain/backup/backup_models.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

/// Parent-only .sbk backups. Quick copies stay inside the app; the device
/// picker handles removable copies without adding them to the quick list.
class ParentBackupTab extends ConsumerStatefulWidget {
  const ParentBackupTab({
    super.key,
    required this.gameState,
    this.pickDocument = pickBackupDocument,
    this.saveDocument = saveBackupDocument,
  });

  final AppGameState gameState;
  final PickBackupDocument pickDocument;
  final SaveBackupDocument saveDocument;

  @override
  ConsumerState<ParentBackupTab> createState() => _ParentBackupTabState();
}

enum _Operation { quick, saveAs, pick, restore }

class _ParentBackupTabState extends ConsumerState<ParentBackupTab> {
  final _manualPath = TextEditingController();
  final _scroll = ScrollController();
  List<BackupFileEntry> _backups = const [];
  bool _refreshing = false;
  _Operation? _operation;
  ({String text, bool error})? _notice;
  // Keep only the receipt. The archive itself can be many MiB.
  ({String name, int size, String digest})? _receipt;

  bool get _busy => _operation != null;
  GameSessionController get _controller =>
      ref.read(gameSessionControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshBackups());
    });
  }

  @override
  void dispose() {
    _manualPath.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _authorized(ParentGateToken? original) {
    if (!mounted ||
        original == null ||
        !identical(original, ref.read(parentGateTokenProvider))) {
      return false;
    }
    final gate = ref.read(parentGateTokenProvider.notifier);
    if (gate.hasValidToken()) return true;
    gate.revoke();
    return false;
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() => _notice = (text: message, error: error));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _refreshBackups() async {
    final session = ref.read(parentGateTokenProvider);
    if (_refreshing || !_authorized(session)) return;
    setState(() => _refreshing = true);
    try {
      final list = await _controller.listLocalBackups();
      if (_authorized(session)) setState(() => _backups = list);
    } catch (_) {
      if (_authorized(session)) _notify('无法读取快速备份列表，请稍后刷新。', error: true);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _run(
    _Operation op,
    Future<void> Function(bool Function() authorized) action,
  ) async {
    final session = ref.read(parentGateTokenProvider);
    bool authorized() => _authorized(session);
    if (_busy || !authorized()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _operation = op;
      _notice = null;
      _receipt = null;
    });
    try {
      // The Web file picker must run in the initiating tap, before any await.
      await action(authorized);
    } on BackupException catch (error) {
      if (!authorized()) return;
      final reason = error.code == BackupFailureCode.incompatibleStorageFormat
          ? 'Android 与浏览器的存储格式不同，请使用同一平台导出的备份。'
          : error.message;
      final restoring = op == _Operation.restore || op == _Operation.pick;
      _notify(restoring ? '$reason 原有学习档案完整无损。' : reason, error: true);
    } catch (_) {
      if (authorized()) _notify('操作未完成。请检查文件与本机剩余空间后重试。', error: true);
    } finally {
      if (mounted) setState(() => _operation = null);
    }
  }

  Future<void> _export({required bool external}) =>
      _run(external ? _Operation.saveAs : _Operation.quick, (authorized) async {
        final backup = await _controller.exportBackup(
          saveToFile: !external,
          authorized: authorized,
        );
        if (!authorized()) return;
        final name = external
            ? await widget.saveDocument(backup, authorized)
            : backup.savedFilePath?.split('/').last ?? backup.suggestedFileName;
        if (name == null || !authorized()) return;
        final hash = backup.manifest.filesSha256.values.first;
        _receipt = (
          name: name,
          size: backup.bytes.length,
          digest: hash.length <= 24
              ? hash
              : '${hash.substring(0, 12)}…${hash.substring(hash.length - 12)}',
        );
        if (external) {
          _notify(
            kIsWeb
                ? '已请求下载。请在浏览器下载列表中确认 .sbk 文件已保存。'
                : '已另存到设备。卸载或更换签名前，请确认文件仍在所选文件夹内。',
          );
        } else {
          _notify(kIsWeb ? '已创建临时快速备份。请在刷新页面前另存到设备。' : '已创建应用内快速备份。卸载前请另存到设备。');
          await _refreshBackups();
        }
      });

  Future<void> _pick() => _run(_Operation.pick, (authorized) async {
    final picked = await widget.pickDocument(authorized);
    if (picked == null || !authorized()) return;
    checkBackupDocument(picked.name, picked.bytes.length);
    if (!await _confirm(picked.name) || !authorized()) return;
    final restored = await _controller.restoreBackupBytes(
      picked.bytes,
      authorized: authorized,
    );
    if (!authorized()) return;
    _afterRestore(restored, renewAccess: true);
  });

  Future<void> _restoreLocal(String path, String name) =>
      _run(_Operation.restore, (authorized) async {
        final trimmed = path.trim();
        if (trimmed.isEmpty) {
          _notify('请输入本地 .sbk 备份文件路径。', error: true);
          return;
        }
        checkBackupDocument(trimmed, 0);
        if (!await _confirm(name) || !authorized()) return;
        final oldPin = widget.gameState.settings?.pinHash;
        final restored = await _controller.restoreBackupFromFile(
          trimmed,
          authorized: authorized,
        );
        if (!authorized()) return;
        final newPin = ref
            .read(gameSessionControllerProvider)
            .valueOrNull
            ?.settings
            ?.pinHash;
        _afterRestore(
          restored,
          renewAccess:
              newPin != oldPin || !_backups.any((file) => file.path == trimmed),
        );
      });

  Future<bool> _confirm(String label) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const ValueKey('parent_backup_confirm_dialog'),
          scrollable: true,
          title: const Text('恢复这个备份？'),
          content: SizedBox(
            width: 432,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _bold,
                ),
                const SizedBox(height: 12),
                const Text(
                  '恢复会替换当前学习记录和家长设置。请确认已保存需要保留的进度。'
                  '系统会先校验 SHA-256 和版本。校验不通过时将保留原档案。',
                  style: _caption,
                ),
                const SizedBox(height: 8),
                const Text('仅支持同平台恢复。外部课程及视频需要在恢复后重新安装。', style: _caption),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('parent_backup_confirm_cancel_btn'),
              style: TextButton.styleFrom(minimumSize: const Size(96, 56)),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            FilledButton(
              key: const ValueKey('parent_backup_confirm_ok_btn'),
              style: FilledButton.styleFrom(minimumSize: const Size(128, 56)),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('确认恢复'),
            ),
          ],
        ),
      ) ??
      false;

  void _afterRestore(
    BackupRestoreResult restored, {
    required bool renewAccess,
  }) {
    _manualPath.clear();
    const reminder = '如缺少课程，请到家长中心的「内容包管理」重新安装。';
    if (renewAccess) {
      // The restored family may use a different PIN. Do not carry the old
      // family's authorization into that profile. The app-level messenger
      // survives the route guard taking us back to the island.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 8),
          content: Text(
            '学习档案已恢复，家长身份需重新验证。$reminder',
            key: ValueKey('parent_backup_status_banner'),
          ),
        ),
      );
      ref.read(parentGateTokenProvider.notifier).revoke();
      return;
    }
    final summary = restored.manifest.profileSummary;
    _notify('已通过 SHA-256 校验并原子还原「${summary.nickname}」的档案。$reminder');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(parentGateTokenProvider);
    if (session == null || !session.isValidAt(ref.read(clockProvider)())) {
      return const Center(child: Text('请返回冒险，重新验证家长身份。'));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 820;
        final device = _deviceCard();
        final private = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _quickCard(),
            if (!kIsWeb) ...[const SizedBox(height: 16), _manualCard()],
          ],
        );
        return SingleChildScrollView(
          key: const ValueKey('parent_backup_scroll'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_notice case final notice?) ...[
                _banner(notice.text, notice.error),
                const SizedBox(height: 12),
              ],
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 10, child: device),
                    const SizedBox(width: 16),
                    Expanded(flex: 11, child: private),
                  ],
                )
              else ...[
                device,
                const SizedBox(height: 16),
                private,
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _deviceCard() => _card(
    title: '带走学习档案',
    icon: Icons.folder_open_rounded,
    children: [
      Text(
        '「${widget.gameState.profile?.nickname ?? '当前档案'}」的 .sbk 文件包含学习记录、养成进度和家长设置，不含课程与视频文件。',
        style: _caption,
      ),
      const SizedBox(height: 14),
      _button(
        id: 'save_as_btn',
        icon: Icons.download_rounded,
        label: _operation == _Operation.saveAs ? '准备备份中…' : '另存到设备',
        action: () => _export(external: true),
      ),
      const SizedBox(height: 12),
      _button(
        id: 'pick_btn',
        icon: Icons.file_open_rounded,
        label: _operation == _Operation.pick ? '正在处理备份…' : '从设备恢复',
        action: _pick,
        secondary: true,
      ),
      const SizedBox(height: 14),
      const Text(
        kIsWeb
            ? '清除浏览器数据前，请先下载并保管好备份。网页备份仅供网页端恢复。'
            : '卸载应用或更换签名前，请将备份另存到“下载”等应用外文件夹。安卓备份仅供安卓端恢复。',
        style: _caption,
      ),
      if (_receipt case final receipt?) ...[
        const Divider(height: 26, color: StudyBuddyColors.warmSand),
        Text(
          '${receipt.name} · ${_formatBytes(receipt.size)}',
          key: const ValueKey('parent_backup_export_summary'),
          style: _bold,
        ),
        const SizedBox(height: 6),
        Text(
          'SHA-256  ${receipt.digest}',
          key: const ValueKey('parent_backup_export_sha256'),
          style: _caption,
        ),
      ],
    ],
  );

  Widget _quickCard() => _card(
    key: const ValueKey('parent_backup_list_card'),
    title: kIsWeb ? '本页快速备份' : '应用内快速备份',
    icon: Icons.history_rounded,
    trailing: IconButton(
      key: const ValueKey('parent_backup_refresh_btn'),
      tooltip: '刷新备份列表',
      style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
      onPressed: _busy || _refreshing ? null : _refreshBackups,
      icon: const Icon(Icons.refresh_rounded),
    ),
    children: [
      const Text(
        kIsWeb
            ? '仅在当前页面打开时可用。刷新或关闭页面后，快速备份会丢失。'
            : '在本机随时回到之前的进度。卸载应用或清除应用数据时，快速备份会一起移除。',
        style: _caption,
      ),
      const SizedBox(height: 14),
      _button(
        id: 'export_btn',
        icon: Icons.inventory_2_rounded,
        label: _operation == _Operation.quick ? '备份中…' : '创建快速备份',
        action: () => _export(external: false),
        secondary: true,
      ),
      if (_backups.isEmpty) ...[
        const SizedBox(height: 16),
        Text(_refreshing ? '正在读取备份…' : '还没有快速备份。', style: _caption),
      ],
      for (final (index, entry) in _backups.indexed) ...[
        const Divider(height: 26, color: StudyBuddyColors.warmSand),
        Row(
          key: ValueKey('parent_backup_entry_$index'),
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_formatTimestamp(entry.modifiedAtMs), style: _bold),
                  Text(
                    '${entry.fileName} · ${_formatBytes(entry.sizeBytes)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _caption.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              key: ValueKey('parent_backup_restore_entry_$index'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(80, 56)),
              onPressed: _busy
                  ? null
                  : () => _restoreLocal(entry.path, entry.fileName),
              child: const Text('恢复'),
            ),
          ],
        ),
      ],
    ],
  );

  Widget _manualCard() => _card(
    title: '按本地路径恢复',
    icon: Icons.folder_copy_rounded,
    children: [
      const Text('仅适用于应用可读取的本机路径。其他文件请使用“从设备恢复”。', style: _caption),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('parent_backup_manual_path_input'),
        controller: _manualPath,
        enabled: !_busy,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(
          labelText: '本地 .sbk 文件路径',
          constraints: BoxConstraints(minHeight: 56),
        ),
      ),
      const SizedBox(height: 12),
      _button(
        id: 'manual_restore_btn',
        icon: Icons.verified_user_rounded,
        label: '验证并恢复',
        action: () => _restoreLocal(_manualPath.text, _manualPath.text.trim()),
        secondary: true,
      ),
    ],
  );

  Widget _card({
    Key? key,
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) => Card(
    key: key,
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
              Expanded(child: Text(title, style: _bold.copyWith(fontSize: 18))),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );

  Widget _button({
    required String id,
    required IconData icon,
    required String label,
    required VoidCallback action,
    bool secondary = false,
  }) => TactileGameButton(
    key: ValueKey('parent_backup_$id'),
    onPressed: _busy ? null : action,
    debounceDuration: Duration.zero,
    backgroundColor: secondary
        ? StudyBuddyColors.creamCanvas
        : StudyBuddyColors.forestEmerald,
    shadowColor: secondary
        ? StudyBuddyColors.outlineWarm
        : StudyBuddyColors.forestDeep,
    foregroundColor: secondary ? StudyBuddyColors.inkPrimary : Colors.white,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 21),
        const SizedBox(width: 10),
        Flexible(child: Text(label)),
      ],
    ),
  );

  Widget _banner(String message, bool error) {
    final color = error
        ? StudyBuddyColors.gentleRetryText
        : StudyBuddyColors.forestDeep;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey(
          error ? 'parent_backup_error_banner' : 'parent_backup_status_banner',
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
              child: Text(message, style: _bold.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }

  static const _bold = TextStyle(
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

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KiB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
  }

  String _formatTimestamp(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
        '${two(dt.hour)}:${two(dt.minute)}';
  }
}
