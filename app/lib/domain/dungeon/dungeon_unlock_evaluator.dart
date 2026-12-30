import '../models/domain_entities.dart';
import '../pack_models/dungeon_models.dart';

class DungeonUnlockStatus {
  const DungeonUnlockStatus({
    required this.dungeonId,
    required this.isUnlocked,
    this.reason,
    this.missingRequiredDungeonIds = const <String>[],
  });

  final String dungeonId;
  final bool isUnlocked;
  final String? reason;
  final List<String> missingRequiredDungeonIds;
}

/// Pure-Dart evaluator for declarative [UnlockRule] conditions on map nodes.
class DungeonUnlockEvaluator {
  const DungeonUnlockEvaluator();

  DungeonUnlockStatus evaluate({
    required Dungeon dungeon,
    required Map<String, DungeonProgressRecord> progressByDungeonId,
    required int playerLevel,
    DateTime? localNow,
  }) {
    final rule = dungeon.unlockRule;
    switch (rule.mode) {
      case 'always_open':
        return DungeonUnlockStatus(
          dungeonId: dungeon.dungeonId,
          isUnlocked: true,
        );

      case 'requires_dungeons':
        final minStars = rule.minStarsPerDungeon ?? 1;
        final missing = <String>[];
        for (final reqId in rule.requiredDungeonIds) {
          final record = progressByDungeonId[reqId];
          final bestStars = record?.bestStars ?? 0;
          if (bestStars < minStars) {
            missing.add(reqId);
          }
        }
        if (missing.isEmpty) {
          return DungeonUnlockStatus(
            dungeonId: dungeon.dungeonId,
            isUnlocked: true,
          );
        }
        return DungeonUnlockStatus(
          dungeonId: dungeon.dungeonId,
          isUnlocked: false,
          reason: '先完成前置关卡并获得至少 $minStars 颗星，就可以解锁这里啦！',
          missingRequiredDungeonIds: List<String>.unmodifiable(missing),
        );

      case 'requires_level':
        final minLevel = rule.minLevel ?? 1;
        if (playerLevel >= minLevel) {
          return DungeonUnlockStatus(
            dungeonId: dungeon.dungeonId,
            isUnlocked: true,
          );
        }
        return DungeonUnlockStatus(
          dungeonId: dungeon.dungeonId,
          isUnlocked: false,
          reason: '冒险等级达到 Lv.$minLevel 即可开启这片神秘区域！',
        );

      case 'local_calendar_window':
        final now = localNow ?? DateTime.now();
        final start = _parseMmdd(rule.localStartMmdd);
        final end = _parseMmdd(rule.localEndMmdd);
        if (start == null || end == null) {
          return DungeonUnlockStatus(
            dungeonId: dungeon.dungeonId,
            isUnlocked: true,
          );
        }
        final currentKey = now.month * 100 + now.day;
        final inWindow = start <= end
            ? (currentKey >= start && currentKey <= end)
            : (currentKey >= start || currentKey <= end);
        return DungeonUnlockStatus(
          dungeonId: dungeon.dungeonId,
          isUnlocked: inWindow,
          reason: inWindow
              ? null
              : '这个节气活动会在 ${rule.localStartMmdd} 至 ${rule.localEndMmdd} 开放哦！',
        );

      default:
        return DungeonUnlockStatus(
          dungeonId: dungeon.dungeonId,
          isUnlocked: false,
          reason: '这片区域正在悄悄准备中，稍后再来探索吧！',
        );
    }
  }

  int? _parseMmdd(String? raw) {
    if (raw == null || raw.length != 5 || raw[2] != '-') {
      return null;
    }
    final month = int.tryParse(raw.substring(0, 2));
    final day = int.tryParse(raw.substring(3, 5));
    if (month == null || day == null) {
      return null;
    }
    return month * 100 + day;
  }
}
