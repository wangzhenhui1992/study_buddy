import 'package:material_ui/material_ui.dart';

import '../../domain/curriculum/lesson_discovery.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// A single stop on the map, scrolling away alongside the other lesson cards.
class LessonSpotlight extends StatelessWidget {
  const LessonSpotlight({
    super.key,
    required this.game,
    required this.plan,
    required this.onChallenge,
  });

  final AppGameState game;
  final LessonPlan plan;
  final ValueChanged<Dungeon> onChallenge;

  @override
  Widget build(BuildContext context) {
    final d = plan.next?.dungeon;
    final topic = plan.next?.unit?.title;
    final viewport = MediaQuery.sizeOf(context);
    final compact = viewport.height < 650;
    final petSize = compact ? 76.0 : 96.0;
    final largeText = MediaQuery.textScalerOf(context).scale(17) > 21;
    final subtitle = d == null
        ? '挑一关再练练，也可以休息一下。'
        : [
            CurriculumMetadataStyle.subjectMeta(d.subject).label,
            if (topic != null && topic != d.title) topic,
          ].join(' · ');

    return Container(
      key: const ValueKey('lesson_spotlight'),
      padding: EdgeInsets.only(right: compact ? 14 : 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff146c69), Color(0xff185855), Color(0xff174c48)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xff338b7b), width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0xff153f39), offset: Offset(0, 4)),
        ],
      ),
      margin: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: petSize * 1.7,
            height: petSize + 4,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: petSize * .44,
                  backgroundColor: StudyBuddyColors.starlightSoft,
                ),
                const Positioned(
                  left: 10,
                  top: 12,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: StudyBuddyColors.starlightGold,
                  ),
                ),
                const Positioned(
                  right: 12,
                  bottom: 12,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: StudyBuddyColors.starlightSoft,
                    size: 17,
                  ),
                ),
                CompanionIllustration(
                  companionId: game.profile!.activeCompanionId,
                  evolutionStage:
                      game.activeCompanionState?.evolutionStage ?? 1,
                  equippedPetGearId: game.activePetGearId,
                  expression: d == null
                      ? CompanionExpression.celebrate
                      : CompanionExpression.happy,
                  size: petSize,
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (d != null) ...[
                        Text(
                          plan.prepared ? '接着学' : '下一站',
                          style: const TextStyle(
                            color: Color(0xffffd76b),
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xffffd76b),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          d?.title ?? '开放的关卡都通过啦！',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 22 : 25,
                            fontWeight: FontWeight.w900,
                            color: StudyBuddyColors.warmPaper,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xffd6f6e9),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!largeText && viewport.width >= 980)
            CustomPaint(
              size: Size(compact ? 156 : 202, compact ? 64 : 82),
              painter: const _VoyagePainter(),
            ),
          const SizedBox(width: 16),
          SizedBox(
            width: compact && !largeText ? 166 : 210,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.flag_rounded,
                      color: StudyBuddyColors.starlightGold,
                      size: 22,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '已通关 ${plan.cleared} / ${plan.total}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: StudyBuddyColors.warmPaper,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: plan.cleared / plan.total,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(8),
                    color: StudyBuddyColors.starlightGold,
                    backgroundColor: const Color(0xff417973),
                  ),
                ),
              ],
            ),
          ),
          if (d != null) ...[
            SizedBox(width: compact ? 20 : 30),
            TactileGameButton(
              key: ValueKey('lesson_challenge_${d.dungeonId}'),
              onPressed: () => onChallenge(d),
              semanticLabel: '去挑战 ${d.title}',
              backgroundColor: const Color(0xffffd766),
              foregroundColor: StudyBuddyColors.barkDeep,
              shadowColor: StudyBuddyColors.starlightDeep,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: const ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.play_arrow_rounded, size: 26),
                    SizedBox(width: 4),
                    Text('去挑战', style: TextStyle(fontSize: 18)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A little paper boat follows the dotted route toward the progress flag.
class _VoyagePainter extends CustomPainter {
  const _VoyagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 156, size.height / 64);
    final stroke = Paint()
      ..color = const Color(0xff79bdac)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round;
    final trail = Path()
      ..moveTo(6, 43)
      ..cubicTo(35, 49, 70, 17, 53, 14)
      ..cubicTo(31, 11, 39, 47, 92, 42);
    final line = trail.computeMetrics().first;
    for (var i = 0.0; i < line.length; i += 8) {
      canvas.drawPath(line.extractPath(i, i + 3.5), stroke);
    }

    void triangle(Offset a, Offset b, Offset c, Color color) => canvas.drawPath(
      Path()..addPolygon([a, b, c], true),
      Paint()..color = color,
    );
    const tip = Offset(118, 10);
    const keel = Offset(118, 47);
    triangle(tip, const Offset(105, 36), keel, StudyBuddyColors.starlightSoft);
    triangle(tip, const Offset(131, 36), keel, const Color(0xffffc964));
    triangle(
      const Offset(95, 27),
      const Offset(105, 47),
      keel,
      StudyBuddyColors.warmCoral,
    );
    triangle(
      const Offset(143, 27),
      const Offset(132, 47),
      keel,
      const Color(0xffff9973),
    );
    canvas.drawLine(const Offset(94, 49), const Offset(143, 49), stroke);
    canvas.drawLine(const Offset(109, 54), const Offset(133, 54), stroke);
  }

  @override
  bool shouldRepaint(_VoyagePainter oldDelegate) => false;
}
