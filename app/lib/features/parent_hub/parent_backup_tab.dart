import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup/backup_service_contract.dart';
import '../../domain/backup/backup_models.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

/// Tab 3 of [ParentHubScreen]: 100% offline `.sbk` ZIP + SHA-256 export,
/// local backup listing, and 6-step atomic restore with confirmation & lossless
/// rollback reporting.
class ParentBackupTab extends ConsumerStatefulWidget {
  const ParentBackupTab({
    super.key,
    required this.gameState,
  });

  final AppGameState gameState;

  @override
  ConsumerState<ParentBackupTab> createState() => _ParentBackupTabState();
}

class _ParentBackupTabState extends ConsumerState<ParentBackupTab> {
  final TextEditingController _manualPathController = TextEditingController();

  List<BackupFileEntry> _backups = const <BackupFileEntry>[];
  bool _isLoadingList = false;
  bool _isBusy = false;

  BackupExportResult? _lastExport;
  String? _successMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_refreshBackups());
      }
    });
  }

  @override
  void dispose() {
    _manualPathController.dispose();
    super.dispose();
  }

  Future<void> _refreshBackups() async {
    if (_isLoadingList) {
      return;
    }
    setState(() {
      _isLoadingList = true;
    });
    try {
      final list = await ref
          .read(gameSessionControllerProvider.notifier)
          .listLocalBackups();
      if (!mounted) {
        return;
      }
      setState(() {
        _backups = list;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = '读取本地备份列表时遇到问题：$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingList = false;
        });
      }
    }
  }

  Future<void> _handleExportBackup() async {
    if (_isBusy) {
      return;
    }
    setState(() {
      _isBusy = true;
      _successMessage = null;
      _errorMessage = null;
    });
    try {
      final exported = await ref
          .read(gameSessionControllerProvider.notifier)
          .exportBackupToFile();
      if (!mounted) {
        return;
      }
      setState(() {
        _lastExport = exported;
        _successMessage = '离线备份导出成功！已生成带 SHA-256 校验摘要的 .sbk 文件。';
      });
      await _refreshBackups();
    } on BackupException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = '导出本地备份失败，请重试：$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _promptAndRestore({
    required String filePath,
    required String displayLabel,
  }) async {
    final trimmed = filePath.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _errorMessage = '请先输入或选择一个本地 .sbk 备份文件路径。';
        _successMessage = null;
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const ValueKey<String>('parent_backup_confirm_dialog'),
        backgroundColor: StudyBuddyColors.warmPaper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(
            color: StudyBuddyColors.outlineWarm,
            width: 2.5,
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(
                      Icons.restore_rounded,
                      size: 28,
                      color: StudyBuddyColors.forestEmerald,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '确认原子还原本地备份？',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '即将还原：$displayLabel',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '还原前系统会依次校验防路径穿越、清单与 SHA-256 完整性及版本兼容性；若备份文件损坏或被篡改，将自动拦截并完整保留当前数据零损坏。',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: StudyBuddyColors.inkSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TactileGameButton(
                        key: const ValueKey<String>(
                          'parent_backup_confirm_cancel_btn',
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        backgroundColor: StudyBuddyColors.softParchment,
                        shadowColor: StudyBuddyColors.outlineWarm,
                        foregroundColor: StudyBuddyColors.inkSecondary,
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TactileGameButton(
                        key: const ValueKey<String>(
                          'parent_backup_confirm_ok_btn',
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        backgroundColor: StudyBuddyColors.forestEmerald,
                        shadowColor: StudyBuddyColors.forestDeep,
                        child: const Text('确认原子还原'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    await _executeRestore(trimmed);
  }

  Future<void> _executeRestore(String filePath) async {
    if (_isBusy) {
      return;
    }
    setState(() {
      _isBusy = true;
      _successMessage = null;
      _errorMessage = null;
    });
    try {
      final restored = await ref
          .read(gameSessionControllerProvider.notifier)
          .restoreBackupFromFile(filePath);
      if (!mounted) {
        return;
      }
      final summary = restored.manifest.profileSummary;
      final migrationNote = restored.wasMigrated
          ? '（已自动从 v${restored.migratedFromDbVersion} 升级至 v${restored.currentDbVersion}）'
          : '';
      setState(() {
        _successMessage =
            '备份已通过 SHA-256 验真并原子还原：${summary.nickname} · Lv.${summary.level} · 星尘 ${summary.stardust}$migrationNote';
      });
      await _refreshBackups();
    } on BackupException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = '${error.message} 原有本地学习档案完整无损，未做任何改动。';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = '还原备份失败（原数据零损坏）：$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.gameState.profile;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        return SingleChildScrollView(
          key: const ValueKey<String>('parent_backup_scroll'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_successMessage != null) ...<Widget>[
                _buildBanner(
                  key: const ValueKey<String>('parent_backup_status_banner'),
                  message: _successMessage!,
                  isError: false,
                ),
                const SizedBox(height: 12),
              ],
              if (_errorMessage != null) ...<Widget>[
                _buildBanner(
                  key: const ValueKey<String>('parent_backup_error_banner'),
                  message: _errorMessage!,
                  isError: true,
                ),
                const SizedBox(height: 12),
              ],
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 10,
                      child: Column(
                        children: <Widget>[
                          _buildExportCard(profile?.nickname ?? '当前档案'),
                          const SizedBox(height: 16),
                          _buildManualRestoreCard(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 11,
                      child: _buildLocalBackupListCard(),
                    ),
                  ],
                )
              else ...<Widget>[
                _buildExportCard(profile?.nickname ?? '当前档案'),
                const SizedBox(height: 16),
                _buildLocalBackupListCard(),
                const SizedBox(height: 16),
                _buildManualRestoreCard(),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildBanner({
    required Key key,
    required String message,
    required bool isError,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isError
            ? StudyBuddyColors.gentleRetryBg
            : StudyBuddyColors.forestSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isError
              ? StudyBuddyColors.gentleRetryBorder
              : StudyBuddyColors.forestLeaf,
          width: 2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            isError ? Icons.gpp_bad_rounded : Icons.verified_rounded,
            color: isError
                ? StudyBuddyColors.gentleRetryText
                : StudyBuddyColors.forestEmerald,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: isError
                    ? StudyBuddyColors.gentleRetryText
                    : StudyBuddyColors.forestDeep,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportCard(String nickname) {
    final lastExport = _lastExport;
    final digest = lastExport == null || lastExport.manifest.filesSha256.isEmpty
        ? null
        : lastExport.manifest.filesSha256.values.first;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.inventory_2_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 24,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  '离线 .sbk 全量备份导出',
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '将「$nickname」的 14 项成长档案（含宠物进化、5 槽位装备、错题进度、打卡休息卡与家长配置）打包为纯本地 .sbk 压缩快照，全程 100% 离线、绝不上传云端。',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: StudyBuddyColors.inkSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: TactileGameButton(
              key: const ValueKey<String>('parent_backup_export_btn'),
              onPressed: _isBusy ? null : _handleExportBackup,
              backgroundColor: StudyBuddyColors.forestEmerald,
              shadowColor: StudyBuddyColors.forestDeep,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    _isBusy
                        ? Icons.hourglass_top_rounded
                        : Icons.download_done_rounded,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(_isBusy ? '正在打包导出...' : '一键导出 .sbk 本地备份'),
                ],
              ),
            ),
          ),
          if (lastExport != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              key: const ValueKey<String>('parent_backup_export_summary'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: StudyBuddyColors.creamCanvas,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: StudyBuddyColors.forestLeaf,
                  width: 1.6,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    '最近导出回执',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '文件名：${lastExport.suggestedFileName}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                  if (lastExport.savedFilePath != null)
                    Text(
                      '保存路径：${lastExport.savedFilePath}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  Text(
                    '文件大小：${_formatBytes(lastExport.bytes.length)} · 档案：${lastExport.manifest.profileSummary.nickname} (Lv.${lastExport.manifest.profileSummary.level})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                  if (digest != null)
                    Text(
                      'SHA-256：${_shortenHash(digest)}',
                      key: const ValueKey<String>('parent_backup_export_sha256'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocalBackupListCard() {
    return Container(
      key: const ValueKey<String>('parent_backup_list_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.folder_zip_rounded,
                color: StudyBuddyColors.skyDeep,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '本机已有 .sbk 备份文件',
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('parent_backup_refresh_btn'),
                onPressed: _isLoadingList || _isBusy ? null : _refreshBackups,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, StudyBuddyColors.minButtonHeight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  side: const BorderSide(
                    color: StudyBuddyColors.outlineWarm,
                    width: 1.8,
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text(
                  '刷新列表',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingList && _backups.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  '正在扫描本地备份目录...',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                ),
              ),
            )
          else if (_backups.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: StudyBuddyColors.creamCanvas,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Text(
                '当前备份目录还没有 .sbk 文件。点击左侧「一键导出 .sbk 本地备份」即可生成首份离线守护快照。',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: StudyBuddyColors.inkSecondary,
                  height: 1.45,
                ),
              ),
            )
          else
            for (var i = 0; i < _backups.length; i++) ...<Widget>[
              _buildBackupEntryRow(index: i, entry: _backups[i]),
              if (i < _backups.length - 1) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildBackupEntryRow({
    required int index,
    required BackupFileEntry entry,
  }) {
    return Container(
      key: ValueKey<String>('parent_backup_entry_$index'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 1.5),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.description_rounded,
            color: StudyBuddyColors.barkBrown,
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_formatTimestamp(entry.modifiedAtMs)} · ${_formatBytes(entry.sizeBytes)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TactileGameButton(
            key: ValueKey<String>('parent_backup_restore_entry_$index'),
            onPressed: _isBusy
                ? null
                : () => _promptAndRestore(
                      filePath: entry.path,
                      displayLabel: entry.fileName,
                    ),
            backgroundColor: StudyBuddyColors.skyBlue,
            shadowColor: StudyBuddyColors.skyDeep,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: const Text('还原此备份', style: TextStyle(fontSize: 14.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildManualRestoreCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.file_open_rounded,
                color: StudyBuddyColors.starlightDeep,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '指定本地 .sbk 文件路径恢复',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            '若您从另一台平板拷贝了 .sbk 备份文件到本地目录，可在此输入完整文件路径进行 SHA-256 验真还原。',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('parent_backup_manual_path_input'),
            controller: _manualPathController,
            decoration: const InputDecoration(
              labelText: '本地 .sbk 文件路径',
              hintText: '例如 /storage/emulated/0/Download/study_buddy_backup.sbk',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TactileGameButton(
              key: const ValueKey<String>('parent_backup_manual_restore_btn'),
              onPressed: _isBusy
                  ? null
                  : () => _promptAndRestore(
                        filePath: _manualPathController.text,
                        displayLabel: _manualPathController.text.trim(),
                      ),
              backgroundColor: StudyBuddyColors.starlightGold,
              shadowColor: StudyBuddyColors.starlightDeep,
              foregroundColor: StudyBuddyColors.inkPrimary,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.verified_user_rounded, size: 20),
                  SizedBox(width: 8),
                  Text('验证并还原路径备份'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024.0;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    return '${(kb / 1024.0).toStringAsFixed(2)} MB';
  }

  String _formatTimestamp(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  String _shortenHash(String hex) {
    if (hex.length <= 24) {
      return hex;
    }
    return '${hex.substring(0, 12)}...${hex.substring(hex.length - 12)}';
  }
}
