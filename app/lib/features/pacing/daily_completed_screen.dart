import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/pacing/pacing.dart';
import '../../domain/pack_models/common_models.dart';
import '../parent_hub/parent_gate_dialog.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Warm starry picture-book screen shown once the child finishes today's
/// adventure (after reaching `dailyLimitMinutes + extraGrantedMinutes` and
/// gracefully completing any in-progress stage).
class DailyCompletedScreen extends ConsumerStatefulWidget {
  const DailyCompletedScreen({
    super.key,
    this.pacingStateOverride,
    this.onParentExtended,
  });

  /// Optional explicit state override for standalone previews or unit tests.
  final PacingState? pacingStateOverride;

  /// Optional callback invoked after a parent successfully grants +15 minutes.
  final VoidCallback? onParentExtended;

  static const String kGoodnightVoiceText =
      '今日冒险圆满结束啦，明天再一起探索星光群岛吧！快去喝口水，早点休息哦。';

  @override
  ConsumerState<DailyCompletedScreen> createState() =>
      _DailyCompletedScreenState();
}

class _DailyCompletedScreenState extends ConsumerState<DailyCompletedScreen> {
  bool _hasAutoSpoken = false;
  bool _showInlineParentGate = false;
  bool _isExtending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasAutoSpoken) {
        return;
      }
      final autoPlay = ref.read(parentSettingsProvider)?.voiceAutoPlay ?? true;
      if (autoPlay) {
        _hasAutoSpoken = true;
        _speakGoodnight();
      }
    });
  }

  void _speakGoodnight() {
    final companionName = ref.read(activeCompanionDefProvider)?.name;
    final prefix =
        companionName == null || companionName.isEmpty ? '' : '$companionName说：';
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            VoiceScript(
              text: '$prefix${DailyCompletedScreen.kGoodnightVoiceText}',
              locale: 'zh-CN',
              speed: 'slow',
            ),
          ),
    );
  }

  Future<void> _requestParentExtension() async {
    if (_isExtending) {
      return;
    }

    final hasNavigator = Navigator.maybeOf(context) != null;
    if (!hasNavigator) {
      setState(() {
        _showInlineParentGate = true;
      });
      return;
    }

    final verified = await ParentGateDialog.show(
      context,
      title: '家长延长学习时长',
      subtitle: '验证通过后将为今日冒险额外延长 15 分钟',
      issueSessionToken: false,
    );
    if (!verified || !mounted) {
      return;
    }
    await _applyParentExtension();
  }

  Future<void> _applyParentExtension() async {
    if (_isExtending) {
      return;
    }
    setState(() {
      _isExtending = true;
    });
    try {
      await ref
          .read(pacingNotifierProvider.notifier)
          .grantExtraMinutesByParent(
            extraMinutes: PacingController.kDefaultParentExtensionMinutes,
          );
      widget.onParentExtended?.call();
    } finally {
      if (mounted) {
        setState(() {
          _isExtending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameSessionControllerProvider).valueOrNull;
    final pacingState =
        widget.pacingStateOverride ?? ref.watch(pacingNotifierProvider);

    final companionId =
        gameState?.profile?.activeCompanionId ?? 'cmp.mili_fox';
    final companionName = gameState?.activeCompanionDef?.name ?? '星光小伙伴';
    final evolutionStage = gameState?.activeCompanionState?.evolutionStage ?? 1;
    final equippedPetGearId = gameState?.activePetGearId;
    final nickname = gameState?.profile?.nickname ?? '小小探险家';
    final showPinyin = gameState?.showPinyinByDefault ?? true;

    final accumulatedSec = pacingState?.accumulatedSec ?? 0;
    final totalMinutes =
        accumulatedSec <= 0 ? 0 : math.max(1, (accumulatedSec / 60).round());
    final restBreaksTaken = pacingState?.eyeRestBreaksTaken ?? 0;

    return Material(
      key: const ValueKey<String>('daily_completed_screen'),
      color: const Color(0xFF2B3A67),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Positioned.fill(
            child: CustomPaint(
              painter: _StarryNightCampBackdropPainter(),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isLandscape = constraints.maxWidth >= 720;
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: Column(
                    children: <Widget>[
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 920),
                              child: isLandscape
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: <Widget>[
                                        Expanded(
                                          flex: 5,
                                          child: _buildCompanionGoodnightCard(
                                            companionId: companionId,
                                            companionName: companionName,
                                            evolutionStage: evolutionStage,
                                            equippedPetGearId:
                                                equippedPetGearId,
                                          ),
                                        ),
                                        const SizedBox(width: 24),
                                        Expanded(
                                          flex: 7,
                                          child: _buildStorySummaryCard(
                                            nickname: nickname,
                                            showPinyin: showPinyin,
                                            totalMinutes: totalMinutes,
                                            restBreaksTaken: restBreaksTaken,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        _buildCompanionGoodnightCard(
                                          companionId: companionId,
                                          companionName: companionName,
                                          evolutionStage: evolutionStage,
                                          equippedPetGearId: equippedPetGearId,
                                        ),
                                        const SizedBox(height: 16),
                                        _buildStorySummaryCard(
                                          nickname: nickname,
                                          showPinyin: showPinyin,
                                          totalMinutes: totalMinutes,
                                          restBreaksTaken: restBreaksTaken,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _buildSubtleParentExtendButton(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (_showInlineParentGate)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0x991C243D),
                child: Center(
                  child: ParentGateDialog(
                    title: '家长延长学习时长',
                    subtitle: '验证通过后将为今日冒险额外延长 15 分钟',
                    issueSessionToken: false,
                    onResult: (verified) {
                      if (!mounted) {
                        return;
                      }
                      setState(() {
                        _showInlineParentGate = false;
                      });
                      if (verified) {
                        unawaited(_applyParentExtension());
                      }
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompanionGoodnightCard({
    required String companionId,
    required String companionName,
    required int evolutionStage,
    required String? equippedPetGearId,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: StudyBuddyColors.starlightSoft.withAlpha(42),
            border: Border.all(
              color: StudyBuddyColors.starlightGold.withAlpha(140),
              width: 2.5,
            ),
          ),
          child: CompanionIllustration(
            key: const ValueKey<String>('daily_completed_companion'),
            companionId: companionId,
            expression: CompanionExpression.restStretch,
            evolutionStage: evolutionStage,
            equippedPetGearId: equippedPetGearId,
            size: 168,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xCC3C4F82),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: StudyBuddyColors.starlightSoft.withAlpha(120),
              width: 1.5,
            ),
          ),
          child: Text(
            '$companionName向你挥手道晚安啦 🌙',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.starlightSoft,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStorySummaryCard({
    required String nickname,
    required bool showPinyin,
    required int totalMinutes,
    required int restBreaksTaken,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: StudyBuddyColors.starlightGold,
          width: 2.5,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33141B33),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: StudyBuddyColors.starlightSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.nights_stay_rounded,
                  size: 18,
                  color: StudyBuddyColors.starlightDeep,
                ),
                SizedBox(width: 6),
                Text(
                  '星光群岛晚安仪式',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.starlightDeep,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PinyinTextDisplay(
            text: '今日冒险圆满结束啦，明天再一起探索星光群岛吧！',
            pinyinText: 'jīn rì mào xiǎn yuán mǎn jié shù la，míng tiān zài yì qǐ tàn suǒ！',
            showPinyin: showPinyin,
            textStyle: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$nickname今天非常棒！所有星星、星尘和成长记录都已经安全收进秘密树屋啦。',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: StudyBuddyColors.inkSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: <Widget>[
              _buildStatPill(
                key: const ValueKey<String>('daily_completed_minutes_pill'),
                icon: Icons.schedule_rounded,
                label: '今日累计学习 $totalMinutes 分钟',
                bgColor: StudyBuddyColors.forestSoft,
                fgColor: StudyBuddyColors.forestDeep,
              ),
              if (restBreaksTaken > 0)
                _buildStatPill(
                  icon: Icons.visibility_rounded,
                  label: '护眼远眺 $restBreaksTaken 次',
                  bgColor: StudyBuddyColors.skySoft,
                  fgColor: StudyBuddyColors.skyDeep,
                ),
            ],
          ),
          const SizedBox(height: 18),
          VoiceSpeakerButton(
            key: const ValueKey<String>('daily_completed_speak_btn'),
            onPressed: _speakGoodnight,
            label: '听伙伴道晚安',
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill({
    Key? key,
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color fgColor,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 19, color: fgColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubtleParentExtendButton() {
    return OutlinedButton.icon(
      key: const ValueKey<String>('daily_completed_parent_extend_btn'),
      onPressed: _isExtending ? null : _requestParentExtension,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, StudyBuddyColors.minButtonHeight),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        backgroundColor: const Color(0x44FFFFFF),
        foregroundColor: StudyBuddyColors.starlightSoft,
        side: BorderSide(
          color: StudyBuddyColors.starlightSoft.withAlpha(140),
          width: 1.6,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      icon: const Icon(Icons.shield_outlined, size: 20),
      label: Text(
        _isExtending ? '正在延长...' : '家长验证延长 15 分钟',
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Calm picture-book twilight starry backdrop with crescent moon and cozy hills.
class _StarryNightCampBackdropPainter extends CustomPainter {
  const _StarryNightCampBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF263459),
          Color(0xFF3A4E7E),
          Color(0xFF536999),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Warm crescent moon in upper-left sky
    final moonCenter = Offset(w * 0.14, h * 0.18);
    final moonRadius = math.min(w, h) * 0.065;
    canvas.drawCircle(
      moonCenter,
      moonRadius * 1.45,
      Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(32),
    );
    final moonPath = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moonCenter, radius: moonRadius)),
      Path()
        ..addOval(
          Rect.fromCircle(
            center: moonCenter.translate(moonRadius * 0.42, -moonRadius * 0.15),
            radius: moonRadius * 0.88,
          ),
        ),
    );
    canvas.drawPath(
      moonPath,
      Paint()..color = StudyBuddyColors.starlightSoft,
    );

    // Static gentle picture-book stars (zero flashing)
    const starCoords = <Offset>[
      Offset(0.08, 0.32),
      Offset(0.24, 0.12),
      Offset(0.36, 0.22),
      Offset(0.49, 0.10),
      Offset(0.62, 0.17),
      Offset(0.76, 0.12),
      Offset(0.88, 0.24),
      Offset(0.92, 0.42),
      Offset(0.28, 0.36),
      Offset(0.71, 0.33),
    ];
    for (var i = 0; i < starCoords.length; i++) {
      final pt = Offset(w * starCoords[i].dx, h * starCoords[i].dy);
      final r = i.isEven ? 5.2 : 3.4;
      _drawStar(
        canvas,
        pt,
        r,
        (i % 3 == 0
                ? StudyBuddyColors.starlightGold
                : StudyBuddyColors.starlightSoft)
            .withAlpha(200),
      );
    }

    // Distant twilight hill
    final backHill = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.28, h * 0.64, w * 0.56, h * 0.76)
      ..quadraticBezierTo(w * 0.82, h * 0.86, w, h * 0.72)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = const Color(0xFF2B4559));

    // Foreground cozy Acorn Forest hill
    final frontHill = Path()
      ..moveTo(0, h * 0.84)
      ..quadraticBezierTo(w * 0.35, h * 0.76, w * 0.68, h * 0.85)
      ..quadraticBezierTo(w * 0.86, h * 0.90, w, h * 0.82)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = const Color(0xFF1F3B3A));

    // Tiny cozy glowing treehouse silhouette on far right hill
    final houseX = w * 0.86;
    final houseY = h * 0.76;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(houseX, houseY + 12), width: 34, height: 28),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF47332A),
    );
    final roof = Path()
      ..moveTo(houseX - 24, houseY)
      ..lineTo(houseX, houseY - 18)
      ..lineTo(houseX + 24, houseY)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF355C45));
    // Warm amber glowing window
    canvas.drawCircle(
      Offset(houseX, houseY + 12),
      6.5,
      Paint()..color = StudyBuddyColors.starlightGold,
    );
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _StarryNightCampBackdropPainter oldDelegate) =>
      false;
}
