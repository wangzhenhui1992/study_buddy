import 'package:material_ui/material_ui.dart';

import 'study_buddy_theme.dart';

/// Visual metadata for curriculum `subject` enum values defined in
/// `content-spec/schemas/common.schema.json`.
class SubjectVisualMeta {
  const SubjectVisualMeta({
    required this.subjectCode,
    required this.label,
    required this.pinyin,
    required this.icon,
    required this.accentColor,
    required this.softBgColor,
    required this.shadowColor,
  });

  final String subjectCode;
  final String label;
  final String pinyin;
  final IconData icon;
  final Color accentColor;
  final Color softBgColor;
  final Color shadowColor;
}

/// Visual metadata for the 7 `literacy_domain` enum values defined in
/// `content-spec/schemas/common.schema.json`.
class LiteracyDomainMeta {
  const LiteracyDomainMeta({
    required this.domainCode,
    required this.title,
    required this.pinyin,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.softBgColor,
    required this.shadowColor,
  });

  final String domainCode;
  final String title;
  final String pinyin;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final Color softBgColor;
  final Color shadowColor;
}

/// Pure presentation lookup tables strictly mapping JSON Schema enum values
/// (never pack content IDs) to warm picture-book Chinese labels, icons, and colors.
abstract final class CurriculumMetadataStyle {
  static const List<String> kPreferredSubjectOrder = <String>[
    'math',
    'chinese',
    'english',
    'literacy',
  ];

  static const List<LiteracyDomainMeta> kAllLiteracyDomains =
      <LiteracyDomainMeta>[
    LiteracyDomainMeta(
      domainCode: 'daily_habits',
      title: '生活习惯与环保',
      pinyin: 'shēng huó xí guàn',
      subtitle: '垃圾分类、整理书包、规律作息',
      icon: Icons.eco_rounded,
      accentColor: StudyBuddyColors.forestEmerald,
      softBgColor: StudyBuddyColors.forestSoft,
      shadowColor: StudyBuddyColors.forestDeep,
    ),
    LiteracyDomainMeta(
      domainCode: 'science',
      title: '科学探究与自然',
      pinyin: 'kē xué tàn jiū',
      subtitle: '动植物奥秘、四季变化、小小实验',
      icon: Icons.science_rounded,
      accentColor: StudyBuddyColors.skyDeep,
      softBgColor: StudyBuddyColors.skySoft,
      shadowColor: Color(0xFF216D9E),
    ),
    LiteracyDomainMeta(
      domainCode: 'safety_health',
      title: '安全健康与防护',
      pinyin: 'ān quán jiàn kāng',
      subtitle: '交通出行、护眼运动、居家安全',
      icon: Icons.health_and_safety_rounded,
      accentColor: StudyBuddyColors.warmCoral,
      softBgColor: StudyBuddyColors.coralSoft,
      shadowColor: StudyBuddyColors.coralDeep,
    ),
    LiteracyDomainMeta(
      domainCode: 'logic_thinking',
      title: '逻辑思维与启蒙',
      pinyin: 'luó jí sī wéi',
      subtitle: '规律推理、图形拼搭、趣味迷宫',
      icon: Icons.extension_rounded,
      accentColor: StudyBuddyColors.lavenderDeep,
      softBgColor: StudyBuddyColors.lavenderTint,
      shadowColor: Color(0xFF4F3E94),
    ),
    LiteracyDomainMeta(
      domainCode: 'reading',
      title: '绘本阅读与表达',
      pinyin: 'huì běn yuè dú',
      subtitle: '故事复述、情绪理解、快乐朗读',
      icon: Icons.auto_stories_rounded,
      accentColor: StudyBuddyColors.starlightDeep,
      softBgColor: StudyBuddyColors.starlightSoft,
      shadowColor: Color(0xFF9C6B00),
    ),
    LiteracyDomainMeta(
      domainCode: 'art_aesthetics',
      title: '艺术审美与创造',
      pinyin: 'yì shù shěn měi',
      subtitle: '色彩搭配、节奏韵律、手工创意',
      icon: Icons.palette_rounded,
      accentColor: Color(0xFFD46A8E),
      softBgColor: Color(0xFFFFEDF3),
      shadowColor: Color(0xFFA64566),
    ),
    LiteracyDomainMeta(
      domainCode: 'geography_history',
      title: '城市人文与地理',
      pinyin: 'chéng shì rén wén',
      subtitle: '上海地标、传统节日、世界风情',
      icon: Icons.public_rounded,
      accentColor: StudyBuddyColors.barkBrown,
      softBgColor: StudyBuddyColors.softParchment,
      shadowColor: StudyBuddyColors.barkDeep,
    ),
  ];

