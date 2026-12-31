/// Pure-Dart local calendar date, month, and ISO-8601 week key helpers shared
/// across quests, streaks, pacing, and learning reports.
///
/// All day-difference arithmetic normalizes parsed calendar dates to
/// `DateTime.utc(year, month, day)` so daylight-saving transitions never skew
/// day counts.
class LocalDateKeys {
  const LocalDateKeys._();

  static final RegExp _dateKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Formats [date] as local calendar `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Formats [date] as local month `YYYY-MM`.
  static String formatMonthKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// Formats [epochMs] as local calendar `YYYY-MM-DD`.
  static String dateKeyFromEpochMs(int epochMs, {bool isUtc = false}) {
    return formatDateKey(
      DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: isUtc),
    );
  }

  /// Formats [date] as ISO-8601 week key `YYYY-Www` (Monday = start of week).
  static String formatIsoWeekKey(DateTime date) {
    final utcDate = DateTime.utc(date.year, date.month, date.day);
    // ISO week belongs to the year containing its Thursday.
    final thursday = utcDate.add(Duration(days: 4 - utcDate.weekday));
    final isoYear = thursday.year;
    final jan1 = DateTime.utc(isoYear, 1, 1);
    final dayOfYear = thursday.difference(jan1).inDays + 1;
    final weekNumber = ((dayOfYear - 1) ~/ 7) + 1;
    return '${isoYear.toString().padLeft(4, '0')}-W'
        '${weekNumber.toString().padLeft(2, '0')}';
  }

  /// Parses a strict `YYYY-MM-DD` string into a normalized UTC calendar date,
  /// or returns `null` if invalid (e.g. `2026-02-30`).
  static DateTime? parseDateKeyUtc(String dateKey) {
    final match = _dateKeyPattern.firstMatch(dateKey.trim());
    if (match == null) {
      return null;
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final candidate = DateTime.utc(year, month, day);
    if (candidate.year != year ||
        candidate.month != month ||
        candidate.day != day) {
      return null;
    }
    return candidate;
  }

  /// Returns exact signed calendar day difference `toDateKey - fromDateKey`.
  /// Returns `null` if either key is malformed.
  static int? calendarDaysBetween(String fromDateKey, String toDateKey) {
    final from = parseDateKeyUtc(fromDateKey);
    final to = parseDateKeyUtc(toDateKey);
    if (from == null || to == null) {
      return null;
    }
    return to.difference(from).inDays;
  }

  /// Adds [days] calendar days to [dateKey] and returns the formatted `YYYY-MM-DD`.
  static String addCalendarDays(String dateKey, int days) {
    final parsed = parseDateKeyUtc(dateKey);
    if (parsed == null) {
      throw ArgumentError.value(dateKey, 'dateKey', 'Expected YYYY-MM-DD');
    }
    final shifted = parsed.add(Duration(days: days));
    return formatDateKey(shifted);
  }

  /// Returns the trailing [days] local calendar date keys ending at [localNow]
  /// inclusive, ordered oldest -> newest.
  static List<String> trailingDateKeys(DateTime localNow, {int days = 7}) {
    final safeDays = days < 1 ? 1 : days;
    final endKey = formatDateKey(localNow);
    return List<String>.unmodifiable(<String>[
      for (var offset = safeDays - 1; offset >= 0; offset--)
        addCalendarDays(endKey, -offset),
    ]);
  }
}
