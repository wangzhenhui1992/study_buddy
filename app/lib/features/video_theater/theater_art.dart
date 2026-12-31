import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/video/video.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

const theaterInk = Color(0xFF302954);
const theaterPlum = Color(0xFF544589);
const theaterCream = Color(0xFFFFF2C9);

String lessonTime(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// The curtains sit outside the picture so the subject of a ready-made frame
/// is never obscured by a decoration or a second copy of the host.
class TheaterPicture extends StatelessWidget {
  const TheaterPicture({
    super.key,
    required this.lesson,
    required this.scene,
    required this.pack,
    this.poster = false,
  });

  final VideoLesson lesson;
  final VideoScene scene;
  final LoadedContentPack pack;
  final bool poster;

  @override
  Widget build(BuildContext context) {
    final location = pack.locationForVideo(lesson.videoId);
    // When a storyboard hasn't been illustrated yet, reuse the linked
    // question's illustration for the demonstration, never its answer.
    final check = lesson.pauseCheckScenes
        .where((candidate) => candidate.startSec >= scene.startSec)
        .firstOrNull;
    final question = pack.questionsById[check?.pauseQuestionId];
    final demo =
        !poster &&
        (scene.beatType == 'concept_demo' ||
            scene.beatType == 'worked_example');
    final visual = scene.frameAsset ?? (demo ? question?.prompt.media : null);
    final backdrop = visual == null
        ? IslandPagePainter.fromArtKey(
            lesson.mediaOutput.posterPath,
            beat: scene.beatType,
          )
        : null;
    final sceneKey = switch (scene.beatType) {
      'hook' => 'morning',
      'summary_chant' => 'night',
      _ => lesson.videoId,
    };
    final frame = PackArtworkView(
      packLocation:
          scene.frameAsset == null && visual != null && question != null
          ? pack.locationForQuestion(question.questionId)
          : location,
      mediaRef: visual,
      fallbackKey: visual?.path ?? sceneKey,
      companionExpression: scene.companionExpression,
      fit: BoxFit.contain,
    );
    final art = visual == null
        ? LayoutBuilder(
            builder: (context, size) => Stack(
              fit: StackFit.expand,
              children: [
                if (backdrop != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CustomPaint(painter: backdrop, isComplex: true),
                  )
                else ...[
                  frame,
                  if (sceneKey == 'morning' || sceneKey == 'night')
                    CustomPaint(painter: _Woodland(night: sceneKey == 'night')),
                ],
                Align(
                  alignment: const Alignment(0, .55),
                  child: CompanionIllustration(
                    companionId: lesson.styleGuide.hostCompanionId,
                    expression: scene.companionExpression,
                    size: math.min(size.maxHeight * .68, size.maxWidth * .63),
                  ),
                ),
              ],
            ),
          )
        : frame;
    if (!poster || !lesson.hasMp4ReadyStatus || location == null) return art;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: buildPackImageWidget(
        relativePath: lesson.mediaOutput.posterPath,
        packLocation: location,
        fallback: art,
        fit: BoxFit.cover,
      ),
    );
  }
}

/// A quiet backdrop for the host when a pack has no illustrated keyframe.
/// Keep the middle clear for the companion and all authored imagery intact.
class _Woodland extends CustomPainter {
  const _Woodland({required this.night});
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = math.min(w * .68, h);
    final ink = Paint();
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
    );
    if (night) {
      for (var i = 0; i < 22; i++) {
        final star = Offset((i * .37 + .08) % 1 * w, (i * .27 + .04) % .57 * h);
        canvas.drawCircle(
          star,
          unit * (.003 + .0015 * (i % 3)),
          ink..color = theaterCream,
        );
      }
    } else {
      for (final (x, y) in [(.22, .23), (.8, .15)]) {
        ink.color = const Color(0xEFFFFDF7);
        for (final (dx, dy, r) in [
          (-.061, .018, .034),
          (0.0, 0.0, .056),
          (.054, .015, .037),
        ]) {
          canvas.drawCircle(
            Offset(x * w + unit * dx, y * h + unit * dy),
            unit * r,
            ink,
          );
        }
      }
    }
    final hill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * .7)
      ..cubicTo(w * .22, h * .68, w * .24, h * .89, w * .5, h * .89)
      ..cubicTo(w * .76, h * .89, w * .78, h * .68, w, h * .7)
      ..lineTo(w, h)
      ..close();
    ink.color = night ? const Color(0xFF384478) : const Color(0xFF479466);
    canvas.drawPath(hill, ink);
    for (final mirror in [false, true]) {
      canvas.save();
      if (mirror) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      for (final (x, height) in [(.19, .22), (.075, mirror ? .34 : .41)]) {
        final center = x * w;
        final trunk = height * unit;
        final base = h * .81;
        ink.color = night ? theaterInk : StudyBuddyColors.barkBrown;
        canvas.drawRRect(
          RRect.fromLTRBR(
            center - trunk * .044,
            base - trunk * .55,
            center + trunk * .044,
            base,
            const Radius.circular(6),
          ),
          ink,
        );
        for (var layer = 0; layer < 3; layer++) {
          final bottom = base - trunk * (.15 + layer * .2);
          final radius = trunk * (.31 - layer * .05);
          final leaves = Path()
            ..moveTo(center - radius, bottom)
            ..quadraticBezierTo(
              center,
              bottom - trunk * .8,
              center + radius,
              bottom,
            )
            ..quadraticBezierTo(
              center,
              bottom + trunk * .10,
              center - radius,
              bottom,
            );
          ink.color = Color.lerp(
            night ? theaterInk : const Color(0xFF1F6658),
            night ? const Color(0xFF43607F) : const Color(0xFF77BF65),
            layer * .5,
          )!;
          canvas.drawPath(leaves, ink);
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Woodland oldDelegate) => oldDelegate.night != night;
}

/// Little proscenium with folded curtains and lights, scaled to the frame.
class TheaterFrame extends StatelessWidget {
  const TheaterFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theaterInk,
        borderRadius: BorderRadius.circular(26),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: CustomPaint(
          painter: const _CurtainPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(30, 25, 30, 14),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CurtainPainter extends CustomPainter {
  const _CurtainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint();
    for (final mirrored in [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      for (var i = 0; i < 3; i++) {
        final width = 28.0 - i * 8;
        final fold = Path()
          ..moveTo(0, 0)
          ..lineTo(width, 0)
          ..quadraticBezierTo(width, h * .4, width * .55, h * .64)
          ..quadraticBezierTo(width, h * .8, width, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(
          fold,
          paint
            ..color = [
              const Color(0xFFCC5364),
              const Color(0xFFE77470),
              const Color(0xFFB34260),
            ][i],
        );
      }
      canvas.drawRRect(
        RRect.fromLTRBR(-4, h * .64, 20, h * .64 + 7, const Radius.circular(4)),
        paint..color = StudyBuddyColors.starlightGold,
      );
      canvas.restore();
    }
    final count = math.max(2, (w / 38).floor());
    for (var i = 1; i < count; i++) {
      final center = Offset(i * w / count, 12);
      canvas.drawCircle(center, 7, paint..color = const Color(0x33FFCE58));
      canvas.drawCircle(center, 3.8, paint..color = theaterCream);
    }
  }

  @override
  bool shouldRepaint(_CurtainPainter oldDelegate) => false;
}
