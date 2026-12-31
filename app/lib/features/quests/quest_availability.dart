import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/quests/quests.dart';
import '../providers/providers.dart';

/// Re-evaluate saved tasks against today's library without changing the
/// original progress or issuing replacement rewards.
String? questPauseReason(
  AppGameState game,
  DailyQuestRecord quest,
  QuestTemplate? template,
) {
  if (quest.claimed) return null;
  if (template == null) {
    return quest.isCompleted
        ? '任务已完成。请家长装回原课程包，就能领取奖励。'
        : '进度已保留。请家长装回原课程包，就能继续任务。';
  }
  // Completing the goal earns its reward even if the subject is later paused.
  if (quest.isCompleted) return null;

  final scope = game.courseScope;
  final subject = template.subjectFilter;
  bool matches(String value) => subject == null || subject == value;
  final scenario = template.triggerScenario;
  if (scenario == QuestTriggerScenarios.literacyExplore &&
      !scope.allowsSubject('literacy')) {
    return '综合素养已暂停。进度已保留，开启后可以继续探索。';
  }
  if (subject != null && !scope.allowsSubject(subject)) {
    return '这门学科已暂停。进度已保留，开启后可以继续。';
  }

  if (scenario == QuestTriggerScenarios.mistakeReview) {
    if (game.activeMistakes.any(
      (m) => matches(game.pack.questionsById[m.questionId]!.subject),
    )) {
      return null;
    }
    final paused = game.pausedMistakeCount > 0;
    final missing = game.offShelfMistakes.isNotEmpty;
    if (paused && missing) {
      return '有的学科已暂停，有的课程已卸下。开启学科或装回课程后可以继续复习。';
    }
    if (paused) return '错题所在的学科已暂停。开启后可以继续复习。';
    if (missing) return '错题的进度已保留。请家长装回原课程包，就能继续复习。';
    return '暂时没有要复习的错题。先试试别的任务吧！';
  }

  if (game.currentIsland == null &&
      scenario != QuestTriggerScenarios.dailyHabit) {
    return '请先在地图上准备好 ${game.profile!.grade} 年级课程，或选择其他年级体验。';
  }

  final hasActivity = switch (scenario) {
    QuestTriggerScenarios.preview =>
      game.availableMaterials.any((m) => matches(m.subject)) ||
          game.playableVideos.any((v) => matches(v.subject)),
    QuestTriggerScenarios.homeworkHint => game.practiceQuestions.any(
      (q) => matches(q.subject),
    ),
    QuestTriggerScenarios.literacyExplore ||
    QuestTriggerScenarios.consolidation => game.pack.dungeons.any(
      (d) =>
          matches(d.subject) &&
          d.challengeSource.mode != 'dynamic_mistakes' &&
          (d.dungeonType == 'literacy_adventure') ==
              (scenario == QuestTriggerScenarios.literacyExplore) &&
          game.capabilityFor(d.dungeonId).isPlayable,
    ),
    _ => true,
  };
  return hasActivity ? null : '当前没有适合的课程。进度已保留，课程恢复后可以继续。';
}
