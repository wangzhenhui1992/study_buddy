import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'parent_backup_tab.dart';
import 'parent_packs_tab.dart';
import 'parent_report_tab.dart';
import 'parent_settings_tab.dart';

/// Active tab inside [ParentHubScreen].
enum ParentHubTab {
  settings,
  report,
  backup,
  packs,
}

/// Parent Guardian Center (`/parent`) protected by [ParentGateDialog] & the
/// `/parent` router token guard.
///
/// Features 4 large landscape-friendly tabs (`>= 56dp` targets):
/// 1. 配置中心 ([ParentSettingsTab])
/// 2. 本地学情报告 ([ParentReportTab])
/// 3. 离线 `.sbk` 备份与恢复 ([ParentBackupTab])
/// 4. 离线 `.sbp` 内容包管理 ([ParentPacksTab])
///
/// Revokes [parentGateTokenProvider] on exit so children cannot press Back
/// to re-enter parent settings without passing Parent Gate again.
class ParentHubScreen extends ConsumerStatefulWidget {
  const ParentHubScreen({
    super.key,
    this.initialTab = ParentHubTab.settings,
    this.onExit,
  });

  final ParentHubTab initialTab;

  /// Optional custom exit callback (defaults to navigating back to `/island`).
  final VoidCallback? onExit;

  @override
  ConsumerState<ParentHubScreen> createState() => _ParentHubScreenState();
}

class _ParentHubScreenState extends ConsumerState<ParentHubScreen> {
  late ParentHubTab _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  void _handleExit() {
    // Immediately revoke the Parent Gate token on exit to prevent back-reentry.
    ref.read(parentGateTokenProvider.notifier).revoke();
    final customExit = widget.onExit;
    if (customExit != null) {
      customExit();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.island);
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ref.read(parentGateTokenProvider.notifier).revoke();
        }
      },
      child: Scaffold(
        key: const ValueKey<String>('parent_hub_screen'),
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: SafeArea(
          child: asyncState.when(
            loading: () => const Center(
              child: CircularProgressIndicator(
                color: StudyBuddyColors.forestEmerald,
              ),
            ),
            error: (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: StudyBuddyColors.warmCoral,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '加载家长中心时遇到一点小状况：$error',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    TactileGameButton(
                      onPressed: _handleExit,
                      child: const Text('返回冒险'),
                    ),
                  ],
                ),
              ),
            ),
            data: (gameState) {
              final profile = gameState.profile;
              return Column(
                children: <Widget>[
                  _buildTopBar(
                    profileNickname: profile?.nickname,
                    grade: profile?.grade,
                    semester: profile?.semester,
                    level: profile?.level,
                  ),
                  Expanded(
                    child: switch (_activeTab) {
                      ParentHubTab.settings =>
                        ParentSettingsTab(gameState: gameState),
                      ParentHubTab.report =>
                        ParentReportTab(gameState: gameState),
                      ParentHubTab.backup =>
                        ParentBackupTab(gameState: gameState),
                      ParentHubTab.packs =>
                        ParentPacksTab(gameState: gameState),
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({
    String? profileNickname,
    int? grade,
    String? semester,
    int? level,
  }) {
    final semText = semester == 's2' ? '下学期' : '上学期';
    final profileSummary = profileNickname == null
        ? '离线家庭守护模式'
        : '$profileNickname · ${grade ?? 1}年级$semText · Lv.${level ?? 1}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 1080 &&
            MediaQuery.textScalerOf(context).scale(15) <= 19;
        final narrow = constraints.maxWidth < 640;
        final backButton = TactileGameButton(
          key: const ValueKey<String>('parent_hub_back_btn'),
          onPressed: _handleExit,
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.outlineWarm,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.arrow_back_rounded, size: 20),
              SizedBox(width: 6),
              Text('返回冒险', style: TextStyle(fontSize: 15)),
            ],
          ),
        );

        final titleBlock = Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: StudyBuddyColors.forestSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: StudyBuddyColors.forestLeaf,
                  width: 1.8,
                ),
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 24,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    '家长守护中心',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                  Text(
                    profileSummary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        final tabsRow = Row(
          mainAxisSize: isWide ? MainAxisSize.min : MainAxisSize.max,
          children: <Widget>[
            _buildTabButton(
              tab: ParentHubTab.settings,
              key: const ValueKey<String>('parent_hub_tab_settings'),
              icon: Icons.tune_rounded,
              label: '配置中心',
              expand: !isWide,
              narrow: narrow,
            ),
            const SizedBox(width: 10),
            _buildTabButton(
              tab: ParentHubTab.report,
              key: const ValueKey<String>('parent_hub_tab_report'),
              icon: Icons.insights_rounded,
              label: '学情报告',
              expand: !isWide,
              narrow: narrow,
            ),
            const SizedBox(width: 10),
            _buildTabButton(
              tab: ParentHubTab.backup,
              key: const ValueKey<String>('parent_hub_tab_backup'),
              icon: Icons.inventory_2_rounded,
              label: '离线备份',
              expand: !isWide,
              narrow: narrow,
            ),
            const SizedBox(width: 10),
            _buildTabButton(
              tab: ParentHubTab.packs,
              key: const ValueKey<String>('parent_hub_tab_packs'),
              icon: Icons.library_books_rounded,
              label: '内容包管理',
              expand: !isWide,
              narrow: narrow,
            ),
          ],
        );

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: StudyBuddyColors.warmPaper,
            border: Border(
              bottom: BorderSide(
                color: StudyBuddyColors.outlineWarm,
                width: 2,
              ),
            ),
          ),
          child: isWide
              ? Row(
                  children: <Widget>[
                    backButton,
                    const SizedBox(width: 14),
                    Expanded(child: titleBlock),
                    const SizedBox(width: 12),
                    tabsRow,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        backButton,
                        const SizedBox(width: 12),
                        Expanded(child: titleBlock),
                      ],
                    ),
                    const SizedBox(height: 10),
                    tabsRow,
                  ],
                ),
        );
      },
    );
  }

  Widget _buildTabButton({
    required ParentHubTab tab,
    required Key key,
    required IconData icon,
    required String label,
    required bool expand,
    required bool narrow,
  }) {
    final selected = _activeTab == tab;
    final button = TactileGameButton(
      key: key,
      onPressed: () {
        if (_activeTab != tab) {
          setState(() {
            _activeTab = tab;
          });
        }
      },
      debounceDuration: Duration.zero,
      minHeight: StudyBuddyColors.minButtonHeight,
      backgroundColor: selected
          ? StudyBuddyColors.forestEmerald
          : StudyBuddyColors.creamCanvas,
      shadowColor: selected
          ? StudyBuddyColors.forestDeep
          : StudyBuddyColors.outlineWarm,
      foregroundColor: selected ? Colors.white : StudyBuddyColors.inkPrimary,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 4 : 16, vertical: 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!narrow) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 6),
            ],
            Text(label, style: const TextStyle(fontSize: 15)),
          ],
        ),
      ),
    );

    final tabButton = Semantics(selected: selected, child: button);
    return expand ? Expanded(child: tabButton) : tabButton;
  }
}
