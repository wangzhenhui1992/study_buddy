import '../providers/providers.dart';

/// Missing questions and temporarily paused subjects both keep their SRS
/// history. Do not guess a book or subject from an opaque external ID.
String savedReviewNotice(AppGameState game) {
  final missing = game.offShelfMistakes.length;
  final paused = game.pausedMistakeCount;
  return [
    if (missing > 0) '已保留 $missing 道离架错题。请家长装回原课程包，就能继续复习。',
    if (paused > 0) '另有 $paused 道题暂时休息，学科开启后可继续复习。',
  ].join(' ');
}

// Counts stay on screen. A short offline instruction describes which action is
// available without putting a child's changing review totals in the voice bank.
String reviewGuidance(AppGameState game) {
  final missing = game.offShelfMistakes.isNotEmpty;
  final paused = game.pausedMistakeCount > 0;
  if (missing && paused) {
    return '复习记录都收好啦！请家长装回原课程或开启暂停的学科，就能继续复习。';
  }
  if (missing) return '错题已经收好啦！请家长装回原课程，就能继续复习。';
  if (paused) return '有些题目正在休息，开启学科后就能继续复习。';
  return '';
}

String activeReviewGuidance({required bool due}) => due
    ? '有错题到复习时间啦！点击一键全学科清雾，把它们变成闪亮星星吧！'
    : '错题还没到复习时间。想提前练习，可以点击一键全学科清雾。';
