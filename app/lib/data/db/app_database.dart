import 'package:drift/drift.dart';

part 'app_database.g.dart';

class ChildProfilesTable extends Table {
  @override
  String get tableName => 'child_profiles';

  TextColumn get id => text()();
  TextColumn get nickname => text()();
  TextColumn get avatarId => text().named('avatar_id')();
  IntColumn get grade => integer()();
  TextColumn get semester => text()();
  IntColumn get level => integer().withDefault(const Constant(1))();
  IntColumn get xp => integer().withDefault(const Constant(0))();
  IntColumn get stardust => integer().withDefault(const Constant(0))();
  TextColumn get activeCompanionId => text().named('active_companion_id')();
  BoolColumn get onboardingCompleted =>
      boolean().named('onboarding_completed').withDefault(const Constant(false))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class InstalledPacksTable extends Table {
  @override
  String get tableName => 'installed_packs';

  TextColumn get packId => text().named('pack_id')();
  TextColumn get version => text()();
  IntColumn get editionYear => integer().named('edition_year')();
  TextColumn get source => text()();
  TextColumn get checksum => text()();
  IntColumn get installedAt => integer().named('installed_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{packId};
}

class KpMasteryTable extends Table {
  @override
  String get tableName => 'kp_mastery';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get kpId => text().named('kp_id')();
  RealColumn get masteryScore =>
      real().named('mastery_score').withDefault(const Constant(0.0))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get correctCount =>
      integer().named('correct_count').withDefault(const Constant(0))();
  IntColumn get lastPracticedAt => integer().named('last_practiced_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId, kpId};
}

class DungeonProgressTable extends Table {
  @override
  String get tableName => 'dungeon_progress';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get dungeonId => text().named('dungeon_id')();
  IntColumn get bestStars =>
      integer().named('best_stars').withDefault(const Constant(0))();
  IntColumn get clearCount =>
      integer().named('clear_count').withDefault(const Constant(0))();
  BoolColumn get unlocked => boolean().withDefault(const Constant(false))();
  IntColumn get lastClearedAt => integer().named('last_cleared_at').nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId, dungeonId};
}

class CompanionStatesTable extends Table {
  @override
  String get tableName => 'companion_states';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get companionId => text().named('companion_id')();
  IntColumn get bondPoints =>
      integer().named('bond_points').withDefault(const Constant(0))();
  IntColumn get evolutionStage =>
      integer().named('evolution_stage').withDefault(const Constant(1))();
  TextColumn get equippedPetGearId =>
      text().named('equipped_pet_gear_id').nullable()();
  IntColumn get unlockedAt => integer().named('unlocked_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey =>
      <Column<Object>>{profileId, companionId};
}

class InventoryItemsTable extends Table {
  @override
  String get tableName => 'inventory_items';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get rewardId => text().named('reward_id')();
  TextColumn get category => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  IntColumn get upgradeLevel =>
      integer().named('upgrade_level').withDefault(const Constant(1))();
  TextColumn get equippedSlot => text().named('equipped_slot').nullable()();
  IntColumn get unlockedAt => integer().named('unlocked_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId, rewardId};
}

class StoryProgressTable extends Table {
  @override
  String get tableName => 'story_progress';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get storyId => text().named('story_id')();
  TextColumn get storybookPageId =>
      text().named('storybook_page_id').nullable()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  TextColumn get lastChoiceIdsJson =>
      text().named('last_choice_ids_json').withDefault(const Constant('[]'))();
  IntColumn get completedAt => integer().named('completed_at').nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId, storyId};
}

@TableIndex(name: 'idx_session_logs_profile_time', columns: {#profileId, #createdAt})
class SessionLogsTable extends Table {
  @override
  String get tableName => 'session_logs';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileId => text().named('profile_id')();
  TextColumn get dungeonId => text().named('dungeon_id')();
  TextColumn get scenarioType => text().named('scenario_type')();
  TextColumn get subject => text()();
  IntColumn get durationSec => integer().named('duration_sec')();
  IntColumn get correctCount => integer().named('correct_count')();
  IntColumn get totalCount => integer().named('total_count')();
  RealColumn get correctRate => real().named('correct_rate')();
  IntColumn get hintsUsed => integer().named('hints_used')();
  IntColumn get starsEarned => integer().named('stars_earned')();
  IntColumn get xpEarned => integer().named('xp_earned')();
  IntColumn get stardustEarned => integer().named('stardust_earned')();
  IntColumn get createdAt => integer().named('created_at')();
}

@TableIndex(name: 'idx_mistake_records_profile_review', columns: {#profileId, #nextReviewAt})
class MistakeRecordsTable extends Table {
  @override
  String get tableName => 'mistake_records';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileId => text().named('profile_id')();
  TextColumn get questionId => text().named('question_id')();
  TextColumn get kpId => text().named('kp_id')();
  TextColumn get wrongAnswerJson => text().named('wrong_answer_json')();
  TextColumn get errorTagsJson =>
      text().named('error_tags_json').withDefault(const Constant('[]'))();
  IntColumn get srsStage =>
      integer().named('srs_stage').withDefault(const Constant(0))();
  IntColumn get nextReviewAt => integer().named('next_review_at')();
  IntColumn get resolvedAt => integer().named('resolved_at').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
}

@TableIndex(name: 'idx_daily_quests_profile_date', columns: {#profileId, #dateKey})
class DailyQuestsTable extends Table {
  @override
  String get tableName => 'daily_quests';

  TextColumn get id => text()();
  TextColumn get profileId => text().named('profile_id')();
  TextColumn get dateKey => text().named('date_key')();
  TextColumn get templateId => text().named('template_id')();
  TextColumn get cadence => text()();
  IntColumn get targetCount => integer().named('target_count')();
  IntColumn get progressCount =>
      integer().named('progress_count').withDefault(const Constant(0))();
  BoolColumn get claimed => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class ParentSettingsTable extends Table {
  @override
  String get tableName => 'parent_settings';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get pinHash => text().named('pin_hash').nullable()();
  TextColumn get enabledGradesJson =>
      text().named('enabled_grades_json').withDefault(const Constant('[1]'))();
  TextColumn get enabledSubjectsJson => text()
      .named('enabled_subjects_json')
      .withDefault(const Constant('["chinese","math","english","literacy"]'))();
  IntColumn get dailyLimitMinutes =>
      integer().named('daily_limit_minutes').withDefault(const Constant(40))();
  IntColumn get eyeRestIntervalMinutes => integer()
      .named('eye_rest_interval_minutes')
      .withDefault(const Constant(20))();
  IntColumn get dailyQuestTarget =>
      integer().named('daily_quest_target').withDefault(const Constant(3))();
  BoolColumn get bgmEnabled =>
      boolean().named('bgm_enabled').withDefault(const Constant(true))();
  BoolColumn get sfxEnabled =>
      boolean().named('sfx_enabled').withDefault(const Constant(true))();
  BoolColumn get voiceAutoPlay =>
      boolean().named('voice_auto_play').withDefault(const Constant(true))();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId};
}

class StreakStatesTable extends Table {
  @override
  String get tableName => 'streak_states';

  TextColumn get profileId => text().named('profile_id')();
  IntColumn get currentStreak =>
      integer().named('current_streak').withDefault(const Constant(0))();
  IntColumn get longestStreak =>
      integer().named('longest_streak').withDefault(const Constant(0))();
  TextColumn get lastCheckinDateKey =>
      text().named('last_checkin_date_key').nullable()();
  TextColumn get restCardMonthKey => text().named('rest_card_month_key')();
  IntColumn get restCardsRemaining =>
      integer().named('rest_cards_remaining').withDefault(const Constant(2))();
  TextColumn get checkedInDatesJson => text()
      .named('checked_in_dates_json')
      .withDefault(const Constant('[]'))();
  TextColumn get restCardUsedDatesJson => text()
      .named('rest_card_used_dates_json')
      .withDefault(const Constant('[]'))();
  TextColumn get claimedMilestonesJson => text()
      .named('claimed_milestones_json')
      .withDefault(const Constant('[]'))();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId};
}

class ShopWeeklyPurchasesTable extends Table {
  @override
  String get tableName => 'shop_weekly_purchases';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get weekKey => text().named('week_key')();
  TextColumn get shopItemId => text().named('shop_item_id')();
  IntColumn get purchasedCount =>
      integer().named('purchased_count').withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey =>
      <Column<Object>>{profileId, weekKey, shopItemId};
}

class DailyPacingStatesTable extends Table {
  @override
  String get tableName => 'daily_pacing_states';

  TextColumn get profileId => text().named('profile_id')();
  TextColumn get dateKey => text().named('date_key')();
  IntColumn get accumulatedSec =>
      integer().named('accumulated_sec').withDefault(const Constant(0))();
  IntColumn get continuousSec =>
      integer().named('continuous_sec').withDefault(const Constant(0))();
  IntColumn get extraGrantedMinutes => integer()
      .named('extra_granted_minutes')
      .withDefault(const Constant(0))();
  IntColumn get eyeRestBreaksTaken => integer()
      .named('eye_rest_breaks_taken')
      .withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{profileId, dateKey};
}

@DriftDatabase(
  tables: <Type>[
    ChildProfilesTable,
    InstalledPacksTable,
    KpMasteryTable,
    DungeonProgressTable,
    CompanionStatesTable,
    InventoryItemsTable,
    StoryProgressTable,
    SessionLogsTable,
    MistakeRecordsTable,
    DailyQuestsTable,
    ParentSettingsTable,
    StreakStatesTable,
    ShopWeeklyPurchasesTable,
    DailyPacingStatesTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {this.databaseFilePath});

  /// On-disk SQLite path when opened with a file-backed executor; `null` for
  /// in-memory test databases. Used by the offline `.sbk` backup service.
  final String? databaseFilePath;

  static const int currentSchemaVersion = 2;

  @override
  int get schemaVersion => currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            if (!await _tableExists('streak_states')) {
              await m.createTable(streakStatesTable);
            }
            if (!await _tableExists('shop_weekly_purchases')) {
              await m.createTable(shopWeeklyPurchasesTable);
            }
            if (!await _tableExists('daily_pacing_states')) {
              await m.createTable(dailyPacingStatesTable);
            }
          }
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<bool> _tableExists(String tableName) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: <Variable<Object>>[Variable.withString(tableName)],
    ).get();
    return rows.isNotEmpty;
  }

  /// Writes a single-file, transaction-consistent SQLite snapshot (with no WAL
  /// sidecars) to [destinationPath] using SQLite `VACUUM INTO`.
  Future<void> exportSnapshotToPath(String destinationPath) async {
    await customStatement(
      'VACUUM INTO ?',
      <Object>[destinationPath],
    );
  }

  /// Runs `PRAGMA integrity_check` and returns `true` iff SQLite reports `ok`.
  Future<bool> checkIntegrity() async {
    final rows = await customSelect('PRAGMA integrity_check').get();
    if (rows.length != 1) {
      return false;
    }
    final firstValue = rows.first.data.values.first;
    return firstValue?.toString().toLowerCase() == 'ok';
  }

  /// Returns SQLite's `PRAGMA user_version` for backup/migration verification.
  Future<int> readUserVersion() async {
    final row = await customSelect('PRAGMA user_version').getSingle();
    final value = row.data.values.first;
    return (value as num).toInt();
  }
}
