import 'package:material_ui/material_ui.dart';

/// Warm, eye-friendly picture-book color palette tailored for 6-11 year olds
/// on landscape Android tablets (zero harsh black/neon contrasts).
abstract final class StudyBuddyColors {
  static const Color creamCanvas = Color(0xFFFFF9EE);
  static const Color warmPaper = Color(0xFFFFFDF8);
  static const Color softParchment = Color(0xFFF6ECDA);
  static const Color warmSand = Color(0xFFEDE0C8);

  static const Color forestEmerald = Color(0xFF2E8B57);
  static const Color forestLeaf = Color(0xFF56AD6E);
  static const Color forestSoft = Color(0xFFE4F4E7);
  static const Color forestDeep = Color(0xFF1F633E);

  static const Color starlightGold = Color(0xFFF5B700);
  static const Color starlightSoft = Color(0xFFFFF3C4);
  static const Color starlightDeep = Color(0xFFC78A00);

  static const Color warmCoral = Color(0xFFFF7A59);
  static const Color coralSoft = Color(0xFFFFEAE3);
  static const Color coralDeep = Color(0xFFD15436);

  static const Color skyBlue = Color(0xFF6EC6FF);
  static const Color skySoft = Color(0xFFE6F5FF);
  static const Color skyDeep = Color(0xFF338FCC);

  static const Color lavenderSoft = Color(0xFF9E8CE6);
  static const Color lavenderTint = Color(0xFFF1EDFD);
  static const Color lavenderDeep = Color(0xFF6E5BB8);

  static const Color barkBrown = Color(0xFF7A5238);
  static const Color barkSoft = Color(0xFFC99B72);
  static const Color barkDeep = Color(0xFF523523);

  static const Color inkPrimary = Color(0xFF2F2A24);
  static const Color inkSecondary = Color(0xFF6B5D50);
  static const Color outlineWarm = Color(0xFFE3D3BA);

  static const Color gentleRetryBg = Color(0xFFFFF2E2);
  static const Color gentleRetryBorder = Color(0xFFF2A45A);
  static const Color gentleRetryText = Color(0xFF8C4A19);

  /// Minimum child-safe touch target dimensions.
  static const double minButtonHeight = 56.0;
  static const double minAnswerCardHeight = 72.0;
  static const double minTouchSpacing = 12.0;
}

/// Builds the cohesive warm picture-book Material 3 theme for Study Buddy.
ThemeData buildStudyBuddyTheme() {
  const colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: StudyBuddyColors.forestEmerald,
    onPrimary: Colors.white,
    secondary: StudyBuddyColors.starlightGold,
    onSecondary: StudyBuddyColors.inkPrimary,
    tertiary: StudyBuddyColors.skyBlue,
    onTertiary: StudyBuddyColors.inkPrimary,
    error: StudyBuddyColors.warmCoral,
    onError: Colors.white,
    surface: StudyBuddyColors.warmPaper,
    onSurface: StudyBuddyColors.inkPrimary,
    outline: StudyBuddyColors.outlineWarm,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: StudyBuddyColors.creamCanvas,
    fontFamilyFallback: const <String>[
      'Noto Sans SC',
      'Noto Sans Symbols 2',
      'PingFang SC',
      'Microsoft YaHei',
      'sans-serif',
    ],
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        color: StudyBuddyColors.inkPrimary,
        height: 1.25,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: StudyBuddyColors.inkPrimary,
        height: 1.3,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: StudyBuddyColors.inkPrimary,
        height: 1.3,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: StudyBuddyColors.inkPrimary,
        height: 1.35,
      ),
      bodyLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: StudyBuddyColors.inkPrimary,
        height: 1.45,
      ),
      bodyMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: StudyBuddyColors.inkSecondary,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: StudyBuddyColors.inkPrimary,
      ),
    ),
    cardTheme: CardThemeData(
      color: StudyBuddyColors.warmPaper,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(
          color: StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: StudyBuddyColors.warmPaper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: StudyBuddyColors.forestEmerald,
          width: 2.5,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: StudyBuddyColors.warmPaper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(
          color: StudyBuddyColors.outlineWarm,
          width: 2.5,
        ),
      ),
    ),
  );
}
