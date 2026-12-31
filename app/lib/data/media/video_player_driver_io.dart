import 'dart:io';

import 'package:video_player/video_player.dart';

import 'video_media_source.dart';

/// IO (Android / desktop / VM) offline-only [VideoPlayerController] builder.
///
/// Supports bundled Flutter assets via `VideoPlayerController.asset` and
/// verified local files via `VideoPlayerController.file`. Remote streaming
/// constructors are intentionally absent.
VideoPlayerController createPlatformVideoPlayerController(
  VideoMediaSource source,
) {
  source.validateOfflinePath();
  return switch (source) {
    AssetVideoMediaSource(:final assetPath) =>
      VideoPlayerController.asset(assetPath),
    FileVideoMediaSource(:final filePath) => _createLocalFileController(filePath),
  };
}

VideoPlayerController _createLocalFileController(String filePath) {
  final file = File(filePath);
  if (!file.existsSync()) {
    throw FileSystemException(
      'Offline video file does not exist on local storage',
      filePath,
    );
  }
  return VideoPlayerController.file(file);
}
