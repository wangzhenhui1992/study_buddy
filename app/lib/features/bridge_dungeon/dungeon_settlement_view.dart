import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Celebratory dungeon clear settlement view displaying:
/// - Animated 1-3 golden stars
/// - Avatar XP progress bar & level-up celebration
/// - Stardust & companion bond earned
/// - Item & forging material drops resolved from `LoadedContentPack`
/// - Newly unlocked map nodes highlight
/// - Seamless continuation into `victory_story_id` or back to island map
class DungeonSettlementView extends StatelessWidget {
  const DungeonSettlementView({
    super.key,
    required this.dungeon,
    required this.pack,
    required this.profile,
    required this.companionId,
    required this.evolutionStage,
    required this.result,
    required this.onReplayVictoryVoice,
    required this.onContinue,
    this.showVictoryStory = true,
  });

  final Dungeon dungeon;
  final LoadedContentPack pack;
  final ChildProfile profile;
  final String companionId;
  final int evolutionStage;
  final DungeonSettlementPersistenceResult result;
  final VoidCallback onReplayVictoryVoice;
  final VoidCallback onContinue;
  final bool showVictoryStory;

  @override
  Widget build(BuildContext context) {
    final settlement = result.settlement;
    final xpUpdate = result.xpUpdate;
    final xpTarget = xpUpdate.xpToNextLevel;
    final xpFraction =
        xpTarget <= 0 ? 1.0 : (xpUpdate.profile.xp / xpTarget).clamp(0.0, 1.0);
    final victoryStoryId = settlement.victoryStoryId;
    final hasVictoryStory = showVictoryStory &&
        victoryStoryId != null &&
        pack.storiesById.containsKey(victoryStoryId);
    final islandTitle = pack.islandForGrade(profile.grade)?.title ?? '星光群岛';

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.all(compact ? 14 : 22),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: Container(
                        key: const ValueKey<String>('dungeon_settlement_card'),
                        padding: EdgeInsets.all(compact ? 16 : 24),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.warmPaper,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: StudyBuddyColors.starlightGold,
                            width: 3,
                          ),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: StudyBuddyColors.warmSand,
                              offset: Offset(0, 6),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildStarsAndHeader(
                              starsEarned: settlement.starsEarned,
                              leveledUp: xpUpdate.leveledUp,
                              newLevel: xpUpdate.newLevel,
                              compact: compact,
                            ),
                            SizedBox(height: compact ? 10 : 16),
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  // Left: Companion victory cheer + XP & currency gains
                                  Expanded(
                                    flex: 10,
                                    child: _buildGrowthSummaryCard(
                                      xpFraction: xpFraction,
                                      xpTarget: xpTarget,
                                      compact: compact,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  // Right: Rewards, forging materials & newly unlocked nodes
                                  Expanded(
                                    flex: 11,
                                    child: _buildDropsAndUnlocksCard(
                                      compact: compact,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: compact ? 12 : 16),
                            Row(
                              children: <Widget>[
                                VoiceSpeakerButton(
                                  key: const ValueKey<String>(
                                    'settlement_victory_voice_btn',
                                  ),
                                  label: '再听祝贺',
                                  onPressed: onReplayVictoryVoice,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TactileGameButton(
                                    key: const ValueKey<String>(
                                      'settlement_continue_btn',
                                    ),
                                    onPressed: onContinue,
                                    minHeight: 62,
                                    backgroundColor: hasVictoryStory
                                        ? StudyBuddyColors.warmCoral
                                        : StudyBuddyColors.forestEmerald,
                                    shadowColor: hasVictoryStory
                                        ? StudyBuddyColors.coralDeep
                                        : StudyBuddyColors.forestDeep,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          hasVictoryStory
                                              ? Icons.auto_stories_rounded
                                              : Icons.map_rounded,
                                          size: 26,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          hasVictoryStory
                                              ? '观看胜利故事'
                                              : '返回$islandTitle',
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const StarlightBurstOverlay(burstNonce: 1, includeHearts: true),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStarsAndHeader({
    required int starsEarned,
    required bool leveledUp,
    required int newLevel,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${dungeon.title} · 通关成功！',
                style: TextStyle(
                  fontSize: compact ? 22 : 26,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              if (leveledUp)
                Container(
                  key: const ValueKey<String>('settlement_level_up_badge'),
                  margin: const EdgeInsets.only(top: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.starlightSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: StudyBuddyColors.starlightGold,
                      width: 2,
                    ),
                  ),
                  child: Text(
                    '升级啦！冒险家 Lv.$newLevel',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.starlightDeep,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var star = 1; star <= 3; star++)
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.4, end: 1.0),
                duration: Duration(milliseconds: 220 + star * 110),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(
                    star <= starsEarned
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    key: ValueKey<String>('settlement_star_$star'),
                    size: compact ? 44 : 52,
                    color: star <= starsEarned
                        ? StudyBuddyColors.starlightGold
                        : StudyBuddyColors.outlineWarm,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildGrowthSummaryCard({
    required double xpFraction,
    required int xpTarget,
    required bool compact,
  }) {
    final settlement = result.settlement;
    final xpUpdate = result.xpUpdate;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                CompanionIllustration(
                  companionId: companionId,
                  expression: CompanionExpression.celebrate,
                  evolutionStage: evolutionStage,
                  size: compact ? 88 : 108,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: StudyBuddyColors.warmPaper,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: StudyBuddyColors.outlineWarm,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      dungeon.companionDialogue.victory.text,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkPrimary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Text(
                  'Lv.${xpUpdate.newLevel}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.forestEmerald,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: xpFraction),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 14,
                          backgroundColor: StudyBuddyColors.softParchment,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            StudyBuddyColors.forestLeaf,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '+${settlement.xpEarned} XP',
                  key: const ValueKey<String>('settlement_xp_earned'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.forestDeep,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                _RewardPill(
                  key: const ValueKey<String>('settlement_stardust_earned'),
                  icon: Icons.auto_awesome_rounded,
                  iconColor: StudyBuddyColors.starlightDeep,
                  bgColor: StudyBuddyColors.starlightSoft,
                  label: '星尘 +${settlement.stardustEarned}',
                ),
                _RewardPill(
                  key: const ValueKey<String>('settlement_bond_earned'),
                  icon: Icons.favorite_rounded,
                  iconColor: StudyBuddyColors.warmCoral,
                  bgColor: StudyBuddyColors.coralSoft,
                  label: '伙伴亲密度 +${settlement.companionBondEarned}',
                ),
                _RewardPill(
                  icon: Icons.check_circle_rounded,
                  iconColor: StudyBuddyColors.forestEmerald,
                  bgColor: StudyBuddyColors.forestSoft,
                  label:
                      '首答 ${settlement.firstAttemptCorrectCount}/${settlement.totalQuestions}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropsAndUnlocksCard({required bool compact}) {
    final drops = result.settlement.itemDrops.entries.toList();
    final newlyUnlocked = result.newlyUnlockedDungeonIds;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            '宝箱收获与锻造材料',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: <Widget>[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    for (final entry in drops)
                      _buildDropChip(entry.key, entry.value),
                  ],
                ),
                if (newlyUnlocked.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    key: const ValueKey<String>('settlement_unlocked_banner'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: StudyBuddyColors.forestSoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: StudyBuddyColors.forestLeaf,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.lock_open_rounded,
                          color: StudyBuddyColors.forestEmerald,
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '迷雾消散！新景点已解锁：${newlyUnlocked.map((id) => pack.dungeonsById[id]?.title ?? id).join('、')}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: StudyBuddyColors.forestDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropChip(String rewardId, int qty) {
    final item = pack.rewardsById[rewardId];
    final displayName = item?.name ?? rewardId;

    return Container(
      key: ValueKey<String>('settlement_drop_$rewardId'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PackArtworkView(
            mediaRef: item?.visual,
            fallbackKey: rewardId,
            packRootPath: pack.packRoot,
            packLocation: pack.locationForReward(rewardId),
            width: 36,
            height: 36,
            borderRadius: 10,
          ),
          const SizedBox(width: 8),
          Text(
            '$displayName ×$qty',
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardPill extends StatelessWidget {
  const _RewardPill({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
