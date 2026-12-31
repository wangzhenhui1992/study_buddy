import '../pack_models/video_models.dart';

/// Immutable subtitle cue in milliseconds, either parsed from an offline UTF-8
/// `.vtt` file or synthesized deterministically from [VideoLesson.scenes].
class WebVttCue {
  const WebVttCue({
    required this.startMs,
    required this.endMs,
    required this.text,
    this.headline,
    this.sceneId,
    this.cueId,
  });

  final int startMs;
  final int endMs;
  final String text;

  /// Optional concise screen title (populated from `VideoScene.onScreenText`
  /// when synthesized without a `.vtt` file).
  final String? headline;

  /// Optional linked `VideoScene.sceneId` for synthesized storyboard cues.
  final String? sceneId;

  /// Optional WebVTT cue identifier line preceding the timing arrow.
  final String? cueId;

  double get startSec => startMs / 1000.0;
  double get endSec => endMs / 1000.0;
  int get durationMs => endMs > startMs ? endMs - startMs : 0;

  /// Returns `[headline]\n[text]` when a distinct headline is present, or [text].
  String get combinedText {
    final cleanHeadline = headline?.trim();
    if (cleanHeadline == null ||
        cleanHeadline.isEmpty ||
        cleanHeadline == text) {
      return text;
    }
    return '$cleanHeadline\n$text';
  }

  /// Half-open WebVTT active interval `[startMs, endMs)`.
  bool isActiveAtMs(int positionMs) =>
      positionMs >= startMs && positionMs < endMs;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is WebVttCue &&
        other.startMs == startMs &&
        other.endMs == endMs &&
        other.text == text &&
        other.headline == headline &&
        other.sceneId == sceneId &&
        other.cueId == cueId;
  }

  @override
  int get hashCode =>
      Object.hash(startMs, endMs, text, headline, sceneId, cueId);

  @override
  String toString() =>
      'WebVttCue($startMs..$endMs ms, headline: $headline, text: "$text")';
}

/// Pure-Dart offline WebVTT (`.vtt`) parser and storyboard subtitle synthesizer.
///
/// Supports:
/// - Standard UTF-8 WebVTT with optional BOM, `WEBVTT` header, `NOTE`/`STYLE`/
///   `REGION` blocks, optional cue identifiers, and cue positioning settings.
/// - Both `HH:MM:SS.mmm` and `MM:SS.mmm` timestamp formats (plus `,mmm`).
/// - Inline WebVTT tag stripping (`<b>`, `<i>`, `<c.cls>`, `<v Speaker>`,
///   `<00:01:02.500>`, etc.) and common HTML entity unescaping.
/// - Deterministic continuous subtitle synthesis from [VideoLesson.scenes] when
///   a `.vtt` file has not yet been generated.
class WebVttParser {
  const WebVttParser();

  static final RegExp _blankLineSplit = RegExp(r'\n[ \t]*\n+');
  static final RegExp _inlineTagPattern = RegExp(r'<[^>]+>');
  static final RegExp _whitespaceSplit = RegExp(r'\s+');
  static final RegExp _timestampPattern = RegExp(
    r'^(?:(\d+):)?([0-5]?\d):([0-5]\d)(?:[.,](\d{1,3}))?$',
  );

