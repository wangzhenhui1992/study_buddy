import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/dungeon/dungeon.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import 'boss_beam_battle_stage_canvas.dart';
import 'bubble_sorting_stage_canvas.dart';
import 'magic_kitchen_stage_canvas.dart';
import 'standard_adventure_stage_canvas.dart';
import 'treasure_hunt_stage_canvas.dart';

/// Strategy-dispatched factory constructing the upper game-mode stage canvas
/// strictly from `dungeon.gameMode?.kind` (zero hardcoded dungeon IDs).
class GameModeStageFactory {
  const GameModeStageFactory._();

  static Widget buildStage({
    required PlaySessionState session,
    required String companionId,
    required int evolutionStage,
    required int sparkleNonce,
    String? packRootPath,
    PackLocation? packLocation,
    String? equippedPetGearId,
  }) {
    final modeKind = session.dungeon.gameMode?.kind;
    switch (modeKind) {
      case 'bridge_builder':
        return KeyedSubtree(
          key: const ValueKey<String>('stage_bridge_builder'),
          child: MagicBridgeStageCanvas(
            totalPlanks: session.totalQuestions,
            builtPlanks: session.solvedCount,
            companionId: companionId,
            companionExpression: session.companionExpression,
            evolutionStage: evolutionStage,
            sparkleNonce: sparkleNonce,
          ),
        );
      case 'magic_kitchen':
        return MagicKitchenStageCanvas(
          totalSteps: session.totalQuestions,
          completedSteps: session.solvedCount,
          companionId: companionId,
          companionExpression: session.companionExpression,
          evolutionStage: evolutionStage,
          sparkleNonce: sparkleNonce,
        );
      case 'bubble_sorting':
        return BubbleSortingStageCanvas(
          totalSteps: session.totalQuestions,
          completedSteps: session.solvedCount,
          companionId: companionId,
          companionExpression: session.companionExpression,
          evolutionStage: evolutionStage,
          sparkleNonce: sparkleNonce,
        );
      case 'boss_beam_battle':
        final bossState = session.bossState ??
            const BossBattleFsm().start(
              bossConfig: session.dungeon.bossConfig ??
                  BossConfig(
                    bossName: session.dungeon.title,
                    bossVisual: const MediaRef(
                      path: 'assets/images/boss_default.webp',
                      altText: '趣味守关大王',
                      status: 'planned',
                    ),
                    shieldPoints: session.totalQuestions,
                    helperSkillAllowed: true,
                  ),
            );
        final bossVisual = session.dungeon.bossConfig?.bossVisual ??
            const MediaRef(
              path: 'assets/images/boss_default.webp',
              altText: '趣味守关大王',
              status: 'planned',
            );
        return BossBeamBattleStageCanvas(
          bossState: bossState,
          companionId: companionId,
          companionExpression: session.companionExpression,
          evolutionStage: evolutionStage,
          equippedPetGearId: equippedPetGearId,
          bossVisual: bossVisual,
          packRootPath: packRootPath,
          packLocation: packLocation,
          sparkleNonce: sparkleNonce,
        );
      case 'treasure_hunt':
        return TreasureHuntStageCanvas(
          totalSteps: session.totalQuestions,
          completedSteps: session.solvedCount,
          companionId: companionId,
          companionExpression: session.companionExpression,
          evolutionStage: evolutionStage,
          sparkleNonce: sparkleNonce,
        );
      default:
        return StandardAdventureStageCanvas(
          totalSteps: session.totalQuestions,
          completedSteps: session.solvedCount,
          companionId: companionId,
          companionExpression: session.companionExpression,
          evolutionStage: evolutionStage,
          sparkleNonce: sparkleNonce,
          titleBadge: session.isMistakeReviewSession ? '迷雾清扫' : '星光闯关',
        );
    }
  }

  /// Mode-aware progress unit suffix for the top bar (preserves M1 exact
  /// `'块木板'` wording for `bridge_builder`).
  static String progressLabel(PlaySessionState session) {
    final done = session.solvedCount;
    final total = session.totalQuestions;
    switch (session.dungeon.gameMode?.kind) {
      case 'bridge_builder':
        return '$done/$total 块木板';
      case 'magic_kitchen':
        return '$done/$total 勺果酱';
      case 'bubble_sorting':
        return '$done/$total 个泡泡';
      case 'boss_beam_battle':
        final shields = session.bossState?.shieldsBroken ?? done;
        final maxShields = session.bossState?.maxShieldPoints ?? total;
        return '破盾 $shields/$maxShields';
      case 'treasure_hunt':
        return '$done/$total 步星迹';
      default:
        return '$done/$total 颗星';
    }
  }

  static String nextStepCta(PlaySessionState session, {required bool isLast}) {
    switch (session.dungeon.gameMode?.kind) {
      case 'bridge_builder':
        return isLast ? '打开对岸宝箱' : '下一块木板';
      case 'magic_kitchen':
        return isLast ? '驱散迷雾领奖' : '下一勺彩虹果酱';
      case 'bubble_sorting':
        return isLast ? '完成环保大冒险' : '下一个分类泡泡';
      case 'boss_beam_battle':
        return isLast ? '开启大王宝箱' : '继续发射射线';
      case 'treasure_hunt':
        return isLast ? '打开星空宝箱' : '点亮下一颗星';
      default:
        return isLast ? '领取冒险奖励' : '下一道挑战';
    }
  }

  static String fillBlankSubmitLabel(String? modeKind) {
    switch (modeKind) {
      case 'bridge_builder':
        return '放上木板';
      case 'magic_kitchen':
        return '投入魔法锅';
      case 'boss_beam_battle':
        return '发射射线';
      default:
        return '填好确认';
    }
  }

  static String continueDialogLabel(String? modeKind) {
    switch (modeKind) {
      case 'bridge_builder':
        return '继续修桥';
      case 'magic_kitchen':
        return '继续熬果酱';
      case 'bubble_sorting':
        return '继续分泡泡';
      case 'boss_beam_battle':
        return '继续破盾';
      case 'treasure_hunt':
        return '继续寻宝';
      default:
        return '继续挑战';
    }
  }
}
