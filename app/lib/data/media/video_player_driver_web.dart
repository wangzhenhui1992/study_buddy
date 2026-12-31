import 'package:video_player/video_player.dart';

import 'video_media_source.dart';

/// Web preview offline-only [VideoPlayerController] builder.
///
/// Contains zero `dart:io` imports. Bundled assets use
/// `VideoPlayerController.asset`; local filesystem sources throw
/// [UnsupportedError] so the micro-lesson player gracefully falls back to
/// storyboard slideshow mode on Web.
VideoPlayerController createPlatformVideoPlayerController(
  VideoMediaSource source,
) {
  source.validateOfflinePath();
  return switch (source) {
    AssetVideoMediaSource(:final assetPath) =>
      VideoPlayerController.asset(assetPath),
    FileVideoMediaSource(:final filePath) => throw UnsupportedError(
        'Local filesystem video playback ("$filePath") is unavailable on Web preview; '
        'falling back to storyboard slideshow mode.',
      ),
  };
}
