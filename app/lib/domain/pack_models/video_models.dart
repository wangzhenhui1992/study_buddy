import 'common_models.dart';

class VideoStyleGuide {
  const VideoStyleGuide({
    required this.artStyle,
    required this.hostCompanionId,
    required this.voicePersona,
    required this.maxOnScreenCharsPerScene,
  });

  final String artStyle;
  final String hostCompanionId;
  final String voicePersona;
  final int maxOnScreenCharsPerScene;

  factory VideoStyleGuide.fromJson(Map<String, dynamic> json) {
    return VideoStyleGuide(
      artStyle: readRequiredString(json, 'art_style'),
      hostCompanionId: readRequiredString(json, 'host_companion_id'),
      voicePersona: readRequiredString(json, 'voice_persona'),
      maxOnScreenCharsPerScene:
          readRequiredInt(json, 'max_on_screen_chars_per_scene'),
    );
  }
}

class VideoEncodingProfile {
  const VideoEncodingProfile({
    required this.codec,
    required this.audioCodec,
    required this.resolution,
    required this.fps,
    required this.maxSizeMb,
  });

  final String codec;
  final String audioCodec;
  final String resolution;
  final int fps;
  final double maxSizeMb;

  factory VideoEncodingProfile.fromJson(Map<String, dynamic> json) {
    return VideoEncodingProfile(
      codec: readRequiredString(json, 'codec'),
      audioCodec: readRequiredString(json, 'audio_codec'),
      resolution: readRequiredString(json, 'resolution'),
      fps: readRequiredInt(json, 'fps'),
      maxSizeMb: readRequiredDouble(json, 'max_size_mb'),
    );
  }
}

class VideoMediaOutput {
  const VideoMediaOutput({
    required this.videoPath,
    required this.posterPath,
    required this.subtitleVttPath,
    required this.encodingProfile,
  });

  final String videoPath;
  final String posterPath;
  final String subtitleVttPath;
  final VideoEncodingProfile encodingProfile;

  factory VideoMediaOutput.fromJson(Map<String, dynamic> json) {
    return VideoMediaOutput(
      videoPath: readRequiredString(json, 'video_path'),
      posterPath: readRequiredString(json, 'poster_path'),
      subtitleVttPath: readRequiredString(json, 'subtitle_vtt_path'),
      encodingProfile: VideoEncodingProfile.fromJson(
        readRequiredMap(json, 'encoding_profile'),
      ),
    );
  }
}

class VideoScene {
  const VideoScene({
    required this.sceneId,
    required this.beatType,
    required this.startSec,
    required this.durationSec,
    required this.onScreenText,
    required this.narration,
    required this.visualDirection,
    required this.imageGenerationPrompt,
    this.frameAsset,
    required this.companionExpression,
    this.sfxCue,
    this.pauseQuestionId,
  });

  final String sceneId;
  final String beatType;
  final int startSec;
  final int durationSec;
  final String onScreenText;
  final VoiceScript narration;
  final String visualDirection;
  final String imageGenerationPrompt;
  final MediaRef? frameAsset;
  final CompanionExpression companionExpression;
  final String? sfxCue;
  final String? pauseQuestionId;

  factory VideoScene.fromJson(Map<String, dynamic> json) {
    final frameMap = readOptionalMap(json, 'frame_asset');
    return VideoScene(
      sceneId: readRequiredString(json, 'scene_id'),
      beatType: readRequiredString(json, 'beat_type'),
      startSec: readRequiredInt(json, 'start_sec'),
      durationSec: readRequiredInt(json, 'duration_sec'),
      onScreenText: readRequiredString(json, 'on_screen_text'),
      narration: VoiceScript.fromJson(readRequiredMap(json, 'narration')),
      visualDirection: readRequiredString(json, 'visual_direction'),
      imageGenerationPrompt: readRequiredString(json, 'image_generation_prompt'),
      frameAsset: frameMap == null ? null : MediaRef.fromJson(frameMap),
      companionExpression: CompanionExpression.fromWire(
        readRequiredString(json, 'companion_expression'),
      ),
      sfxCue: readOptionalString(json, 'sfx_cue'),
      pauseQuestionId: readOptionalString(json, 'pause_question_id'),
    );
  }
}

class VideoLesson {
  const VideoLesson({
    required this.videoId,
    required this.title,
    required this.grade,
    required this.semester,
    required this.subject,
    this.literacyDomain,
    required this.kpIds,
    required this.scenarios,
    required this.productionStatus,
    required this.targetDurationSec,
    required this.aspectRatio,
    required this.styleGuide,
    required this.mediaOutput,
    required this.fallbackSlideshowReady,
    required this.scenes,
  });

  final String videoId;
  final String title;
  final int grade;
  final String semester;
  final String subject;
  final String? literacyDomain;
  final List<String> kpIds;
  final List<String> scenarios;
  final String productionStatus;
  final int targetDurationSec;
  final String aspectRatio;
  final VideoStyleGuide styleGuide;
  final VideoMediaOutput mediaOutput;
  final bool fallbackSlideshowReady;
  final List<VideoScene> scenes;

  factory VideoLesson.fromJson(Map<String, dynamic> json) {
    return VideoLesson(
      videoId: readRequiredString(json, 'video_id'),
      title: readRequiredString(json, 'title'),
      grade: readRequiredInt(json, 'grade'),
      semester: readRequiredString(json, 'semester'),
      subject: readRequiredString(json, 'subject'),
      literacyDomain: readOptionalString(json, 'literacy_domain'),
      kpIds: readRequiredStringList(json, 'kp_ids'),
      scenarios: readRequiredStringList(json, 'scenarios'),
      productionStatus: readRequiredString(json, 'production_status'),
      targetDurationSec: readRequiredInt(json, 'target_duration_sec'),
      aspectRatio: readRequiredString(json, 'aspect_ratio'),
      styleGuide: VideoStyleGuide.fromJson(readRequiredMap(json, 'style_guide')),
      mediaOutput:
          VideoMediaOutput.fromJson(readRequiredMap(json, 'media_output')),
      fallbackSlideshowReady:
          readRequiredBool(json, 'fallback_slideshow_ready'),
      scenes: List<VideoScene>.unmodifiable(
        readRequiredMapList(json, 'scenes').map(VideoScene.fromJson),
      ),
    );
  }
}

class VideosDocument {
  const VideosDocument({
    required this.schemaVersion,
    required this.packId,
    required this.videos,
  });

  final String schemaVersion;
  final String packId;
  final List<VideoLesson> videos;

  factory VideosDocument.fromJson(Map<String, dynamic> json) {
    return VideosDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      videos: List<VideoLesson>.unmodifiable(
        readRequiredMapList(json, 'videos').map(VideoLesson.fromJson),
      ),
    );
  }
}
