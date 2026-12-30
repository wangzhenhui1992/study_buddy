import 'package:material_ui/material_ui.dart';

import '../../domain/pack_models/pack_models.dart';
import '../play_session/play_session_screen.dart';

/// Backward-compatible thin wrapper delegating to the unified strategy-dispatched
/// [PlaySessionScreen] so all M1 routes and tests remain 100% compatible.
class BridgeDungeonScreen extends StatelessWidget {
  const BridgeDungeonScreen({
    super.key,
    required this.dungeonId,
    this.overrideDungeon,
    this.overrideQuestions,
    this.deterministicSeed,
  });

  final String dungeonId;

  /// Optional test-only override allowing isolated verification of any
  /// declarative question inside the stage shell.
  final Dungeon? overrideDungeon;
  final List<QuestionItem>? overrideQuestions;
  final int? deterministicSeed;

  @override
  Widget build(BuildContext context) {
    return PlaySessionScreen(
      dungeonId: dungeonId,
      overrideDungeon: overrideDungeon,
      overrideQuestions: overrideQuestions,
      deterministicSeed: deterministicSeed,
    );
  }
}