  /// Parses a raw UTF-8 WebVTT string into a chronologically sorted,
  /// unmodifiable list of [WebVttCue] entries.
  List<WebVttCue> parse(String rawVtt) {
    if (rawVtt.trim().isEmpty) {
      return const <WebVttCue>[];
    }

    var normalized = rawVtt;
    if (normalized.startsWith('\uFEFF')) {
      normalized = normalized.substring(1);
    }
    normalized = normalized.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    final rawBlocks = normalized.split(_blankLineSplit);
    final parsed = <WebVttCue>[];

    for (final rawBlock in rawBlocks) {
      final lines = rawBlock
          .split('\n')
          .map((line) => line.trimRight())
          .where((line) => line.trim().isNotEmpty)
          .toList();
      if (lines.isEmpty) {
        continue;
      }

      final firstTrimmed = lines.first.trim();
      if (_isNonCueBlockHeader(firstTrimmed)) {
        continue;
      }

      final timingIndex = lines.indexWhere((line) => line.contains('-->'));
      if (timingIndex < 0) {
        continue;
      }

      final timingLine = lines[timingIndex];
      final arrowIndex = timingLine.indexOf('-->');
      if (arrowIndex < 0) {
        continue;
      }

      final rawStart = timingLine.substring(0, arrowIndex).trim();
      final rawRight = timingLine.substring(arrowIndex + 3).trim();
      if (rawStart.isEmpty || rawRight.isEmpty) {
        continue;
      }

      // Drop trailing WebVTT cue settings (e.g. `align:center line:85%`).
      final rawEnd = rawRight.split(_whitespaceSplit).first.trim();
      final startMs = parseTimestampMs(rawStart);
      final endMs = parseTimestampMs(rawEnd);
      if (startMs == null || endMs == null || endMs <= startMs) {
        continue;
      }

      final payloadLines = <String>[];
      for (var i = timingIndex + 1; i < lines.length; i++) {
        final cleaned = _cleanCueLine(lines[i]);
        if (cleaned.isNotEmpty) {
          payloadLines.add(cleaned);
        }
      }
      if (payloadLines.isEmpty) {
        continue;
      }

      final cueId = timingIndex > 0 ? lines[timingIndex - 1].trim() : null;
      parsed.add(
        WebVttCue(
          startMs: startMs,
          endMs: endMs,
          text: payloadLines.join('\n'),
          cueId: (cueId != null && cueId.isNotEmpty) ? cueId : null,
        ),
      );
    }

    parsed.sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) {
        return byStart;
      }
      return a.endMs.compareTo(b.endMs);
    });

    return List<WebVttCue>.unmodifiable(parsed);
  }

  /// Synthesizes a continuous subtitle track directly from [lesson.scenes]
  /// (including both `onScreenText` as [WebVttCue.headline] and `narration.text`
  /// as [WebVttCue.text]) for storyboard mode or when a `.vtt` file is absent.
  List<WebVttCue> synthesizeFromVideoLesson(VideoLesson lesson) {
    if (lesson.scenes.isEmpty) {
      return const <WebVttCue>[];
    }

    final sortedScenes = List<VideoScene>.from(lesson.scenes)
      ..sort((a, b) => a.startSec.compareTo(b.startSec));

    final cues = <WebVttCue>[];
    for (final scene in sortedScenes) {
      final startMs = scene.startSec < 0 ? 0 : scene.startSec * 1000;
      final durationMs =
          scene.durationSec > 0 ? scene.durationSec * 1000 : 1000;
      final endMs = startMs + durationMs;

      final headline = scene.onScreenText.trim();
      final narrationText = scene.narration.text.trim();
      final primaryText = narrationText.isNotEmpty ? narrationText : headline;
      if (primaryText.isEmpty) {
        continue;
      }

      cues.add(
        WebVttCue(
          startMs: startMs,
          endMs: endMs,
          text: primaryText,
          headline: headline.isNotEmpty ? headline : null,
          sceneId: scene.sceneId,
          cueId: scene.sceneId,
        ),
      );
    }

    return List<WebVttCue>.unmodifiable(cues);
  }

  /// Parses a WebVTT timestamp (`HH:MM:SS.mmm` or `MM:SS.mmm`) into
  /// milliseconds, returning `null` if malformed.
  static int? parseTimestampMs(String raw) {
    final trimmed = raw.trim();
    final match = _timestampPattern.firstMatch(trimmed);
    if (match == null) {
      return null;
    }

    final hoursStr = match.group(1);
    final minutesStr = match.group(2)!;
    final secondsStr = match.group(3)!;
    final millisStr = match.group(4);

    final hours = hoursStr == null ? 0 : int.tryParse(hoursStr);
    final minutes = int.tryParse(minutesStr);
    final seconds = int.tryParse(secondsStr);
    if (hours == null || minutes == null || seconds == null) {
      return null;
    }
    if (hours < 0 || minutes < 0 || minutes >= 60 || seconds < 0 || seconds >= 60) {
      return null;
    }

    var millis = 0;
    if (millisStr != null && millisStr.isNotEmpty) {
      final padded = millisStr.padRight(3, '0');
      final parsedMillis = int.tryParse(padded);
      if (parsedMillis == null || parsedMillis < 0 || parsedMillis >= 1000) {
        return null;
      }
      millis = parsedMillis;
    }

    return (((hours * 60) + minutes) * 60 + seconds) * 1000 + millis;
  }

  /// Finds the currently active [WebVttCue] for [positionMs] in a sorted cue
  /// list, or `null` if no cue covers [positionMs].
  static WebVttCue? findActiveCue(List<WebVttCue> cues, int positionMs) {
    if (cues.isEmpty || positionMs < 0) {
      return null;
    }
    for (final cue in cues) {
      if (cue.isActiveAtMs(positionMs)) {
        return cue;
      }
      if (cue.startMs > positionMs) {
        break;
      }
    }
    return null;
  }

  static bool _isNonCueBlockHeader(String firstLine) {
    if (firstLine == 'WEBVTT' ||
        firstLine.startsWith('WEBVTT ') ||
        firstLine.startsWith('WEBVTT\t')) {
      return true;
    }
    if (firstLine == 'NOTE' ||
        firstLine.startsWith('NOTE ') ||
        firstLine.startsWith('NOTE\t')) {
      return true;
    }
    if (firstLine == 'STYLE' ||
        firstLine.startsWith('STYLE ') ||
        firstLine == 'REGION' ||
        firstLine.startsWith('REGION ')) {
      return true;
    }
    return false;
  }

  static String _cleanCueLine(String rawLine) {
    final withoutTags = rawLine.replaceAll(_inlineTagPattern, '');
    final decoded = withoutTags
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&');
    return decoded.trim();
  }
}
