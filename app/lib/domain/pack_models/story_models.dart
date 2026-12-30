import 'common_models.dart';

class IslandDistrict {
  const IslandDistrict({
    required this.districtId,
    required this.name,
    this.subject,
    required this.description,
    this.icon,
  });

  final String districtId;
  final String name;
  final String? subject;
  final String description;
  final MediaRef? icon;

  factory IslandDistrict.fromJson(Map<String, dynamic> json) {
    final iconMap = readOptionalMap(json, 'icon');
    return IslandDistrict(
      districtId: readRequiredString(json, 'district_id'),
      name: readRequiredString(json, 'name'),
      subject: readOptionalString(json, 'subject'),
      description: readRequiredString(json, 'description'),
      icon: iconMap == null ? null : MediaRef.fromJson(iconMap),
    );
  }
}

class IslandDefinition {
  const IslandDefinition({
    required this.islandId,
    required this.grade,
    required this.title,
    required this.subtitle,
    required this.themeColor,
    required this.backgroundVisual,
    required this.districts,
  });

  final String islandId;
  final int grade;
  final String title;
  final String subtitle;
  final String themeColor;
  final MediaRef backgroundVisual;
  final List<IslandDistrict> districts;

  factory IslandDefinition.fromJson(Map<String, dynamic> json) {
    return IslandDefinition(
      islandId: readRequiredString(json, 'island_id'),
      grade: readRequiredInt(json, 'grade'),
      title: readRequiredString(json, 'title'),
      subtitle: readRequiredString(json, 'subtitle'),
      themeColor: readRequiredString(json, 'theme_color'),
      backgroundVisual:
          MediaRef.fromJson(readRequiredMap(json, 'background_visual')),
      districts: List<IslandDistrict>.unmodifiable(
        readRequiredMapList(json, 'districts').map(IslandDistrict.fromJson),
      ),
    );
  }
}

class StoryChoice {
  const StoryChoice({
    required this.choiceId,
    required this.label,
    required this.nextNodeId,
    this.bondDelta = 0,
  });

  final String choiceId;
  final String label;
  final String nextNodeId;
  final int bondDelta;

  factory StoryChoice.fromJson(Map<String, dynamic> json) {
    return StoryChoice(
      choiceId: readRequiredString(json, 'choice_id'),
      label: readRequiredString(json, 'label'),
      nextNodeId: readRequiredString(json, 'next_node_id'),
      bondDelta: readOptionalInt(json, 'bond_delta') ?? 0,
    );
  }
}

class StoryNode {
  const StoryNode({
    required this.nodeId,
    required this.speakerType,
    this.speakerId,
    required this.speakerName,
    required this.expression,
    required this.text,
    this.pinyinText,
    required this.voiceScript,
    this.background,
    this.nextNodeId,
    this.choices = const <StoryChoice>[],
    this.isEnding = false,
    this.rewardIds = const <String>[],
  });

  final String nodeId;
  final String speakerType;
  final String? speakerId;
  final String speakerName;
  final CompanionExpression expression;
  final String text;
  final String? pinyinText;
  final VoiceScript voiceScript;
  final MediaRef? background;
  final String? nextNodeId;
  final List<StoryChoice> choices;
  final bool isEnding;
  final List<String> rewardIds;

  bool get hasChoices => choices.isNotEmpty;

  factory StoryNode.fromJson(Map<String, dynamic> json) {
    final bgMap = readOptionalMap(json, 'background');
    return StoryNode(
      nodeId: readRequiredString(json, 'node_id'),
      speakerType: readRequiredString(json, 'speaker_type'),
      speakerId: readOptionalString(json, 'speaker_id'),
      speakerName: readRequiredString(json, 'speaker_name'),
      expression: CompanionExpression.fromWire(
        readRequiredString(json, 'expression'),
      ),
      text: readRequiredString(json, 'text'),
      pinyinText: readOptionalString(json, 'pinyin_text'),
      voiceScript: VoiceScript.fromJson(readRequiredMap(json, 'voice_script')),
      background: bgMap == null ? null : MediaRef.fromJson(bgMap),
      nextNodeId: readOptionalString(json, 'next_node_id'),
      choices: List<StoryChoice>.unmodifiable(
        readOptionalMapList(json, 'choices').map(StoryChoice.fromJson),
      ),
      isEnding: readOptionalBool(json, 'is_ending') ?? false,
      rewardIds: readOptionalStringList(json, 'reward_ids'),
    );
  }
}

class StorybookPage {
  const StorybookPage({
    required this.pageId,
    required this.title,
    required this.summaryText,
    required this.voiceScript,
    required this.visual,
  });

  final String pageId;
  final String title;
  final String summaryText;
  final VoiceScript voiceScript;
  final MediaRef visual;

  factory StorybookPage.fromJson(Map<String, dynamic> json) {
    return StorybookPage(
      pageId: readRequiredString(json, 'page_id'),
      title: readRequiredString(json, 'title'),
      summaryText: readRequiredString(json, 'summary_text'),
      voiceScript: VoiceScript.fromJson(readRequiredMap(json, 'voice_script')),
      visual: MediaRef.fromJson(readRequiredMap(json, 'visual')),
    );
  }
}

class StoryChapter {
  const StoryChapter({
    required this.storyId,
    required this.islandId,
    required this.title,
    required this.triggerType,
    this.triggerTargetId,
    required this.entryNodeId,
    required this.nodes,
    this.storybookPage,
  });

  final String storyId;
  final String islandId;
  final String title;
  final String triggerType;
  final String? triggerTargetId;
  final String entryNodeId;
  final List<StoryNode> nodes;
  final StorybookPage? storybookPage;

  factory StoryChapter.fromJson(Map<String, dynamic> json) {
    final pageMap = readOptionalMap(json, 'storybook_page');
    return StoryChapter(
      storyId: readRequiredString(json, 'story_id'),
      islandId: readRequiredString(json, 'island_id'),
      title: readRequiredString(json, 'title'),
      triggerType: readRequiredString(json, 'trigger_type'),
      triggerTargetId: readOptionalString(json, 'trigger_target_id'),
      entryNodeId: readRequiredString(json, 'entry_node_id'),
      nodes: List<StoryNode>.unmodifiable(
        readRequiredMapList(json, 'nodes').map(StoryNode.fromJson),
      ),
      storybookPage: pageMap == null ? null : StorybookPage.fromJson(pageMap),
    );
  }
}

class StoriesDocument {
  const StoriesDocument({
    required this.schemaVersion,
    required this.packId,
    required this.islands,
    required this.stories,
  });

  final String schemaVersion;
  final String packId;
  final List<IslandDefinition> islands;
  final List<StoryChapter> stories;

  factory StoriesDocument.fromJson(Map<String, dynamic> json) {
    return StoriesDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      islands: List<IslandDefinition>.unmodifiable(
        readRequiredMapList(json, 'islands').map(IslandDefinition.fromJson),
      ),
      stories: List<StoryChapter>.unmodifiable(
        readRequiredMapList(json, 'stories').map(StoryChapter.fromJson),
      ),
    );
  }
}
