/// Closed offline-only media source descriptor for offline micro-lesson video
/// playback.
///
/// Only bundled Flutter assets ([AssetVideoMediaSource]) and verified local
/// disk files ([FileVideoMediaSource]) are representable — remote streaming
/// URIs are structurally impossible to construct.
sealed class VideoMediaSource {
  const VideoMediaSource();

  /// Bundled offline Flutter asset inside the APK or Web bundle.
  const factory VideoMediaSource.asset(String assetPath) = AssetVideoMediaSource;

  /// Verified local disk file extracted from an offline `.sbp` content pack.
  const factory VideoMediaSource.file(String filePath) = FileVideoMediaSource;

  static final RegExp _uriSchemePattern = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9+.-]*://',
  );

  /// Offline path (Flutter asset key or local filesystem path).
  String get path;

  /// Validates that [path] is non-empty, contains no NUL bytes, and carries no
  /// remote URI scheme. Throws [ArgumentError] on any violation.
  void validateOfflinePath() {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(path, 'path', 'Offline video path cannot be empty');
    }
    if (trimmed.contains('\u0000')) {
      throw ArgumentError.value(
        path,
        'path',
        'Offline video path cannot contain NUL characters',
      );
    }
    if (_uriSchemePattern.hasMatch(trimmed)) {
      throw ArgumentError.value(
        path,
        'path',
        'Remote or scheme-prefixed URIs are strictly forbidden in offline playback',
      );
    }
  }
}

/// Bundled Flutter asset video source (e.g. `assets/packs/.../video.mp4`).
final class AssetVideoMediaSource extends VideoMediaSource {
  const AssetVideoMediaSource(this.assetPath);

  final String assetPath;

  @override
  String get path => assetPath;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AssetVideoMediaSource && other.assetPath == assetPath;

  @override
  int get hashCode => Object.hash(AssetVideoMediaSource, assetPath);

  @override
  String toString() => 'AssetVideoMediaSource("$assetPath")';
}

/// Local filesystem video source (e.g. `<appDocDir>/installed_packs/<id>/assets/video/...`).
final class FileVideoMediaSource extends VideoMediaSource {
  const FileVideoMediaSource(this.filePath);

  final String filePath;

  @override
  String get path => filePath;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FileVideoMediaSource && other.filePath == filePath;

  @override
  int get hashCode => Object.hash(FileVideoMediaSource, filePath);

  @override
  String toString() => 'FileVideoMediaSource("$filePath")';
}
