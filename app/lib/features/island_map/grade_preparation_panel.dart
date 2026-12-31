import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../domain/pack_models/pack_models.dart';
import '../parent_hub/parent_gate_dialog.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'island_switcher.dart';

/// Show only catalogue metadata here. Reading or installing a course still
/// belongs to the verified parent session in the content manager.
class GradePreparationPanel extends ConsumerWidget {
  const GradePreparationPanel({
    super.key,
    required this.game,
    required this.openCourses,
  });

  final AppGameState game;
  final VoidCallback openCourses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = game.profile!;
    final catalog = ref.watch(gradeEditionsProvider);
    final edition = catalog.valueOrNull
        ?.where((item) => item.grade == profile.grade)
        .firstOrNull;
    final islands = game.allIslands;
    final compact = MediaQuery.sizeOf(context).height < 650;

    return Container(
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: CustomPaint(
              painter: const StorybookScenePainter(sceneKey: 'harbor'),
              child: LayoutBuilder(
                builder: (_, box) => Align(
                  alignment: const Alignment(-0.55, -0.15),
                  child: CompanionIllustration(
                    companionId: profile.activeCompanionId,
                    expression: CompanionExpression.encourage,
                    evolutionStage:
                        game.activeCompanionState?.evolutionStage ?? 1,
                    equippedPetGearId: game.activePetGearId,
                    size: math.min(box.maxWidth * 0.57, box.maxHeight * 0.59),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(compact ? 20 : 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '准备 ${profile.grade} 年级课程',
                      style: TextStyle(
                        fontSize: compact ? 30 : 36,
                        height: 1.25,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (edition != null)
                      Text(
                        '${edition.title} · ${edition.units} 课',
                        style: const TextStyle(
                          color: StudyBuddyColors.forestDeep,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      catalog.hasError
                          ? '课程目录暂时打不开。请家长重新读取或从本机导入。'
                          : '课程已随应用提供，无需联网。\n请家长验证后，点「安装课程」就能出发！',
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.55,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                    SizedBox(height: compact ? 18 : 26),
                    ParentGateLongPressButton(
                      key: const ValueKey('island_parent_gate_btn'),
                      label: '家长长按 2 秒安装',
                      tooltip: '长按 2 秒，验证后选择本地课程',
                      prominent: true,
                      minSize: 64,
                      backgroundColor: StudyBuddyColors.starlightGold,
                      foregroundColor: StudyBuddyColors.barkDeep,
                      onLongPressCompleted: openCourses,
                    ),
                    SizedBox(height: compact ? 16 : 24),
                    Wrap(
                      spacing: StudyBuddyColors.minTouchSpacing,
                      runSpacing: StudyBuddyColors.minTouchSpacing,
                      children: [
                        if (islands.length == 1)
                          TactileGameButton(
                            key: const ValueKey('grade_trial_btn'),
                            backgroundColor: StudyBuddyColors.skySoft,
                            foregroundColor: StudyBuddyColors.inkPrimary,
                            shadowColor: StudyBuddyColors.skyBlue,
                            onPressed: () => ref
                                .read(gameSessionControllerProvider.notifier)
                                .selectIsland(islands.single.islandId),
                            child: Text('先体验 ${islands.single.grade} 年级'),
                          )
                        else if (islands.length > 1)
                          IslandSwitcher(gameState: game),
                        if (game.mistakes.isNotEmpty)
                          TactileGameButton(
                            key: const ValueKey('island_dock_mistakes_btn'),
                            backgroundColor: StudyBuddyColors.lavenderTint,
                            foregroundColor: StudyBuddyColors.inkPrimary,
                            shadowColor: StudyBuddyColors.lavenderSoft,
                            onPressed: () => context.go(AppRoutes.mistakes),
                            child: const Text('错题清雾站'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
