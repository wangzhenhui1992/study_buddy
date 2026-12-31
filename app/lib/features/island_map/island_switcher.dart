import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

/// The pack's theme color is decorative only. Labels use the app's contrasting
/// foreground colors even if two islands use the same (or very pale) tint.
Color islandTint(IslandDefinition island) {
  final rgb = int.tryParse(island.themeColor.replaceFirst('#', ''), radix: 16);
  return rgb == null ? StudyBuddyColors.forestLeaf : Color(0xff000000 | rgb);
}

/// Opens a scrollable list instead of squeezing more controls onto the map as
/// the family adds packs. Selection belongs to the session, never the dialog.
class IslandSwitcher extends ConsumerWidget {
  const IslandSwitcher({super.key, required this.gameState});

  final AppGameState gameState;

  Future<void> _chooseIsland(BuildContext context, WidgetRef ref) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => _IslandPicker(gameState: gameState),
    );
    if (!context.mounted || selected == null) return;
    await ref
        .read(gameSessionControllerProvider.notifier)
        .selectIsland(selected);
    if (!context.mounted) return;
    final state = ref.read(gameSessionControllerProvider).valueOrNull;
    final island = state?.currentIsland;
    if (state == null || island == null || island.islandId != selected) return;
    if (state.settings?.voiceAutoPlay ?? true) {
      unawaited(
        ref
            .read(audioVoiceServiceProvider)
            .speak(
              VoiceScript(
                text: '到啦！这里是${island.title}。',
                locale: 'zh-CN',
                speed: 'slow',
                audioStatus: 'tts_only',
              ),
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TactileGameButton(
      key: const ValueKey<String>('island_switch_btn'),
      onPressed: () => _chooseIsland(context, ref),
      borderRadius: 28,
      backgroundColor: StudyBuddyColors.skySoft,
      foregroundColor: StudyBuddyColors.inkPrimary,
      shadowColor: StudyBuddyColors.skyDeep,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      semanticLabel: '切换岛屿，共 ${gameState.allIslands.length} 座岛',
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.sailing_rounded, color: StudyBuddyColors.skyDeep),
          SizedBox(width: 6),
          Text('换座岛'),
          Icon(Icons.expand_more_rounded),
        ],
      ),
    );
  }
}

class _IslandPicker extends StatelessWidget {
  const _IslandPicker({required this.gameState});

  final AppGameState gameState;

  @override
  Widget build(BuildContext context) {
    final islands = gameState.allIslands;
    final currentId = gameState.currentIsland?.islandId;
    return Dialog(
      key: const ValueKey<String>('island_switch_dialog'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.explore_rounded,
                    color: StudyBuddyColors.skyDeep,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '想去哪里冒险？',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TactileGameButton(
                    key: const ValueKey<String>('island_switch_close_btn'),
                    onPressed: () => Navigator.pop(context),
                    semanticLabel: '关闭选岛地图',
                    padding: EdgeInsets.zero,
                    borderRadius: 28,
                    backgroundColor: StudyBuddyColors.softParchment,
                    shadowColor: StudyBuddyColors.warmSand,
                    foregroundColor: StudyBuddyColors.inkPrimary,
                    child: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: StudyBuddyColors.minTouchSpacing),
              Flexible(
                child: ListView.separated(
                  key: const ValueKey<String>('island_switch_list'),
                  shrinkWrap: true,
                  itemCount: islands.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: StudyBuddyColors.minTouchSpacing),
                  itemBuilder: (context, i) {
                    final island = islands[i];
                    final selected = island.islandId == currentId;
                    final dungeons = gameState.pack.dungeonsOnIsland(
                      island.islandId,
                    );
                    final cleared = dungeons
                        .where(
                          (d) =>
                              gameState
                                  .dungeonProgressById[d.dungeonId]
                                  ?.isCleared ??
                              false,
                        )
                        .length;
                    final tint = islandTint(island);
                    return Semantics(
                      selected: selected,
                      child: TactileGameButton(
                        key: ValueKey<String>(
                          'island_option_${island.islandId}',
                        ),
                        onPressed: () => Navigator.pop(
                          context,
                          selected ? null : island.islandId,
                        ),
                        backgroundColor: selected
                            ? StudyBuddyColors.forestSoft
                            : StudyBuddyColors.warmPaper,
                        shadowColor: selected
                            ? StudyBuddyColors.forestLeaf
                            : StudyBuddyColors.outlineWarm,
                        foregroundColor: StudyBuddyColors.inkPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: tint.withAlpha(80),
                              foregroundColor: StudyBuddyColors.inkPrimary,
                              child: const Icon(Icons.landscape_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    island.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${island.grade} 年级  ·  ${dungeons.isEmpty ? '自由探索' : '已闯过 $cleared / ${dungeons.length} 关'}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: StudyBuddyColors.inkSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (selected)
                              const Text(
                                '在这里',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: StudyBuddyColors.forestDeep,
                                ),
                              )
                            else
                              const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
