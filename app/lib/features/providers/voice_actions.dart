import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content_engine/pack_asset_source.dart';
import '../../domain/pack_models/common_models.dart';
import 'game_state_providers.dart';
import 'service_providers.dart';

/// An explicit tap always works. Automatic cues follow the saved preference,
/// including feedback after a question, hint or change of page.
extension VoiceActions on WidgetRef {
  void readAloud(
    VoiceScript script, {
    required bool manual,
    required String packRoot,
    PackLocation? location,
  }) {
    if (!context.mounted) return;
    final service = read(audioVoiceServiceProvider);
    if (!manual) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden ||
          state == AppLifecycleState.inactive) {
        return;
      }
      // A delayed answer or frame callback on a covered page must stay quiet.
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (!(read(parentSettingsProvider)?.voiceAutoPlay ?? true)) {
        unawaited(service.stop());
        return;
      }
    }
    unawaited(
      service.speak(script, packRootPath: packRoot, packLocation: location),
    );
  }
}
