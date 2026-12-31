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