  static SubjectVisualMeta subjectMeta(String subject) {
    switch (subject) {
      case 'math':
        return const SubjectVisualMeta(
          subjectCode: 'math',
          label: '数学',
          pinyin: 'shù xué',
          icon: Icons.calculate_rounded,
          accentColor: StudyBuddyColors.skyDeep,
          softBgColor: StudyBuddyColors.skySoft,
          shadowColor: Color(0xFF216D9E),
        );
      case 'chinese':
        return const SubjectVisualMeta(
          subjectCode: 'chinese',
          label: '语文',
          pinyin: 'yǔ wén',
          icon: Icons.menu_book_rounded,
          accentColor: StudyBuddyColors.warmCoral,
          softBgColor: StudyBuddyColors.coralSoft,
          shadowColor: StudyBuddyColors.coralDeep,
        );
      case 'english':
        return const SubjectVisualMeta(
          subjectCode: 'english',
          label: '英语',
          pinyin: 'yīng yǔ',
          icon: Icons.record_voice_over_rounded,
          accentColor: StudyBuddyColors.lavenderDeep,
          softBgColor: StudyBuddyColors.lavenderTint,
          shadowColor: Color(0xFF4F3E94),
        );
      case 'literacy':
        return const SubjectVisualMeta(
          subjectCode: 'literacy',
          label: '综合素养',
          pinyin: 'zōng hé sù yǎng',
          icon: Icons.eco_rounded,
          accentColor: StudyBuddyColors.forestEmerald,
          softBgColor: StudyBuddyColors.forestSoft,
          shadowColor: StudyBuddyColors.forestDeep,
        );
      default:
        return SubjectVisualMeta(
          subjectCode: subject,
          label: subject,
          pinyin: '',
          icon: Icons.auto_awesome_rounded,
          accentColor: StudyBuddyColors.barkBrown,
          softBgColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.barkDeep,
        );
    }
  }

  static LiteracyDomainMeta literacyDomainMeta(String? domainCode) {
    for (final item in kAllLiteracyDomains) {
      if (item.domainCode == domainCode) {
        return item;
      }
    }
    return kAllLiteracyDomains.first;
  }

  static String materialTypeLabel(String materialType) {
    switch (materialType) {
      case 'preview_guide':
        return '预习导学卡';
      case 'concept_card':
        return '概念小卡';
      case 'picture_reading':
        return '绘本精读';
      case 'audio_chant':
        return '儿歌韵律';
      case 'mini_experiment':
        return '趣味小实验';
      case 'safety_story':
        return '生活小故事';
      default:
        return '探索导学';
    }
  }

  static String gameplayTypeLabel(String gameplayType) {
    switch (gameplayType) {
      case 'single_choice_visual':
        return '看图单选';
      case 'multi_choice_visual':
        return '多多益善';
      case 'true_false_visual':
        return '小小法官';
      case 'matching_pairs':
        return '好朋友连线';
      case 'sorting_buckets':
        return '分类投篮';
      case 'ordering_sequence':
        return '排序接龙';
      case 'fill_blank_tiles':
        return '数字填卡';
      case 'audio_listen_pick':
        return '听音选图';
      case 'speak_repeat':
        return '大声跟读';
      case 'step_by_step_guided':
        return '分步解谜';
      case 'spot_and_tap':
        return '绘本寻宝';
      default:
        return '趣味互动';
    }
  }

  static String errorTagLabel(String errorTag) {
    switch (errorTag) {
      case 'counting_off_by_one':
        return '数数差一步';
      case 'make_ten_split_error':
        return '凑十小迷糊';
      case 'word_problem_relation_error':
        return '加减关系混淆';
      case 'similar_char_confusion':
        return '形近字小分身';
      case 'sound_meaning_mismatch':
        return '音义对应偏差';
      case 'category_boundary_error':
        return '分类边界混淆';
      case 'order_sequence_error':
        return '顺序排错啦';
      case 'detail_missed':
        return '漏看小细节';
      default:
        return errorTag.replaceAll('_', ' ');
    }
  }
}
