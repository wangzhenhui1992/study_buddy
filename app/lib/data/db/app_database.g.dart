// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ChildProfilesTableTable extends ChildProfilesTable
    with TableInfo<$ChildProfilesTableTable, ChildProfilesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChildProfilesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nicknameMeta = const VerificationMeta(
    'nickname',
  );
  @override
  late final GeneratedColumn<String> nickname = GeneratedColumn<String>(
    'nickname',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _avatarIdMeta = const VerificationMeta(
    'avatarId',
  );
  @override
  late final GeneratedColumn<String> avatarId = GeneratedColumn<String>(
    'avatar_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gradeMeta = const VerificationMeta('grade');
  @override
  late final GeneratedColumn<int> grade = GeneratedColumn<int>(
    'grade',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _semesterMeta = const VerificationMeta(
    'semester',
  );
  @override
  late final GeneratedColumn<String> semester = GeneratedColumn<String>(
    'semester',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<int> level = GeneratedColumn<int>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _xpMeta = const VerificationMeta('xp');
  @override
  late final GeneratedColumn<int> xp = GeneratedColumn<int>(
    'xp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _stardustMeta = const VerificationMeta(
    'stardust',
  );
  @override
  late final GeneratedColumn<int> stardust = GeneratedColumn<int>(
    'stardust',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _activeCompanionIdMeta = const VerificationMeta(
    'activeCompanionId',
  );
  @override
  late final GeneratedColumn<String> activeCompanionId =
      GeneratedColumn<String>(
        'active_companion_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _onboardingCompletedMeta =
      const VerificationMeta('onboardingCompleted');
  @override
  late final GeneratedColumn<bool> onboardingCompleted = GeneratedColumn<bool>(
    'onboarding_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("onboarding_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nickname,
    avatarId,
    grade,
    semester,
    level,
    xp,
    stardust,
    activeCompanionId,
    onboardingCompleted,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'child_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChildProfilesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nickname')) {
      context.handle(
        _nicknameMeta,
        nickname.isAcceptableOrUnknown(data['nickname']!, _nicknameMeta),
      );
    } else if (isInserting) {
      context.missing(_nicknameMeta);
    }
    if (data.containsKey('avatar_id')) {
      context.handle(
        _avatarIdMeta,
        avatarId.isAcceptableOrUnknown(data['avatar_id']!, _avatarIdMeta),
      );
    } else if (isInserting) {
      context.missing(_avatarIdMeta);
    }
    if (data.containsKey('grade')) {
      context.handle(
        _gradeMeta,
        grade.isAcceptableOrUnknown(data['grade']!, _gradeMeta),
      );
    } else if (isInserting) {
      context.missing(_gradeMeta);
    }
    if (data.containsKey('semester')) {
      context.handle(
        _semesterMeta,
        semester.isAcceptableOrUnknown(data['semester']!, _semesterMeta),
      );
    } else if (isInserting) {
      context.missing(_semesterMeta);
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    }
    if (data.containsKey('xp')) {
      context.handle(_xpMeta, xp.isAcceptableOrUnknown(data['xp']!, _xpMeta));
    }
    if (data.containsKey('stardust')) {
      context.handle(
        _stardustMeta,
        stardust.isAcceptableOrUnknown(data['stardust']!, _stardustMeta),
      );
    }
    if (data.containsKey('active_companion_id')) {
      context.handle(
        _activeCompanionIdMeta,
        activeCompanionId.isAcceptableOrUnknown(
          data['active_companion_id']!,
          _activeCompanionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activeCompanionIdMeta);
    }
    if (data.containsKey('onboarding_completed')) {
      context.handle(
        _onboardingCompletedMeta,
        onboardingCompleted.isAcceptableOrUnknown(
          data['onboarding_completed']!,
          _onboardingCompletedMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChildProfilesTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChildProfilesTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nickname: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nickname'],
      )!,
      avatarId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_id'],
      )!,
      grade: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}grade'],
      )!,
      semester: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}semester'],
      )!,
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level'],
      )!,
      xp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}xp'],
      )!,
      stardust: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stardust'],
      )!,
      activeCompanionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_companion_id'],
      )!,
      onboardingCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}onboarding_completed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ChildProfilesTableTable createAlias(String alias) {
    return $ChildProfilesTableTable(attachedDatabase, alias);
  }
}

class ChildProfilesTableData extends DataClass
    implements Insertable<ChildProfilesTableData> {
  final String id;
  final String nickname;
  final String avatarId;
  final int grade;
  final String semester;
  final int level;
  final int xp;
  final int stardust;
  final String activeCompanionId;
  final bool onboardingCompleted;
  final int createdAt;
  final int updatedAt;
  const ChildProfilesTableData({
    required this.id,
    required this.nickname,
    required this.avatarId,
    required this.grade,
    required this.semester,
    required this.level,
    required this.xp,
    required this.stardust,
    required this.activeCompanionId,
    required this.onboardingCompleted,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nickname'] = Variable<String>(nickname);
    map['avatar_id'] = Variable<String>(avatarId);
    map['grade'] = Variable<int>(grade);
    map['semester'] = Variable<String>(semester);
    map['level'] = Variable<int>(level);
    map['xp'] = Variable<int>(xp);
    map['stardust'] = Variable<int>(stardust);
    map['active_companion_id'] = Variable<String>(activeCompanionId);
    map['onboarding_completed'] = Variable<bool>(onboardingCompleted);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ChildProfilesTableCompanion toCompanion(bool nullToAbsent) {
    return ChildProfilesTableCompanion(
      id: Value(id),
      nickname: Value(nickname),
      avatarId: Value(avatarId),
      grade: Value(grade),
      semester: Value(semester),
      level: Value(level),
      xp: Value(xp),
      stardust: Value(stardust),
      activeCompanionId: Value(activeCompanionId),
      onboardingCompleted: Value(onboardingCompleted),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ChildProfilesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChildProfilesTableData(
      id: serializer.fromJson<String>(json['id']),
      nickname: serializer.fromJson<String>(json['nickname']),
      avatarId: serializer.fromJson<String>(json['avatarId']),
      grade: serializer.fromJson<int>(json['grade']),
      semester: serializer.fromJson<String>(json['semester']),
      level: serializer.fromJson<int>(json['level']),
      xp: serializer.fromJson<int>(json['xp']),
      stardust: serializer.fromJson<int>(json['stardust']),
      activeCompanionId: serializer.fromJson<String>(json['activeCompanionId']),
      onboardingCompleted: serializer.fromJson<bool>(
        json['onboardingCompleted'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nickname': serializer.toJson<String>(nickname),
      'avatarId': serializer.toJson<String>(avatarId),
      'grade': serializer.toJson<int>(grade),
      'semester': serializer.toJson<String>(semester),
      'level': serializer.toJson<int>(level),
      'xp': serializer.toJson<int>(xp),
      'stardust': serializer.toJson<int>(stardust),
      'activeCompanionId': serializer.toJson<String>(activeCompanionId),
      'onboardingCompleted': serializer.toJson<bool>(onboardingCompleted),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ChildProfilesTableData copyWith({
    String? id,
    String? nickname,
    String? avatarId,
    int? grade,
    String? semester,
    int? level,
    int? xp,
    int? stardust,
    String? activeCompanionId,
    bool? onboardingCompleted,
    int? createdAt,
    int? updatedAt,
  }) => ChildProfilesTableData(
    id: id ?? this.id,
    nickname: nickname ?? this.nickname,
    avatarId: avatarId ?? this.avatarId,
    grade: grade ?? this.grade,
    semester: semester ?? this.semester,
    level: level ?? this.level,
    xp: xp ?? this.xp,
    stardust: stardust ?? this.stardust,
    activeCompanionId: activeCompanionId ?? this.activeCompanionId,
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ChildProfilesTableData copyWithCompanion(ChildProfilesTableCompanion data) {
    return ChildProfilesTableData(
      id: data.id.present ? data.id.value : this.id,
      nickname: data.nickname.present ? data.nickname.value : this.nickname,
      avatarId: data.avatarId.present ? data.avatarId.value : this.avatarId,
      grade: data.grade.present ? data.grade.value : this.grade,
      semester: data.semester.present ? data.semester.value : this.semester,
      level: data.level.present ? data.level.value : this.level,
      xp: data.xp.present ? data.xp.value : this.xp,
      stardust: data.stardust.present ? data.stardust.value : this.stardust,
      activeCompanionId: data.activeCompanionId.present
          ? data.activeCompanionId.value
          : this.activeCompanionId,
      onboardingCompleted: data.onboardingCompleted.present
          ? data.onboardingCompleted.value
          : this.onboardingCompleted,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChildProfilesTableData(')
          ..write('id: $id, ')
          ..write('nickname: $nickname, ')
          ..write('avatarId: $avatarId, ')
          ..write('grade: $grade, ')
          ..write('semester: $semester, ')
          ..write('level: $level, ')
          ..write('xp: $xp, ')
          ..write('stardust: $stardust, ')
          ..write('activeCompanionId: $activeCompanionId, ')
          ..write('onboardingCompleted: $onboardingCompleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nickname,
    avatarId,
    grade,
    semester,
    level,
    xp,
    stardust,
    activeCompanionId,
    onboardingCompleted,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChildProfilesTableData &&
          other.id == this.id &&
          other.nickname == this.nickname &&
          other.avatarId == this.avatarId &&
          other.grade == this.grade &&
          other.semester == this.semester &&
          other.level == this.level &&
          other.xp == this.xp &&
          other.stardust == this.stardust &&
          other.activeCompanionId == this.activeCompanionId &&
          other.onboardingCompleted == this.onboardingCompleted &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ChildProfilesTableCompanion
    extends UpdateCompanion<ChildProfilesTableData> {
  final Value<String> id;
  final Value<String> nickname;
  final Value<String> avatarId;
  final Value<int> grade;
  final Value<String> semester;
  final Value<int> level;
  final Value<int> xp;
  final Value<int> stardust;
  final Value<String> activeCompanionId;
  final Value<bool> onboardingCompleted;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ChildProfilesTableCompanion({
    this.id = const Value.absent(),
    this.nickname = const Value.absent(),
    this.avatarId = const Value.absent(),
    this.grade = const Value.absent(),
    this.semester = const Value.absent(),
    this.level = const Value.absent(),
    this.xp = const Value.absent(),
    this.stardust = const Value.absent(),
    this.activeCompanionId = const Value.absent(),
    this.onboardingCompleted = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChildProfilesTableCompanion.insert({
    required String id,
    required String nickname,
    required String avatarId,
    required int grade,
    required String semester,
    this.level = const Value.absent(),
    this.xp = const Value.absent(),
    this.stardust = const Value.absent(),
    required String activeCompanionId,
    this.onboardingCompleted = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nickname = Value(nickname),
       avatarId = Value(avatarId),
       grade = Value(grade),
       semester = Value(semester),
       activeCompanionId = Value(activeCompanionId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ChildProfilesTableData> custom({
    Expression<String>? id,
    Expression<String>? nickname,
    Expression<String>? avatarId,
    Expression<int>? grade,
    Expression<String>? semester,
    Expression<int>? level,
    Expression<int>? xp,
    Expression<int>? stardust,
    Expression<String>? activeCompanionId,
    Expression<bool>? onboardingCompleted,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nickname != null) 'nickname': nickname,
      if (avatarId != null) 'avatar_id': avatarId,
      if (grade != null) 'grade': grade,
      if (semester != null) 'semester': semester,
      if (level != null) 'level': level,
      if (xp != null) 'xp': xp,
      if (stardust != null) 'stardust': stardust,
      if (activeCompanionId != null) 'active_companion_id': activeCompanionId,
      if (onboardingCompleted != null)
        'onboarding_completed': onboardingCompleted,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChildProfilesTableCompanion copyWith({
    Value<String>? id,
    Value<String>? nickname,
    Value<String>? avatarId,
    Value<int>? grade,
    Value<String>? semester,
    Value<int>? level,
    Value<int>? xp,
    Value<int>? stardust,
    Value<String>? activeCompanionId,
    Value<bool>? onboardingCompleted,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ChildProfilesTableCompanion(
      id: id ?? this.id,
      nickname: nickname ?? this.nickname,
      avatarId: avatarId ?? this.avatarId,
      grade: grade ?? this.grade,
      semester: semester ?? this.semester,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      stardust: stardust ?? this.stardust,
      activeCompanionId: activeCompanionId ?? this.activeCompanionId,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nickname.present) {
      map['nickname'] = Variable<String>(nickname.value);
    }
    if (avatarId.present) {
      map['avatar_id'] = Variable<String>(avatarId.value);
    }
    if (grade.present) {
      map['grade'] = Variable<int>(grade.value);
    }
    if (semester.present) {
      map['semester'] = Variable<String>(semester.value);
    }
    if (level.present) {
      map['level'] = Variable<int>(level.value);
    }
    if (xp.present) {
      map['xp'] = Variable<int>(xp.value);
    }
    if (stardust.present) {
      map['stardust'] = Variable<int>(stardust.value);
    }
    if (activeCompanionId.present) {
      map['active_companion_id'] = Variable<String>(activeCompanionId.value);
    }
    if (onboardingCompleted.present) {
      map['onboarding_completed'] = Variable<bool>(onboardingCompleted.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChildProfilesTableCompanion(')
          ..write('id: $id, ')
          ..write('nickname: $nickname, ')
          ..write('avatarId: $avatarId, ')
          ..write('grade: $grade, ')
          ..write('semester: $semester, ')
          ..write('level: $level, ')
          ..write('xp: $xp, ')
          ..write('stardust: $stardust, ')
          ..write('activeCompanionId: $activeCompanionId, ')
          ..write('onboardingCompleted: $onboardingCompleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InstalledPacksTableTable extends InstalledPacksTable
    with TableInfo<$InstalledPacksTableTable, InstalledPacksTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InstalledPacksTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _packIdMeta = const VerificationMeta('packId');
  @override
  late final GeneratedColumn<String> packId = GeneratedColumn<String>(
    'pack_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _editionYearMeta = const VerificationMeta(
    'editionYear',
  );
  @override
  late final GeneratedColumn<int> editionYear = GeneratedColumn<int>(
    'edition_year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checksumMeta = const VerificationMeta(
    'checksum',
  );
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
    'checksum',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _installedAtMeta = const VerificationMeta(
    'installedAt',
  );
  @override
  late final GeneratedColumn<int> installedAt = GeneratedColumn<int>(
    'installed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    packId,
    version,
    editionYear,
    source,
    checksum,
    installedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'installed_packs';
  @override
  VerificationContext validateIntegrity(
    Insertable<InstalledPacksTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('pack_id')) {
      context.handle(
        _packIdMeta,
        packId.isAcceptableOrUnknown(data['pack_id']!, _packIdMeta),
      );
    } else if (isInserting) {
      context.missing(_packIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('edition_year')) {
      context.handle(
        _editionYearMeta,
        editionYear.isAcceptableOrUnknown(
          data['edition_year']!,
          _editionYearMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_editionYearMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('checksum')) {
      context.handle(
        _checksumMeta,
        checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta),
      );
    } else if (isInserting) {
      context.missing(_checksumMeta);
    }
    if (data.containsKey('installed_at')) {
      context.handle(
        _installedAtMeta,
        installedAt.isAcceptableOrUnknown(
          data['installed_at']!,
          _installedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_installedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {packId};
  @override
  InstalledPacksTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InstalledPacksTableData(
      packId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pack_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      )!,
      editionYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edition_year'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum'],
      )!,
      installedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}installed_at'],
      )!,
    );
  }

  @override
  $InstalledPacksTableTable createAlias(String alias) {
    return $InstalledPacksTableTable(attachedDatabase, alias);
  }
}

class InstalledPacksTableData extends DataClass
    implements Insertable<InstalledPacksTableData> {
  final String packId;
  final String version;
  final int editionYear;
  final String source;
  final String checksum;
  final int installedAt;
  const InstalledPacksTableData({
    required this.packId,
    required this.version,
    required this.editionYear,
    required this.source,
    required this.checksum,
    required this.installedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pack_id'] = Variable<String>(packId);
    map['version'] = Variable<String>(version);
    map['edition_year'] = Variable<int>(editionYear);
    map['source'] = Variable<String>(source);
    map['checksum'] = Variable<String>(checksum);
    map['installed_at'] = Variable<int>(installedAt);
    return map;
  }

  InstalledPacksTableCompanion toCompanion(bool nullToAbsent) {
    return InstalledPacksTableCompanion(
      packId: Value(packId),
      version: Value(version),
      editionYear: Value(editionYear),
      source: Value(source),
      checksum: Value(checksum),
      installedAt: Value(installedAt),
    );
  }

  factory InstalledPacksTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InstalledPacksTableData(
      packId: serializer.fromJson<String>(json['packId']),
      version: serializer.fromJson<String>(json['version']),
      editionYear: serializer.fromJson<int>(json['editionYear']),
      source: serializer.fromJson<String>(json['source']),
      checksum: serializer.fromJson<String>(json['checksum']),
      installedAt: serializer.fromJson<int>(json['installedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'packId': serializer.toJson<String>(packId),
      'version': serializer.toJson<String>(version),
      'editionYear': serializer.toJson<int>(editionYear),
      'source': serializer.toJson<String>(source),
      'checksum': serializer.toJson<String>(checksum),
      'installedAt': serializer.toJson<int>(installedAt),
    };
  }

  InstalledPacksTableData copyWith({
    String? packId,
    String? version,
    int? editionYear,
    String? source,
    String? checksum,
    int? installedAt,
  }) => InstalledPacksTableData(
    packId: packId ?? this.packId,
    version: version ?? this.version,
    editionYear: editionYear ?? this.editionYear,
    source: source ?? this.source,
    checksum: checksum ?? this.checksum,
    installedAt: installedAt ?? this.installedAt,
  );
  InstalledPacksTableData copyWithCompanion(InstalledPacksTableCompanion data) {
    return InstalledPacksTableData(
      packId: data.packId.present ? data.packId.value : this.packId,
      version: data.version.present ? data.version.value : this.version,
      editionYear: data.editionYear.present
          ? data.editionYear.value
          : this.editionYear,
      source: data.source.present ? data.source.value : this.source,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      installedAt: data.installedAt.present
          ? data.installedAt.value
          : this.installedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPacksTableData(')
          ..write('packId: $packId, ')
          ..write('version: $version, ')
          ..write('editionYear: $editionYear, ')
          ..write('source: $source, ')
          ..write('checksum: $checksum, ')
          ..write('installedAt: $installedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(packId, version, editionYear, source, checksum, installedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstalledPacksTableData &&
          other.packId == this.packId &&
          other.version == this.version &&
          other.editionYear == this.editionYear &&
          other.source == this.source &&
          other.checksum == this.checksum &&
          other.installedAt == this.installedAt);
}

class InstalledPacksTableCompanion
    extends UpdateCompanion<InstalledPacksTableData> {
  final Value<String> packId;
  final Value<String> version;
  final Value<int> editionYear;
  final Value<String> source;
  final Value<String> checksum;
  final Value<int> installedAt;
  final Value<int> rowid;
  const InstalledPacksTableCompanion({
    this.packId = const Value.absent(),
    this.version = const Value.absent(),
    this.editionYear = const Value.absent(),
    this.source = const Value.absent(),
    this.checksum = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InstalledPacksTableCompanion.insert({
    required String packId,
    required String version,
    required int editionYear,
    required String source,
    required String checksum,
    required int installedAt,
    this.rowid = const Value.absent(),
  }) : packId = Value(packId),
       version = Value(version),
       editionYear = Value(editionYear),
       source = Value(source),
       checksum = Value(checksum),
       installedAt = Value(installedAt);
  static Insertable<InstalledPacksTableData> custom({
    Expression<String>? packId,
    Expression<String>? version,
    Expression<int>? editionYear,
    Expression<String>? source,
    Expression<String>? checksum,
    Expression<int>? installedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (packId != null) 'pack_id': packId,
      if (version != null) 'version': version,
      if (editionYear != null) 'edition_year': editionYear,
      if (source != null) 'source': source,
      if (checksum != null) 'checksum': checksum,
      if (installedAt != null) 'installed_at': installedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InstalledPacksTableCompanion copyWith({
    Value<String>? packId,
    Value<String>? version,
    Value<int>? editionYear,
    Value<String>? source,
    Value<String>? checksum,
    Value<int>? installedAt,
    Value<int>? rowid,
  }) {
    return InstalledPacksTableCompanion(
      packId: packId ?? this.packId,
      version: version ?? this.version,
      editionYear: editionYear ?? this.editionYear,
      source: source ?? this.source,
      checksum: checksum ?? this.checksum,
      installedAt: installedAt ?? this.installedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (packId.present) {
      map['pack_id'] = Variable<String>(packId.value);
    }
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (editionYear.present) {
      map['edition_year'] = Variable<int>(editionYear.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<int>(installedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPacksTableCompanion(')
          ..write('packId: $packId, ')
          ..write('version: $version, ')
          ..write('editionYear: $editionYear, ')
          ..write('source: $source, ')
          ..write('checksum: $checksum, ')
          ..write('installedAt: $installedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KpMasteryTableTable extends KpMasteryTable
    with TableInfo<$KpMasteryTableTable, KpMasteryTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KpMasteryTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kpIdMeta = const VerificationMeta('kpId');
  @override
  late final GeneratedColumn<String> kpId = GeneratedColumn<String>(
    'kp_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _masteryScoreMeta = const VerificationMeta(
    'masteryScore',
  );
  @override
  late final GeneratedColumn<double> masteryScore = GeneratedColumn<double>(
    'mastery_score',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _correctCountMeta = const VerificationMeta(
    'correctCount',
  );
  @override
  late final GeneratedColumn<int> correctCount = GeneratedColumn<int>(
    'correct_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastPracticedAtMeta = const VerificationMeta(
    'lastPracticedAt',
  );
  @override
  late final GeneratedColumn<int> lastPracticedAt = GeneratedColumn<int>(
    'last_practiced_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    kpId,
    masteryScore,
    attempts,
    correctCount,
    lastPracticedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'kp_mastery';
  @override
  VerificationContext validateIntegrity(
    Insertable<KpMasteryTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('kp_id')) {
      context.handle(
        _kpIdMeta,
        kpId.isAcceptableOrUnknown(data['kp_id']!, _kpIdMeta),
      );
    } else if (isInserting) {
      context.missing(_kpIdMeta);
    }
    if (data.containsKey('mastery_score')) {
      context.handle(
        _masteryScoreMeta,
        masteryScore.isAcceptableOrUnknown(
          data['mastery_score']!,
          _masteryScoreMeta,
        ),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('correct_count')) {
      context.handle(
        _correctCountMeta,
        correctCount.isAcceptableOrUnknown(
          data['correct_count']!,
          _correctCountMeta,
        ),
      );
    }
    if (data.containsKey('last_practiced_at')) {
      context.handle(
        _lastPracticedAtMeta,
        lastPracticedAt.isAcceptableOrUnknown(
          data['last_practiced_at']!,
          _lastPracticedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastPracticedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, kpId};
  @override
  KpMasteryTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KpMasteryTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      kpId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kp_id'],
      )!,
      masteryScore: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}mastery_score'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      correctCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}correct_count'],
      )!,
      lastPracticedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_practiced_at'],
      )!,
    );
  }

  @override
  $KpMasteryTableTable createAlias(String alias) {
    return $KpMasteryTableTable(attachedDatabase, alias);
  }
}

class KpMasteryTableData extends DataClass
    implements Insertable<KpMasteryTableData> {
  final String profileId;
  final String kpId;
  final double masteryScore;
  final int attempts;
  final int correctCount;
  final int lastPracticedAt;
  const KpMasteryTableData({
    required this.profileId,
    required this.kpId,
    required this.masteryScore,
    required this.attempts,
    required this.correctCount,
    required this.lastPracticedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['kp_id'] = Variable<String>(kpId);
    map['mastery_score'] = Variable<double>(masteryScore);
    map['attempts'] = Variable<int>(attempts);
    map['correct_count'] = Variable<int>(correctCount);
    map['last_practiced_at'] = Variable<int>(lastPracticedAt);
    return map;
  }

  KpMasteryTableCompanion toCompanion(bool nullToAbsent) {
    return KpMasteryTableCompanion(
      profileId: Value(profileId),
      kpId: Value(kpId),
      masteryScore: Value(masteryScore),
      attempts: Value(attempts),
      correctCount: Value(correctCount),
      lastPracticedAt: Value(lastPracticedAt),
    );
  }

  factory KpMasteryTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KpMasteryTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      kpId: serializer.fromJson<String>(json['kpId']),
      masteryScore: serializer.fromJson<double>(json['masteryScore']),
      attempts: serializer.fromJson<int>(json['attempts']),
      correctCount: serializer.fromJson<int>(json['correctCount']),
      lastPracticedAt: serializer.fromJson<int>(json['lastPracticedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'kpId': serializer.toJson<String>(kpId),
      'masteryScore': serializer.toJson<double>(masteryScore),
      'attempts': serializer.toJson<int>(attempts),
      'correctCount': serializer.toJson<int>(correctCount),
      'lastPracticedAt': serializer.toJson<int>(lastPracticedAt),
    };
  }

  KpMasteryTableData copyWith({
    String? profileId,
    String? kpId,
    double? masteryScore,
    int? attempts,
    int? correctCount,
    int? lastPracticedAt,
  }) => KpMasteryTableData(
    profileId: profileId ?? this.profileId,
    kpId: kpId ?? this.kpId,
    masteryScore: masteryScore ?? this.masteryScore,
    attempts: attempts ?? this.attempts,
    correctCount: correctCount ?? this.correctCount,
    lastPracticedAt: lastPracticedAt ?? this.lastPracticedAt,
  );
  KpMasteryTableData copyWithCompanion(KpMasteryTableCompanion data) {
    return KpMasteryTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      kpId: data.kpId.present ? data.kpId.value : this.kpId,
      masteryScore: data.masteryScore.present
          ? data.masteryScore.value
          : this.masteryScore,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      correctCount: data.correctCount.present
          ? data.correctCount.value
          : this.correctCount,
      lastPracticedAt: data.lastPracticedAt.present
          ? data.lastPracticedAt.value
          : this.lastPracticedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KpMasteryTableData(')
          ..write('profileId: $profileId, ')
          ..write('kpId: $kpId, ')
          ..write('masteryScore: $masteryScore, ')
          ..write('attempts: $attempts, ')
          ..write('correctCount: $correctCount, ')
          ..write('lastPracticedAt: $lastPracticedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    kpId,
    masteryScore,
    attempts,
    correctCount,
    lastPracticedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KpMasteryTableData &&
          other.profileId == this.profileId &&
          other.kpId == this.kpId &&
          other.masteryScore == this.masteryScore &&
          other.attempts == this.attempts &&
          other.correctCount == this.correctCount &&
          other.lastPracticedAt == this.lastPracticedAt);
}

class KpMasteryTableCompanion extends UpdateCompanion<KpMasteryTableData> {
  final Value<String> profileId;
  final Value<String> kpId;
  final Value<double> masteryScore;
  final Value<int> attempts;
  final Value<int> correctCount;
  final Value<int> lastPracticedAt;
  final Value<int> rowid;
  const KpMasteryTableCompanion({
    this.profileId = const Value.absent(),
    this.kpId = const Value.absent(),
    this.masteryScore = const Value.absent(),
    this.attempts = const Value.absent(),
    this.correctCount = const Value.absent(),
    this.lastPracticedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KpMasteryTableCompanion.insert({
    required String profileId,
    required String kpId,
    this.masteryScore = const Value.absent(),
    this.attempts = const Value.absent(),
    this.correctCount = const Value.absent(),
    required int lastPracticedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       kpId = Value(kpId),
       lastPracticedAt = Value(lastPracticedAt);
  static Insertable<KpMasteryTableData> custom({
    Expression<String>? profileId,
    Expression<String>? kpId,
    Expression<double>? masteryScore,
    Expression<int>? attempts,
    Expression<int>? correctCount,
    Expression<int>? lastPracticedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (kpId != null) 'kp_id': kpId,
      if (masteryScore != null) 'mastery_score': masteryScore,
      if (attempts != null) 'attempts': attempts,
      if (correctCount != null) 'correct_count': correctCount,
      if (lastPracticedAt != null) 'last_practiced_at': lastPracticedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KpMasteryTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? kpId,
    Value<double>? masteryScore,
    Value<int>? attempts,
    Value<int>? correctCount,
    Value<int>? lastPracticedAt,
    Value<int>? rowid,
  }) {
    return KpMasteryTableCompanion(
      profileId: profileId ?? this.profileId,
      kpId: kpId ?? this.kpId,
      masteryScore: masteryScore ?? this.masteryScore,
      attempts: attempts ?? this.attempts,
      correctCount: correctCount ?? this.correctCount,
      lastPracticedAt: lastPracticedAt ?? this.lastPracticedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (kpId.present) {
      map['kp_id'] = Variable<String>(kpId.value);
    }
    if (masteryScore.present) {
      map['mastery_score'] = Variable<double>(masteryScore.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (correctCount.present) {
      map['correct_count'] = Variable<int>(correctCount.value);
    }
    if (lastPracticedAt.present) {
      map['last_practiced_at'] = Variable<int>(lastPracticedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KpMasteryTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('kpId: $kpId, ')
          ..write('masteryScore: $masteryScore, ')
          ..write('attempts: $attempts, ')
          ..write('correctCount: $correctCount, ')
          ..write('lastPracticedAt: $lastPracticedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DungeonProgressTableTable extends DungeonProgressTable
    with TableInfo<$DungeonProgressTableTable, DungeonProgressTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DungeonProgressTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dungeonIdMeta = const VerificationMeta(
    'dungeonId',
  );
  @override
  late final GeneratedColumn<String> dungeonId = GeneratedColumn<String>(
    'dungeon_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bestStarsMeta = const VerificationMeta(
    'bestStars',
  );
  @override
  late final GeneratedColumn<int> bestStars = GeneratedColumn<int>(
    'best_stars',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _clearCountMeta = const VerificationMeta(
    'clearCount',
  );
  @override
  late final GeneratedColumn<int> clearCount = GeneratedColumn<int>(
    'clear_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _unlockedMeta = const VerificationMeta(
    'unlocked',
  );
  @override
  late final GeneratedColumn<bool> unlocked = GeneratedColumn<bool>(
    'unlocked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("unlocked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastClearedAtMeta = const VerificationMeta(
    'lastClearedAt',
  );
  @override
  late final GeneratedColumn<int> lastClearedAt = GeneratedColumn<int>(
    'last_cleared_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    dungeonId,
    bestStars,
    clearCount,
    unlocked,
    lastClearedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dungeon_progress';
  @override
  VerificationContext validateIntegrity(
    Insertable<DungeonProgressTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('dungeon_id')) {
      context.handle(
        _dungeonIdMeta,
        dungeonId.isAcceptableOrUnknown(data['dungeon_id']!, _dungeonIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dungeonIdMeta);
    }
    if (data.containsKey('best_stars')) {
      context.handle(
        _bestStarsMeta,
        bestStars.isAcceptableOrUnknown(data['best_stars']!, _bestStarsMeta),
      );
    }
    if (data.containsKey('clear_count')) {
      context.handle(
        _clearCountMeta,
        clearCount.isAcceptableOrUnknown(data['clear_count']!, _clearCountMeta),
      );
    }
    if (data.containsKey('unlocked')) {
      context.handle(
        _unlockedMeta,
        unlocked.isAcceptableOrUnknown(data['unlocked']!, _unlockedMeta),
      );
    }
    if (data.containsKey('last_cleared_at')) {
      context.handle(
        _lastClearedAtMeta,
        lastClearedAt.isAcceptableOrUnknown(
          data['last_cleared_at']!,
          _lastClearedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, dungeonId};
  @override
  DungeonProgressTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DungeonProgressTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      dungeonId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dungeon_id'],
      )!,
      bestStars: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}best_stars'],
      )!,
      clearCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}clear_count'],
      )!,
      unlocked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}unlocked'],
      )!,
      lastClearedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_cleared_at'],
      ),
    );
  }

  @override
  $DungeonProgressTableTable createAlias(String alias) {
    return $DungeonProgressTableTable(attachedDatabase, alias);
  }
}

class DungeonProgressTableData extends DataClass
    implements Insertable<DungeonProgressTableData> {
  final String profileId;
  final String dungeonId;
  final int bestStars;
  final int clearCount;
  final bool unlocked;
  final int? lastClearedAt;
  const DungeonProgressTableData({
    required this.profileId,
    required this.dungeonId,
    required this.bestStars,
    required this.clearCount,
    required this.unlocked,
    this.lastClearedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['dungeon_id'] = Variable<String>(dungeonId);
    map['best_stars'] = Variable<int>(bestStars);
    map['clear_count'] = Variable<int>(clearCount);
    map['unlocked'] = Variable<bool>(unlocked);
    if (!nullToAbsent || lastClearedAt != null) {
      map['last_cleared_at'] = Variable<int>(lastClearedAt);
    }
    return map;
  }

  DungeonProgressTableCompanion toCompanion(bool nullToAbsent) {
    return DungeonProgressTableCompanion(
      profileId: Value(profileId),
      dungeonId: Value(dungeonId),
      bestStars: Value(bestStars),
      clearCount: Value(clearCount),
      unlocked: Value(unlocked),
      lastClearedAt: lastClearedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastClearedAt),
    );
  }

  factory DungeonProgressTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DungeonProgressTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      dungeonId: serializer.fromJson<String>(json['dungeonId']),
      bestStars: serializer.fromJson<int>(json['bestStars']),
      clearCount: serializer.fromJson<int>(json['clearCount']),
      unlocked: serializer.fromJson<bool>(json['unlocked']),
      lastClearedAt: serializer.fromJson<int?>(json['lastClearedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'dungeonId': serializer.toJson<String>(dungeonId),
      'bestStars': serializer.toJson<int>(bestStars),
      'clearCount': serializer.toJson<int>(clearCount),
      'unlocked': serializer.toJson<bool>(unlocked),
      'lastClearedAt': serializer.toJson<int?>(lastClearedAt),
    };
  }

  DungeonProgressTableData copyWith({
    String? profileId,
    String? dungeonId,
    int? bestStars,
    int? clearCount,
    bool? unlocked,
    Value<int?> lastClearedAt = const Value.absent(),
  }) => DungeonProgressTableData(
    profileId: profileId ?? this.profileId,
    dungeonId: dungeonId ?? this.dungeonId,
    bestStars: bestStars ?? this.bestStars,
    clearCount: clearCount ?? this.clearCount,
    unlocked: unlocked ?? this.unlocked,
    lastClearedAt: lastClearedAt.present
        ? lastClearedAt.value
        : this.lastClearedAt,
  );
  DungeonProgressTableData copyWithCompanion(
    DungeonProgressTableCompanion data,
  ) {
    return DungeonProgressTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      dungeonId: data.dungeonId.present ? data.dungeonId.value : this.dungeonId,
      bestStars: data.bestStars.present ? data.bestStars.value : this.bestStars,
      clearCount: data.clearCount.present
          ? data.clearCount.value
          : this.clearCount,
      unlocked: data.unlocked.present ? data.unlocked.value : this.unlocked,
      lastClearedAt: data.lastClearedAt.present
          ? data.lastClearedAt.value
          : this.lastClearedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DungeonProgressTableData(')
          ..write('profileId: $profileId, ')
          ..write('dungeonId: $dungeonId, ')
          ..write('bestStars: $bestStars, ')
          ..write('clearCount: $clearCount, ')
          ..write('unlocked: $unlocked, ')
          ..write('lastClearedAt: $lastClearedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    dungeonId,
    bestStars,
    clearCount,
    unlocked,
    lastClearedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DungeonProgressTableData &&
          other.profileId == this.profileId &&
          other.dungeonId == this.dungeonId &&
          other.bestStars == this.bestStars &&
          other.clearCount == this.clearCount &&
          other.unlocked == this.unlocked &&
          other.lastClearedAt == this.lastClearedAt);
}

class DungeonProgressTableCompanion
    extends UpdateCompanion<DungeonProgressTableData> {
  final Value<String> profileId;
  final Value<String> dungeonId;
  final Value<int> bestStars;
  final Value<int> clearCount;
  final Value<bool> unlocked;
  final Value<int?> lastClearedAt;
  final Value<int> rowid;
  const DungeonProgressTableCompanion({
    this.profileId = const Value.absent(),
    this.dungeonId = const Value.absent(),
    this.bestStars = const Value.absent(),
    this.clearCount = const Value.absent(),
    this.unlocked = const Value.absent(),
    this.lastClearedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DungeonProgressTableCompanion.insert({
    required String profileId,
    required String dungeonId,
    this.bestStars = const Value.absent(),
    this.clearCount = const Value.absent(),
    this.unlocked = const Value.absent(),
    this.lastClearedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       dungeonId = Value(dungeonId);
  static Insertable<DungeonProgressTableData> custom({
    Expression<String>? profileId,
    Expression<String>? dungeonId,
    Expression<int>? bestStars,
    Expression<int>? clearCount,
    Expression<bool>? unlocked,
    Expression<int>? lastClearedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (dungeonId != null) 'dungeon_id': dungeonId,
      if (bestStars != null) 'best_stars': bestStars,
      if (clearCount != null) 'clear_count': clearCount,
      if (unlocked != null) 'unlocked': unlocked,
      if (lastClearedAt != null) 'last_cleared_at': lastClearedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DungeonProgressTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? dungeonId,
    Value<int>? bestStars,
    Value<int>? clearCount,
    Value<bool>? unlocked,
    Value<int?>? lastClearedAt,
    Value<int>? rowid,
  }) {
    return DungeonProgressTableCompanion(
      profileId: profileId ?? this.profileId,
      dungeonId: dungeonId ?? this.dungeonId,
      bestStars: bestStars ?? this.bestStars,
      clearCount: clearCount ?? this.clearCount,
      unlocked: unlocked ?? this.unlocked,
      lastClearedAt: lastClearedAt ?? this.lastClearedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (dungeonId.present) {
      map['dungeon_id'] = Variable<String>(dungeonId.value);
    }
    if (bestStars.present) {
      map['best_stars'] = Variable<int>(bestStars.value);
    }
    if (clearCount.present) {
      map['clear_count'] = Variable<int>(clearCount.value);
    }
    if (unlocked.present) {
      map['unlocked'] = Variable<bool>(unlocked.value);
    }
    if (lastClearedAt.present) {
      map['last_cleared_at'] = Variable<int>(lastClearedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DungeonProgressTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('dungeonId: $dungeonId, ')
          ..write('bestStars: $bestStars, ')
          ..write('clearCount: $clearCount, ')
          ..write('unlocked: $unlocked, ')
          ..write('lastClearedAt: $lastClearedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CompanionStatesTableTable extends CompanionStatesTable
    with TableInfo<$CompanionStatesTableTable, CompanionStatesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CompanionStatesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _companionIdMeta = const VerificationMeta(
    'companionId',
  );
  @override
  late final GeneratedColumn<String> companionId = GeneratedColumn<String>(
    'companion_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bondPointsMeta = const VerificationMeta(
    'bondPoints',
  );
  @override
  late final GeneratedColumn<int> bondPoints = GeneratedColumn<int>(
    'bond_points',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _evolutionStageMeta = const VerificationMeta(
    'evolutionStage',
  );
  @override
  late final GeneratedColumn<int> evolutionStage = GeneratedColumn<int>(
    'evolution_stage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _equippedPetGearIdMeta = const VerificationMeta(
    'equippedPetGearId',
  );
  @override
  late final GeneratedColumn<String> equippedPetGearId =
      GeneratedColumn<String>(
        'equipped_pet_gear_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _unlockedAtMeta = const VerificationMeta(
    'unlockedAt',
  );
  @override
  late final GeneratedColumn<int> unlockedAt = GeneratedColumn<int>(
    'unlocked_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    companionId,
    bondPoints,
    evolutionStage,
    equippedPetGearId,
    unlockedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'companion_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<CompanionStatesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('companion_id')) {
      context.handle(
        _companionIdMeta,
        companionId.isAcceptableOrUnknown(
          data['companion_id']!,
          _companionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_companionIdMeta);
    }
    if (data.containsKey('bond_points')) {
      context.handle(
        _bondPointsMeta,
        bondPoints.isAcceptableOrUnknown(data['bond_points']!, _bondPointsMeta),
      );
    }
    if (data.containsKey('evolution_stage')) {
      context.handle(
        _evolutionStageMeta,
        evolutionStage.isAcceptableOrUnknown(
          data['evolution_stage']!,
          _evolutionStageMeta,
        ),
      );
    }
    if (data.containsKey('equipped_pet_gear_id')) {
      context.handle(
        _equippedPetGearIdMeta,
        equippedPetGearId.isAcceptableOrUnknown(
          data['equipped_pet_gear_id']!,
          _equippedPetGearIdMeta,
        ),
      );
    }
    if (data.containsKey('unlocked_at')) {
      context.handle(
        _unlockedAtMeta,
        unlockedAt.isAcceptableOrUnknown(data['unlocked_at']!, _unlockedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_unlockedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, companionId};
  @override
  CompanionStatesTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CompanionStatesTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      companionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}companion_id'],
      )!,
      bondPoints: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bond_points'],
      )!,
      evolutionStage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}evolution_stage'],
      )!,
      equippedPetGearId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipped_pet_gear_id'],
      ),
      unlockedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unlocked_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CompanionStatesTableTable createAlias(String alias) {
    return $CompanionStatesTableTable(attachedDatabase, alias);
  }
}

class CompanionStatesTableData extends DataClass
    implements Insertable<CompanionStatesTableData> {
  final String profileId;
  final String companionId;
  final int bondPoints;
  final int evolutionStage;
  final String? equippedPetGearId;
  final int unlockedAt;
  final int updatedAt;
  const CompanionStatesTableData({
    required this.profileId,
    required this.companionId,
    required this.bondPoints,
    required this.evolutionStage,
    this.equippedPetGearId,
    required this.unlockedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['companion_id'] = Variable<String>(companionId);
    map['bond_points'] = Variable<int>(bondPoints);
    map['evolution_stage'] = Variable<int>(evolutionStage);
    if (!nullToAbsent || equippedPetGearId != null) {
      map['equipped_pet_gear_id'] = Variable<String>(equippedPetGearId);
    }
    map['unlocked_at'] = Variable<int>(unlockedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  CompanionStatesTableCompanion toCompanion(bool nullToAbsent) {
    return CompanionStatesTableCompanion(
      profileId: Value(profileId),
      companionId: Value(companionId),
      bondPoints: Value(bondPoints),
      evolutionStage: Value(evolutionStage),
      equippedPetGearId: equippedPetGearId == null && nullToAbsent
          ? const Value.absent()
          : Value(equippedPetGearId),
      unlockedAt: Value(unlockedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory CompanionStatesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CompanionStatesTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      companionId: serializer.fromJson<String>(json['companionId']),
      bondPoints: serializer.fromJson<int>(json['bondPoints']),
      evolutionStage: serializer.fromJson<int>(json['evolutionStage']),
      equippedPetGearId: serializer.fromJson<String?>(
        json['equippedPetGearId'],
      ),
      unlockedAt: serializer.fromJson<int>(json['unlockedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'companionId': serializer.toJson<String>(companionId),
      'bondPoints': serializer.toJson<int>(bondPoints),
      'evolutionStage': serializer.toJson<int>(evolutionStage),
      'equippedPetGearId': serializer.toJson<String?>(equippedPetGearId),
      'unlockedAt': serializer.toJson<int>(unlockedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  CompanionStatesTableData copyWith({
    String? profileId,
    String? companionId,
    int? bondPoints,
    int? evolutionStage,
    Value<String?> equippedPetGearId = const Value.absent(),
    int? unlockedAt,
    int? updatedAt,
  }) => CompanionStatesTableData(
    profileId: profileId ?? this.profileId,
    companionId: companionId ?? this.companionId,
    bondPoints: bondPoints ?? this.bondPoints,
    evolutionStage: evolutionStage ?? this.evolutionStage,
    equippedPetGearId: equippedPetGearId.present
        ? equippedPetGearId.value
        : this.equippedPetGearId,
    unlockedAt: unlockedAt ?? this.unlockedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CompanionStatesTableData copyWithCompanion(
    CompanionStatesTableCompanion data,
  ) {
    return CompanionStatesTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      companionId: data.companionId.present
          ? data.companionId.value
          : this.companionId,
      bondPoints: data.bondPoints.present
          ? data.bondPoints.value
          : this.bondPoints,
      evolutionStage: data.evolutionStage.present
          ? data.evolutionStage.value
          : this.evolutionStage,
      equippedPetGearId: data.equippedPetGearId.present
          ? data.equippedPetGearId.value
          : this.equippedPetGearId,
      unlockedAt: data.unlockedAt.present
          ? data.unlockedAt.value
          : this.unlockedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CompanionStatesTableData(')
          ..write('profileId: $profileId, ')
          ..write('companionId: $companionId, ')
          ..write('bondPoints: $bondPoints, ')
          ..write('evolutionStage: $evolutionStage, ')
          ..write('equippedPetGearId: $equippedPetGearId, ')
          ..write('unlockedAt: $unlockedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    companionId,
    bondPoints,
    evolutionStage,
    equippedPetGearId,
    unlockedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CompanionStatesTableData &&
          other.profileId == this.profileId &&
          other.companionId == this.companionId &&
          other.bondPoints == this.bondPoints &&
          other.evolutionStage == this.evolutionStage &&
          other.equippedPetGearId == this.equippedPetGearId &&
          other.unlockedAt == this.unlockedAt &&
          other.updatedAt == this.updatedAt);
}

class CompanionStatesTableCompanion
    extends UpdateCompanion<CompanionStatesTableData> {
  final Value<String> profileId;
  final Value<String> companionId;
  final Value<int> bondPoints;
  final Value<int> evolutionStage;
  final Value<String?> equippedPetGearId;
  final Value<int> unlockedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const CompanionStatesTableCompanion({
    this.profileId = const Value.absent(),
    this.companionId = const Value.absent(),
    this.bondPoints = const Value.absent(),
    this.evolutionStage = const Value.absent(),
    this.equippedPetGearId = const Value.absent(),
    this.unlockedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CompanionStatesTableCompanion.insert({
    required String profileId,
    required String companionId,
    this.bondPoints = const Value.absent(),
    this.evolutionStage = const Value.absent(),
    this.equippedPetGearId = const Value.absent(),
    required int unlockedAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       companionId = Value(companionId),
       unlockedAt = Value(unlockedAt),
       updatedAt = Value(updatedAt);
  static Insertable<CompanionStatesTableData> custom({
    Expression<String>? profileId,
    Expression<String>? companionId,
    Expression<int>? bondPoints,
    Expression<int>? evolutionStage,
    Expression<String>? equippedPetGearId,
    Expression<int>? unlockedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (companionId != null) 'companion_id': companionId,
      if (bondPoints != null) 'bond_points': bondPoints,
      if (evolutionStage != null) 'evolution_stage': evolutionStage,
      if (equippedPetGearId != null) 'equipped_pet_gear_id': equippedPetGearId,
      if (unlockedAt != null) 'unlocked_at': unlockedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CompanionStatesTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? companionId,
    Value<int>? bondPoints,
    Value<int>? evolutionStage,
    Value<String?>? equippedPetGearId,
    Value<int>? unlockedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return CompanionStatesTableCompanion(
      profileId: profileId ?? this.profileId,
      companionId: companionId ?? this.companionId,
      bondPoints: bondPoints ?? this.bondPoints,
      evolutionStage: evolutionStage ?? this.evolutionStage,
      equippedPetGearId: equippedPetGearId ?? this.equippedPetGearId,
      unlockedAt: unlockedAt ?? this.unlockedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (companionId.present) {
      map['companion_id'] = Variable<String>(companionId.value);
    }
    if (bondPoints.present) {
      map['bond_points'] = Variable<int>(bondPoints.value);
    }
    if (evolutionStage.present) {
      map['evolution_stage'] = Variable<int>(evolutionStage.value);
    }
    if (equippedPetGearId.present) {
      map['equipped_pet_gear_id'] = Variable<String>(equippedPetGearId.value);
    }
    if (unlockedAt.present) {
      map['unlocked_at'] = Variable<int>(unlockedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CompanionStatesTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('companionId: $companionId, ')
          ..write('bondPoints: $bondPoints, ')
          ..write('evolutionStage: $evolutionStage, ')
          ..write('equippedPetGearId: $equippedPetGearId, ')
          ..write('unlockedAt: $unlockedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InventoryItemsTableTable extends InventoryItemsTable
    with TableInfo<$InventoryItemsTableTable, InventoryItemsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InventoryItemsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rewardIdMeta = const VerificationMeta(
    'rewardId',
  );
  @override
  late final GeneratedColumn<String> rewardId = GeneratedColumn<String>(
    'reward_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _upgradeLevelMeta = const VerificationMeta(
    'upgradeLevel',
  );
  @override
  late final GeneratedColumn<int> upgradeLevel = GeneratedColumn<int>(
    'upgrade_level',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _equippedSlotMeta = const VerificationMeta(
    'equippedSlot',
  );
  @override
  late final GeneratedColumn<String> equippedSlot = GeneratedColumn<String>(
    'equipped_slot',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unlockedAtMeta = const VerificationMeta(
    'unlockedAt',
  );
  @override
  late final GeneratedColumn<int> unlockedAt = GeneratedColumn<int>(
    'unlocked_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    rewardId,
    category,
    quantity,
    upgradeLevel,
    equippedSlot,
    unlockedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'inventory_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<InventoryItemsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('reward_id')) {
      context.handle(
        _rewardIdMeta,
        rewardId.isAcceptableOrUnknown(data['reward_id']!, _rewardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rewardIdMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    }
    if (data.containsKey('upgrade_level')) {
      context.handle(
        _upgradeLevelMeta,
        upgradeLevel.isAcceptableOrUnknown(
          data['upgrade_level']!,
          _upgradeLevelMeta,
        ),
      );
    }
    if (data.containsKey('equipped_slot')) {
      context.handle(
        _equippedSlotMeta,
        equippedSlot.isAcceptableOrUnknown(
          data['equipped_slot']!,
          _equippedSlotMeta,
        ),
      );
    }
    if (data.containsKey('unlocked_at')) {
      context.handle(
        _unlockedAtMeta,
        unlockedAt.isAcceptableOrUnknown(data['unlocked_at']!, _unlockedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_unlockedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, rewardId};
  @override
  InventoryItemsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InventoryItemsTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      rewardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reward_id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      )!,
      upgradeLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}upgrade_level'],
      )!,
      equippedSlot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipped_slot'],
      ),
      unlockedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unlocked_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $InventoryItemsTableTable createAlias(String alias) {
    return $InventoryItemsTableTable(attachedDatabase, alias);
  }
}

class InventoryItemsTableData extends DataClass
    implements Insertable<InventoryItemsTableData> {
  final String profileId;
  final String rewardId;
  final String category;
  final int quantity;
  final int upgradeLevel;
  final String? equippedSlot;
  final int unlockedAt;
  final int updatedAt;
  const InventoryItemsTableData({
    required this.profileId,
    required this.rewardId,
    required this.category,
    required this.quantity,
    required this.upgradeLevel,
    this.equippedSlot,
    required this.unlockedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['reward_id'] = Variable<String>(rewardId);
    map['category'] = Variable<String>(category);
    map['quantity'] = Variable<int>(quantity);
    map['upgrade_level'] = Variable<int>(upgradeLevel);
    if (!nullToAbsent || equippedSlot != null) {
      map['equipped_slot'] = Variable<String>(equippedSlot);
    }
    map['unlocked_at'] = Variable<int>(unlockedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  InventoryItemsTableCompanion toCompanion(bool nullToAbsent) {
    return InventoryItemsTableCompanion(
      profileId: Value(profileId),
      rewardId: Value(rewardId),
      category: Value(category),
      quantity: Value(quantity),
      upgradeLevel: Value(upgradeLevel),
      equippedSlot: equippedSlot == null && nullToAbsent
          ? const Value.absent()
          : Value(equippedSlot),
      unlockedAt: Value(unlockedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory InventoryItemsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InventoryItemsTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      rewardId: serializer.fromJson<String>(json['rewardId']),
      category: serializer.fromJson<String>(json['category']),
      quantity: serializer.fromJson<int>(json['quantity']),
      upgradeLevel: serializer.fromJson<int>(json['upgradeLevel']),
      equippedSlot: serializer.fromJson<String?>(json['equippedSlot']),
      unlockedAt: serializer.fromJson<int>(json['unlockedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'rewardId': serializer.toJson<String>(rewardId),
      'category': serializer.toJson<String>(category),
      'quantity': serializer.toJson<int>(quantity),
      'upgradeLevel': serializer.toJson<int>(upgradeLevel),
      'equippedSlot': serializer.toJson<String?>(equippedSlot),
      'unlockedAt': serializer.toJson<int>(unlockedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  InventoryItemsTableData copyWith({
    String? profileId,
    String? rewardId,
    String? category,
    int? quantity,
    int? upgradeLevel,
    Value<String?> equippedSlot = const Value.absent(),
    int? unlockedAt,
    int? updatedAt,
  }) => InventoryItemsTableData(
    profileId: profileId ?? this.profileId,
    rewardId: rewardId ?? this.rewardId,
    category: category ?? this.category,
    quantity: quantity ?? this.quantity,
    upgradeLevel: upgradeLevel ?? this.upgradeLevel,
    equippedSlot: equippedSlot.present ? equippedSlot.value : this.equippedSlot,
    unlockedAt: unlockedAt ?? this.unlockedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  InventoryItemsTableData copyWithCompanion(InventoryItemsTableCompanion data) {
    return InventoryItemsTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      rewardId: data.rewardId.present ? data.rewardId.value : this.rewardId,
      category: data.category.present ? data.category.value : this.category,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      upgradeLevel: data.upgradeLevel.present
          ? data.upgradeLevel.value
          : this.upgradeLevel,
      equippedSlot: data.equippedSlot.present
          ? data.equippedSlot.value
          : this.equippedSlot,
      unlockedAt: data.unlockedAt.present
          ? data.unlockedAt.value
          : this.unlockedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InventoryItemsTableData(')
          ..write('profileId: $profileId, ')
          ..write('rewardId: $rewardId, ')
          ..write('category: $category, ')
          ..write('quantity: $quantity, ')
          ..write('upgradeLevel: $upgradeLevel, ')
          ..write('equippedSlot: $equippedSlot, ')
          ..write('unlockedAt: $unlockedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    rewardId,
    category,
    quantity,
    upgradeLevel,
    equippedSlot,
    unlockedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InventoryItemsTableData &&
          other.profileId == this.profileId &&
          other.rewardId == this.rewardId &&
          other.category == this.category &&
          other.quantity == this.quantity &&
          other.upgradeLevel == this.upgradeLevel &&
          other.equippedSlot == this.equippedSlot &&
          other.unlockedAt == this.unlockedAt &&
          other.updatedAt == this.updatedAt);
}

class InventoryItemsTableCompanion
    extends UpdateCompanion<InventoryItemsTableData> {
  final Value<String> profileId;
  final Value<String> rewardId;
  final Value<String> category;
  final Value<int> quantity;
  final Value<int> upgradeLevel;
  final Value<String?> equippedSlot;
  final Value<int> unlockedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const InventoryItemsTableCompanion({
    this.profileId = const Value.absent(),
    this.rewardId = const Value.absent(),
    this.category = const Value.absent(),
    this.quantity = const Value.absent(),
    this.upgradeLevel = const Value.absent(),
    this.equippedSlot = const Value.absent(),
    this.unlockedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InventoryItemsTableCompanion.insert({
    required String profileId,
    required String rewardId,
    required String category,
    this.quantity = const Value.absent(),
    this.upgradeLevel = const Value.absent(),
    this.equippedSlot = const Value.absent(),
    required int unlockedAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       rewardId = Value(rewardId),
       category = Value(category),
       unlockedAt = Value(unlockedAt),
       updatedAt = Value(updatedAt);
  static Insertable<InventoryItemsTableData> custom({
    Expression<String>? profileId,
    Expression<String>? rewardId,
    Expression<String>? category,
    Expression<int>? quantity,
    Expression<int>? upgradeLevel,
    Expression<String>? equippedSlot,
    Expression<int>? unlockedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (rewardId != null) 'reward_id': rewardId,
      if (category != null) 'category': category,
      if (quantity != null) 'quantity': quantity,
      if (upgradeLevel != null) 'upgrade_level': upgradeLevel,
      if (equippedSlot != null) 'equipped_slot': equippedSlot,
      if (unlockedAt != null) 'unlocked_at': unlockedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InventoryItemsTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? rewardId,
    Value<String>? category,
    Value<int>? quantity,
    Value<int>? upgradeLevel,
    Value<String?>? equippedSlot,
    Value<int>? unlockedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return InventoryItemsTableCompanion(
      profileId: profileId ?? this.profileId,
      rewardId: rewardId ?? this.rewardId,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      upgradeLevel: upgradeLevel ?? this.upgradeLevel,
      equippedSlot: equippedSlot ?? this.equippedSlot,
      unlockedAt: unlockedAt ?? this.unlockedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (rewardId.present) {
      map['reward_id'] = Variable<String>(rewardId.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (upgradeLevel.present) {
      map['upgrade_level'] = Variable<int>(upgradeLevel.value);
    }
    if (equippedSlot.present) {
      map['equipped_slot'] = Variable<String>(equippedSlot.value);
    }
    if (unlockedAt.present) {
      map['unlocked_at'] = Variable<int>(unlockedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InventoryItemsTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('rewardId: $rewardId, ')
          ..write('category: $category, ')
          ..write('quantity: $quantity, ')
          ..write('upgradeLevel: $upgradeLevel, ')
          ..write('equippedSlot: $equippedSlot, ')
          ..write('unlockedAt: $unlockedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoryProgressTableTable extends StoryProgressTable
    with TableInfo<$StoryProgressTableTable, StoryProgressTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoryProgressTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storyIdMeta = const VerificationMeta(
    'storyId',
  );
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storybookPageIdMeta = const VerificationMeta(
    'storybookPageId',
  );
  @override
  late final GeneratedColumn<String> storybookPageId = GeneratedColumn<String>(
    'storybook_page_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastChoiceIdsJsonMeta = const VerificationMeta(
    'lastChoiceIdsJson',
  );
  @override
  late final GeneratedColumn<String> lastChoiceIdsJson =
      GeneratedColumn<String>(
        'last_choice_ids_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<int> completedAt = GeneratedColumn<int>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    storyId,
    storybookPageId,
    completed,
    lastChoiceIdsJson,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'story_progress';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoryProgressTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('story_id')) {
      context.handle(
        _storyIdMeta,
        storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('storybook_page_id')) {
      context.handle(
        _storybookPageIdMeta,
        storybookPageId.isAcceptableOrUnknown(
          data['storybook_page_id']!,
          _storybookPageIdMeta,
        ),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    if (data.containsKey('last_choice_ids_json')) {
      context.handle(
        _lastChoiceIdsJsonMeta,
        lastChoiceIdsJson.isAcceptableOrUnknown(
          data['last_choice_ids_json']!,
          _lastChoiceIdsJsonMeta,
        ),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, storyId};
  @override
  StoryProgressTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoryProgressTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      storyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}story_id'],
      )!,
      storybookPageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storybook_page_id'],
      ),
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      lastChoiceIdsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_choice_ids_json'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $StoryProgressTableTable createAlias(String alias) {
    return $StoryProgressTableTable(attachedDatabase, alias);
  }
}

class StoryProgressTableData extends DataClass
    implements Insertable<StoryProgressTableData> {
  final String profileId;
  final String storyId;
  final String? storybookPageId;
  final bool completed;
  final String lastChoiceIdsJson;
  final int? completedAt;
  const StoryProgressTableData({
    required this.profileId,
    required this.storyId,
    this.storybookPageId,
    required this.completed,
    required this.lastChoiceIdsJson,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['story_id'] = Variable<String>(storyId);
    if (!nullToAbsent || storybookPageId != null) {
      map['storybook_page_id'] = Variable<String>(storybookPageId);
    }
    map['completed'] = Variable<bool>(completed);
    map['last_choice_ids_json'] = Variable<String>(lastChoiceIdsJson);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<int>(completedAt);
    }
    return map;
  }

  StoryProgressTableCompanion toCompanion(bool nullToAbsent) {
    return StoryProgressTableCompanion(
      profileId: Value(profileId),
      storyId: Value(storyId),
      storybookPageId: storybookPageId == null && nullToAbsent
          ? const Value.absent()
          : Value(storybookPageId),
      completed: Value(completed),
      lastChoiceIdsJson: Value(lastChoiceIdsJson),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory StoryProgressTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoryProgressTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      storyId: serializer.fromJson<String>(json['storyId']),
      storybookPageId: serializer.fromJson<String?>(json['storybookPageId']),
      completed: serializer.fromJson<bool>(json['completed']),
      lastChoiceIdsJson: serializer.fromJson<String>(json['lastChoiceIdsJson']),
      completedAt: serializer.fromJson<int?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'storyId': serializer.toJson<String>(storyId),
      'storybookPageId': serializer.toJson<String?>(storybookPageId),
      'completed': serializer.toJson<bool>(completed),
      'lastChoiceIdsJson': serializer.toJson<String>(lastChoiceIdsJson),
      'completedAt': serializer.toJson<int?>(completedAt),
    };
  }

  StoryProgressTableData copyWith({
    String? profileId,
    String? storyId,
    Value<String?> storybookPageId = const Value.absent(),
    bool? completed,
    String? lastChoiceIdsJson,
    Value<int?> completedAt = const Value.absent(),
  }) => StoryProgressTableData(
    profileId: profileId ?? this.profileId,
    storyId: storyId ?? this.storyId,
    storybookPageId: storybookPageId.present
        ? storybookPageId.value
        : this.storybookPageId,
    completed: completed ?? this.completed,
    lastChoiceIdsJson: lastChoiceIdsJson ?? this.lastChoiceIdsJson,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  StoryProgressTableData copyWithCompanion(StoryProgressTableCompanion data) {
    return StoryProgressTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      storybookPageId: data.storybookPageId.present
          ? data.storybookPageId.value
          : this.storybookPageId,
      completed: data.completed.present ? data.completed.value : this.completed,
      lastChoiceIdsJson: data.lastChoiceIdsJson.present
          ? data.lastChoiceIdsJson.value
          : this.lastChoiceIdsJson,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoryProgressTableData(')
          ..write('profileId: $profileId, ')
          ..write('storyId: $storyId, ')
          ..write('storybookPageId: $storybookPageId, ')
          ..write('completed: $completed, ')
          ..write('lastChoiceIdsJson: $lastChoiceIdsJson, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    storyId,
    storybookPageId,
    completed,
    lastChoiceIdsJson,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoryProgressTableData &&
          other.profileId == this.profileId &&
          other.storyId == this.storyId &&
          other.storybookPageId == this.storybookPageId &&
          other.completed == this.completed &&
          other.lastChoiceIdsJson == this.lastChoiceIdsJson &&
          other.completedAt == this.completedAt);
}

class StoryProgressTableCompanion
    extends UpdateCompanion<StoryProgressTableData> {
  final Value<String> profileId;
  final Value<String> storyId;
  final Value<String?> storybookPageId;
  final Value<bool> completed;
  final Value<String> lastChoiceIdsJson;
  final Value<int?> completedAt;
  final Value<int> rowid;
  const StoryProgressTableCompanion({
    this.profileId = const Value.absent(),
    this.storyId = const Value.absent(),
    this.storybookPageId = const Value.absent(),
    this.completed = const Value.absent(),
    this.lastChoiceIdsJson = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoryProgressTableCompanion.insert({
    required String profileId,
    required String storyId,
    this.storybookPageId = const Value.absent(),
    this.completed = const Value.absent(),
    this.lastChoiceIdsJson = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       storyId = Value(storyId);
  static Insertable<StoryProgressTableData> custom({
    Expression<String>? profileId,
    Expression<String>? storyId,
    Expression<String>? storybookPageId,
    Expression<bool>? completed,
    Expression<String>? lastChoiceIdsJson,
    Expression<int>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (storyId != null) 'story_id': storyId,
      if (storybookPageId != null) 'storybook_page_id': storybookPageId,
      if (completed != null) 'completed': completed,
      if (lastChoiceIdsJson != null) 'last_choice_ids_json': lastChoiceIdsJson,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoryProgressTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? storyId,
    Value<String?>? storybookPageId,
    Value<bool>? completed,
    Value<String>? lastChoiceIdsJson,
    Value<int?>? completedAt,
    Value<int>? rowid,
  }) {
    return StoryProgressTableCompanion(
      profileId: profileId ?? this.profileId,
      storyId: storyId ?? this.storyId,
      storybookPageId: storybookPageId ?? this.storybookPageId,
      completed: completed ?? this.completed,
      lastChoiceIdsJson: lastChoiceIdsJson ?? this.lastChoiceIdsJson,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (storybookPageId.present) {
      map['storybook_page_id'] = Variable<String>(storybookPageId.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (lastChoiceIdsJson.present) {
      map['last_choice_ids_json'] = Variable<String>(lastChoiceIdsJson.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<int>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoryProgressTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('storyId: $storyId, ')
          ..write('storybookPageId: $storybookPageId, ')
          ..write('completed: $completed, ')
          ..write('lastChoiceIdsJson: $lastChoiceIdsJson, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionLogsTableTable extends SessionLogsTable
    with TableInfo<$SessionLogsTableTable, SessionLogsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionLogsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dungeonIdMeta = const VerificationMeta(
    'dungeonId',
  );
  @override
  late final GeneratedColumn<String> dungeonId = GeneratedColumn<String>(
    'dungeon_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scenarioTypeMeta = const VerificationMeta(
    'scenarioType',
  );
  @override
  late final GeneratedColumn<String> scenarioType = GeneratedColumn<String>(
    'scenario_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subjectMeta = const VerificationMeta(
    'subject',
  );
  @override
  late final GeneratedColumn<String> subject = GeneratedColumn<String>(
    'subject',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _correctCountMeta = const VerificationMeta(
    'correctCount',
  );
  @override
  late final GeneratedColumn<int> correctCount = GeneratedColumn<int>(
    'correct_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalCountMeta = const VerificationMeta(
    'totalCount',
  );
  @override
  late final GeneratedColumn<int> totalCount = GeneratedColumn<int>(
    'total_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _correctRateMeta = const VerificationMeta(
    'correctRate',
  );
  @override
  late final GeneratedColumn<double> correctRate = GeneratedColumn<double>(
    'correct_rate',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hintsUsedMeta = const VerificationMeta(
    'hintsUsed',
  );
  @override
  late final GeneratedColumn<int> hintsUsed = GeneratedColumn<int>(
    'hints_used',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _starsEarnedMeta = const VerificationMeta(
    'starsEarned',
  );
  @override
  late final GeneratedColumn<int> starsEarned = GeneratedColumn<int>(
    'stars_earned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _xpEarnedMeta = const VerificationMeta(
    'xpEarned',
  );
  @override
  late final GeneratedColumn<int> xpEarned = GeneratedColumn<int>(
    'xp_earned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stardustEarnedMeta = const VerificationMeta(
    'stardustEarned',
  );
  @override
  late final GeneratedColumn<int> stardustEarned = GeneratedColumn<int>(
    'stardust_earned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    profileId,
    dungeonId,
    scenarioType,
    subject,
    durationSec,
    correctCount,
    totalCount,
    correctRate,
    hintsUsed,
    starsEarned,
    xpEarned,
    stardustEarned,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionLogsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('dungeon_id')) {
      context.handle(
        _dungeonIdMeta,
        dungeonId.isAcceptableOrUnknown(data['dungeon_id']!, _dungeonIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dungeonIdMeta);
    }
    if (data.containsKey('scenario_type')) {
      context.handle(
        _scenarioTypeMeta,
        scenarioType.isAcceptableOrUnknown(
          data['scenario_type']!,
          _scenarioTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scenarioTypeMeta);
    }
    if (data.containsKey('subject')) {
      context.handle(
        _subjectMeta,
        subject.isAcceptableOrUnknown(data['subject']!, _subjectMeta),
      );
    } else if (isInserting) {
      context.missing(_subjectMeta);
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecMeta);
    }
    if (data.containsKey('correct_count')) {
      context.handle(
        _correctCountMeta,
        correctCount.isAcceptableOrUnknown(
          data['correct_count']!,
          _correctCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_correctCountMeta);
    }
    if (data.containsKey('total_count')) {
      context.handle(
        _totalCountMeta,
        totalCount.isAcceptableOrUnknown(data['total_count']!, _totalCountMeta),
      );
    } else if (isInserting) {
      context.missing(_totalCountMeta);
    }
    if (data.containsKey('correct_rate')) {
      context.handle(
        _correctRateMeta,
        correctRate.isAcceptableOrUnknown(
          data['correct_rate']!,
          _correctRateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_correctRateMeta);
    }
    if (data.containsKey('hints_used')) {
      context.handle(
        _hintsUsedMeta,
        hintsUsed.isAcceptableOrUnknown(data['hints_used']!, _hintsUsedMeta),
      );
    } else if (isInserting) {
      context.missing(_hintsUsedMeta);
    }
    if (data.containsKey('stars_earned')) {
      context.handle(
        _starsEarnedMeta,
        starsEarned.isAcceptableOrUnknown(
          data['stars_earned']!,
          _starsEarnedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_starsEarnedMeta);
    }
    if (data.containsKey('xp_earned')) {
      context.handle(
        _xpEarnedMeta,
        xpEarned.isAcceptableOrUnknown(data['xp_earned']!, _xpEarnedMeta),
      );
    } else if (isInserting) {
      context.missing(_xpEarnedMeta);
    }
    if (data.containsKey('stardust_earned')) {
      context.handle(
        _stardustEarnedMeta,
        stardustEarned.isAcceptableOrUnknown(
          data['stardust_earned']!,
          _stardustEarnedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_stardustEarnedMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionLogsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionLogsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      dungeonId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dungeon_id'],
      )!,
      scenarioType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scenario_type'],
      )!,
      subject: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subject'],
      )!,
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      )!,
      correctCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}correct_count'],
      )!,
      totalCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_count'],
      )!,
      correctRate: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}correct_rate'],
      )!,
      hintsUsed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hints_used'],
      )!,
      starsEarned: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stars_earned'],
      )!,
      xpEarned: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}xp_earned'],
      )!,
      stardustEarned: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stardust_earned'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SessionLogsTableTable createAlias(String alias) {
    return $SessionLogsTableTable(attachedDatabase, alias);
  }
}

class SessionLogsTableData extends DataClass
    implements Insertable<SessionLogsTableData> {
  final int id;
  final String profileId;
  final String dungeonId;
  final String scenarioType;
  final String subject;
  final int durationSec;
  final int correctCount;
  final int totalCount;
  final double correctRate;
  final int hintsUsed;
  final int starsEarned;
  final int xpEarned;
  final int stardustEarned;
  final int createdAt;
  const SessionLogsTableData({
    required this.id,
    required this.profileId,
    required this.dungeonId,
    required this.scenarioType,
    required this.subject,
    required this.durationSec,
    required this.correctCount,
    required this.totalCount,
    required this.correctRate,
    required this.hintsUsed,
    required this.starsEarned,
    required this.xpEarned,
    required this.stardustEarned,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['profile_id'] = Variable<String>(profileId);
    map['dungeon_id'] = Variable<String>(dungeonId);
    map['scenario_type'] = Variable<String>(scenarioType);
    map['subject'] = Variable<String>(subject);
    map['duration_sec'] = Variable<int>(durationSec);
    map['correct_count'] = Variable<int>(correctCount);
    map['total_count'] = Variable<int>(totalCount);
    map['correct_rate'] = Variable<double>(correctRate);
    map['hints_used'] = Variable<int>(hintsUsed);
    map['stars_earned'] = Variable<int>(starsEarned);
    map['xp_earned'] = Variable<int>(xpEarned);
    map['stardust_earned'] = Variable<int>(stardustEarned);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  SessionLogsTableCompanion toCompanion(bool nullToAbsent) {
    return SessionLogsTableCompanion(
      id: Value(id),
      profileId: Value(profileId),
      dungeonId: Value(dungeonId),
      scenarioType: Value(scenarioType),
      subject: Value(subject),
      durationSec: Value(durationSec),
      correctCount: Value(correctCount),
      totalCount: Value(totalCount),
      correctRate: Value(correctRate),
      hintsUsed: Value(hintsUsed),
      starsEarned: Value(starsEarned),
      xpEarned: Value(xpEarned),
      stardustEarned: Value(stardustEarned),
      createdAt: Value(createdAt),
    );
  }

  factory SessionLogsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionLogsTableData(
      id: serializer.fromJson<int>(json['id']),
      profileId: serializer.fromJson<String>(json['profileId']),
      dungeonId: serializer.fromJson<String>(json['dungeonId']),
      scenarioType: serializer.fromJson<String>(json['scenarioType']),
      subject: serializer.fromJson<String>(json['subject']),
      durationSec: serializer.fromJson<int>(json['durationSec']),
      correctCount: serializer.fromJson<int>(json['correctCount']),
      totalCount: serializer.fromJson<int>(json['totalCount']),
      correctRate: serializer.fromJson<double>(json['correctRate']),
      hintsUsed: serializer.fromJson<int>(json['hintsUsed']),
      starsEarned: serializer.fromJson<int>(json['starsEarned']),
      xpEarned: serializer.fromJson<int>(json['xpEarned']),
      stardustEarned: serializer.fromJson<int>(json['stardustEarned']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'profileId': serializer.toJson<String>(profileId),
      'dungeonId': serializer.toJson<String>(dungeonId),
      'scenarioType': serializer.toJson<String>(scenarioType),
      'subject': serializer.toJson<String>(subject),
      'durationSec': serializer.toJson<int>(durationSec),
      'correctCount': serializer.toJson<int>(correctCount),
      'totalCount': serializer.toJson<int>(totalCount),
      'correctRate': serializer.toJson<double>(correctRate),
      'hintsUsed': serializer.toJson<int>(hintsUsed),
      'starsEarned': serializer.toJson<int>(starsEarned),
      'xpEarned': serializer.toJson<int>(xpEarned),
      'stardustEarned': serializer.toJson<int>(stardustEarned),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  SessionLogsTableData copyWith({
    int? id,
    String? profileId,
    String? dungeonId,
    String? scenarioType,
    String? subject,
    int? durationSec,
    int? correctCount,
    int? totalCount,
    double? correctRate,
    int? hintsUsed,
    int? starsEarned,
    int? xpEarned,
    int? stardustEarned,
    int? createdAt,
  }) => SessionLogsTableData(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    dungeonId: dungeonId ?? this.dungeonId,
    scenarioType: scenarioType ?? this.scenarioType,
    subject: subject ?? this.subject,
    durationSec: durationSec ?? this.durationSec,
    correctCount: correctCount ?? this.correctCount,
    totalCount: totalCount ?? this.totalCount,
    correctRate: correctRate ?? this.correctRate,
    hintsUsed: hintsUsed ?? this.hintsUsed,
    starsEarned: starsEarned ?? this.starsEarned,
    xpEarned: xpEarned ?? this.xpEarned,
    stardustEarned: stardustEarned ?? this.stardustEarned,
    createdAt: createdAt ?? this.createdAt,
  );
  SessionLogsTableData copyWithCompanion(SessionLogsTableCompanion data) {
    return SessionLogsTableData(
      id: data.id.present ? data.id.value : this.id,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      dungeonId: data.dungeonId.present ? data.dungeonId.value : this.dungeonId,
      scenarioType: data.scenarioType.present
          ? data.scenarioType.value
          : this.scenarioType,
      subject: data.subject.present ? data.subject.value : this.subject,
      durationSec: data.durationSec.present
          ? data.durationSec.value
          : this.durationSec,
      correctCount: data.correctCount.present
          ? data.correctCount.value
          : this.correctCount,
      totalCount: data.totalCount.present
          ? data.totalCount.value
          : this.totalCount,
      correctRate: data.correctRate.present
          ? data.correctRate.value
          : this.correctRate,
      hintsUsed: data.hintsUsed.present ? data.hintsUsed.value : this.hintsUsed,
      starsEarned: data.starsEarned.present
          ? data.starsEarned.value
          : this.starsEarned,
      xpEarned: data.xpEarned.present ? data.xpEarned.value : this.xpEarned,
      stardustEarned: data.stardustEarned.present
          ? data.stardustEarned.value
          : this.stardustEarned,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionLogsTableData(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('dungeonId: $dungeonId, ')
          ..write('scenarioType: $scenarioType, ')
          ..write('subject: $subject, ')
          ..write('durationSec: $durationSec, ')
          ..write('correctCount: $correctCount, ')
          ..write('totalCount: $totalCount, ')
          ..write('correctRate: $correctRate, ')
          ..write('hintsUsed: $hintsUsed, ')
          ..write('starsEarned: $starsEarned, ')
          ..write('xpEarned: $xpEarned, ')
          ..write('stardustEarned: $stardustEarned, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    dungeonId,
    scenarioType,
    subject,
    durationSec,
    correctCount,
    totalCount,
    correctRate,
    hintsUsed,
    starsEarned,
    xpEarned,
    stardustEarned,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionLogsTableData &&
          other.id == this.id &&
          other.profileId == this.profileId &&
          other.dungeonId == this.dungeonId &&
          other.scenarioType == this.scenarioType &&
          other.subject == this.subject &&
          other.durationSec == this.durationSec &&
          other.correctCount == this.correctCount &&
          other.totalCount == this.totalCount &&
          other.correctRate == this.correctRate &&
          other.hintsUsed == this.hintsUsed &&
          other.starsEarned == this.starsEarned &&
          other.xpEarned == this.xpEarned &&
          other.stardustEarned == this.stardustEarned &&
          other.createdAt == this.createdAt);
}

class SessionLogsTableCompanion extends UpdateCompanion<SessionLogsTableData> {
  final Value<int> id;
  final Value<String> profileId;
  final Value<String> dungeonId;
  final Value<String> scenarioType;
  final Value<String> subject;
  final Value<int> durationSec;
  final Value<int> correctCount;
  final Value<int> totalCount;
  final Value<double> correctRate;
  final Value<int> hintsUsed;
  final Value<int> starsEarned;
  final Value<int> xpEarned;
  final Value<int> stardustEarned;
  final Value<int> createdAt;
  const SessionLogsTableCompanion({
    this.id = const Value.absent(),
    this.profileId = const Value.absent(),
    this.dungeonId = const Value.absent(),
    this.scenarioType = const Value.absent(),
    this.subject = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.correctCount = const Value.absent(),
    this.totalCount = const Value.absent(),
    this.correctRate = const Value.absent(),
    this.hintsUsed = const Value.absent(),
    this.starsEarned = const Value.absent(),
    this.xpEarned = const Value.absent(),
    this.stardustEarned = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SessionLogsTableCompanion.insert({
    this.id = const Value.absent(),
    required String profileId,
    required String dungeonId,
    required String scenarioType,
    required String subject,
    required int durationSec,
    required int correctCount,
    required int totalCount,
    required double correctRate,
    required int hintsUsed,
    required int starsEarned,
    required int xpEarned,
    required int stardustEarned,
    required int createdAt,
  }) : profileId = Value(profileId),
       dungeonId = Value(dungeonId),
       scenarioType = Value(scenarioType),
       subject = Value(subject),
       durationSec = Value(durationSec),
       correctCount = Value(correctCount),
       totalCount = Value(totalCount),
       correctRate = Value(correctRate),
       hintsUsed = Value(hintsUsed),
       starsEarned = Value(starsEarned),
       xpEarned = Value(xpEarned),
       stardustEarned = Value(stardustEarned),
       createdAt = Value(createdAt);
  static Insertable<SessionLogsTableData> custom({
    Expression<int>? id,
    Expression<String>? profileId,
    Expression<String>? dungeonId,
    Expression<String>? scenarioType,
    Expression<String>? subject,
    Expression<int>? durationSec,
    Expression<int>? correctCount,
    Expression<int>? totalCount,
    Expression<double>? correctRate,
    Expression<int>? hintsUsed,
    Expression<int>? starsEarned,
    Expression<int>? xpEarned,
    Expression<int>? stardustEarned,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (profileId != null) 'profile_id': profileId,
      if (dungeonId != null) 'dungeon_id': dungeonId,
      if (scenarioType != null) 'scenario_type': scenarioType,
      if (subject != null) 'subject': subject,
      if (durationSec != null) 'duration_sec': durationSec,
      if (correctCount != null) 'correct_count': correctCount,
      if (totalCount != null) 'total_count': totalCount,
      if (correctRate != null) 'correct_rate': correctRate,
      if (hintsUsed != null) 'hints_used': hintsUsed,
      if (starsEarned != null) 'stars_earned': starsEarned,
      if (xpEarned != null) 'xp_earned': xpEarned,
      if (stardustEarned != null) 'stardust_earned': stardustEarned,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SessionLogsTableCompanion copyWith({
    Value<int>? id,
    Value<String>? profileId,
    Value<String>? dungeonId,
    Value<String>? scenarioType,
    Value<String>? subject,
    Value<int>? durationSec,
    Value<int>? correctCount,
    Value<int>? totalCount,
    Value<double>? correctRate,
    Value<int>? hintsUsed,
    Value<int>? starsEarned,
    Value<int>? xpEarned,
    Value<int>? stardustEarned,
    Value<int>? createdAt,
  }) {
    return SessionLogsTableCompanion(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      dungeonId: dungeonId ?? this.dungeonId,
      scenarioType: scenarioType ?? this.scenarioType,
      subject: subject ?? this.subject,
      durationSec: durationSec ?? this.durationSec,
      correctCount: correctCount ?? this.correctCount,
      totalCount: totalCount ?? this.totalCount,
      correctRate: correctRate ?? this.correctRate,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      starsEarned: starsEarned ?? this.starsEarned,
      xpEarned: xpEarned ?? this.xpEarned,
      stardustEarned: stardustEarned ?? this.stardustEarned,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (dungeonId.present) {
      map['dungeon_id'] = Variable<String>(dungeonId.value);
    }
    if (scenarioType.present) {
      map['scenario_type'] = Variable<String>(scenarioType.value);
    }
    if (subject.present) {
      map['subject'] = Variable<String>(subject.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (correctCount.present) {
      map['correct_count'] = Variable<int>(correctCount.value);
    }
    if (totalCount.present) {
      map['total_count'] = Variable<int>(totalCount.value);
    }
    if (correctRate.present) {
      map['correct_rate'] = Variable<double>(correctRate.value);
    }
    if (hintsUsed.present) {
      map['hints_used'] = Variable<int>(hintsUsed.value);
    }
    if (starsEarned.present) {
      map['stars_earned'] = Variable<int>(starsEarned.value);
    }
    if (xpEarned.present) {
      map['xp_earned'] = Variable<int>(xpEarned.value);
    }
    if (stardustEarned.present) {
      map['stardust_earned'] = Variable<int>(stardustEarned.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionLogsTableCompanion(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('dungeonId: $dungeonId, ')
          ..write('scenarioType: $scenarioType, ')
          ..write('subject: $subject, ')
          ..write('durationSec: $durationSec, ')
          ..write('correctCount: $correctCount, ')
          ..write('totalCount: $totalCount, ')
          ..write('correctRate: $correctRate, ')
          ..write('hintsUsed: $hintsUsed, ')
          ..write('starsEarned: $starsEarned, ')
          ..write('xpEarned: $xpEarned, ')
          ..write('stardustEarned: $stardustEarned, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $MistakeRecordsTableTable extends MistakeRecordsTable
    with TableInfo<$MistakeRecordsTableTable, MistakeRecordsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MistakeRecordsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionIdMeta = const VerificationMeta(
    'questionId',
  );
  @override
  late final GeneratedColumn<String> questionId = GeneratedColumn<String>(
    'question_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kpIdMeta = const VerificationMeta('kpId');
  @override
  late final GeneratedColumn<String> kpId = GeneratedColumn<String>(
    'kp_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wrongAnswerJsonMeta = const VerificationMeta(
    'wrongAnswerJson',
  );
  @override
  late final GeneratedColumn<String> wrongAnswerJson = GeneratedColumn<String>(
    'wrong_answer_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorTagsJsonMeta = const VerificationMeta(
    'errorTagsJson',
  );
  @override
  late final GeneratedColumn<String> errorTagsJson = GeneratedColumn<String>(
    'error_tags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _srsStageMeta = const VerificationMeta(
    'srsStage',
  );
  @override
  late final GeneratedColumn<int> srsStage = GeneratedColumn<int>(
    'srs_stage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextReviewAtMeta = const VerificationMeta(
    'nextReviewAt',
  );
  @override
  late final GeneratedColumn<int> nextReviewAt = GeneratedColumn<int>(
    'next_review_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolvedAtMeta = const VerificationMeta(
    'resolvedAt',
  );
  @override
  late final GeneratedColumn<int> resolvedAt = GeneratedColumn<int>(
    'resolved_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    profileId,
    questionId,
    kpId,
    wrongAnswerJson,
    errorTagsJson,
    srsStage,
    nextReviewAt,
    resolvedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'mistake_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<MistakeRecordsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('question_id')) {
      context.handle(
        _questionIdMeta,
        questionId.isAcceptableOrUnknown(data['question_id']!, _questionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('kp_id')) {
      context.handle(
        _kpIdMeta,
        kpId.isAcceptableOrUnknown(data['kp_id']!, _kpIdMeta),
      );
    } else if (isInserting) {
      context.missing(_kpIdMeta);
    }
    if (data.containsKey('wrong_answer_json')) {
      context.handle(
        _wrongAnswerJsonMeta,
        wrongAnswerJson.isAcceptableOrUnknown(
          data['wrong_answer_json']!,
          _wrongAnswerJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_wrongAnswerJsonMeta);
    }
    if (data.containsKey('error_tags_json')) {
      context.handle(
        _errorTagsJsonMeta,
        errorTagsJson.isAcceptableOrUnknown(
          data['error_tags_json']!,
          _errorTagsJsonMeta,
        ),
      );
    }
    if (data.containsKey('srs_stage')) {
      context.handle(
        _srsStageMeta,
        srsStage.isAcceptableOrUnknown(data['srs_stage']!, _srsStageMeta),
      );
    }
    if (data.containsKey('next_review_at')) {
      context.handle(
        _nextReviewAtMeta,
        nextReviewAt.isAcceptableOrUnknown(
          data['next_review_at']!,
          _nextReviewAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nextReviewAtMeta);
    }
    if (data.containsKey('resolved_at')) {
      context.handle(
        _resolvedAtMeta,
        resolvedAt.isAcceptableOrUnknown(data['resolved_at']!, _resolvedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MistakeRecordsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MistakeRecordsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      questionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}question_id'],
      )!,
      kpId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kp_id'],
      )!,
      wrongAnswerJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wrong_answer_json'],
      )!,
      errorTagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_tags_json'],
      )!,
      srsStage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}srs_stage'],
      )!,
      nextReviewAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_review_at'],
      )!,
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resolved_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $MistakeRecordsTableTable createAlias(String alias) {
    return $MistakeRecordsTableTable(attachedDatabase, alias);
  }
}

class MistakeRecordsTableData extends DataClass
    implements Insertable<MistakeRecordsTableData> {
  final int id;
  final String profileId;
  final String questionId;
  final String kpId;
  final String wrongAnswerJson;
  final String errorTagsJson;
  final int srsStage;
  final int nextReviewAt;
  final int? resolvedAt;
  final int createdAt;
  const MistakeRecordsTableData({
    required this.id,
    required this.profileId,
    required this.questionId,
    required this.kpId,
    required this.wrongAnswerJson,
    required this.errorTagsJson,
    required this.srsStage,
    required this.nextReviewAt,
    this.resolvedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['profile_id'] = Variable<String>(profileId);
    map['question_id'] = Variable<String>(questionId);
    map['kp_id'] = Variable<String>(kpId);
    map['wrong_answer_json'] = Variable<String>(wrongAnswerJson);
    map['error_tags_json'] = Variable<String>(errorTagsJson);
    map['srs_stage'] = Variable<int>(srsStage);
    map['next_review_at'] = Variable<int>(nextReviewAt);
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<int>(resolvedAt);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  MistakeRecordsTableCompanion toCompanion(bool nullToAbsent) {
    return MistakeRecordsTableCompanion(
      id: Value(id),
      profileId: Value(profileId),
      questionId: Value(questionId),
      kpId: Value(kpId),
      wrongAnswerJson: Value(wrongAnswerJson),
      errorTagsJson: Value(errorTagsJson),
      srsStage: Value(srsStage),
      nextReviewAt: Value(nextReviewAt),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
      createdAt: Value(createdAt),
    );
  }

  factory MistakeRecordsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MistakeRecordsTableData(
      id: serializer.fromJson<int>(json['id']),
      profileId: serializer.fromJson<String>(json['profileId']),
      questionId: serializer.fromJson<String>(json['questionId']),
      kpId: serializer.fromJson<String>(json['kpId']),
      wrongAnswerJson: serializer.fromJson<String>(json['wrongAnswerJson']),
      errorTagsJson: serializer.fromJson<String>(json['errorTagsJson']),
      srsStage: serializer.fromJson<int>(json['srsStage']),
      nextReviewAt: serializer.fromJson<int>(json['nextReviewAt']),
      resolvedAt: serializer.fromJson<int?>(json['resolvedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'profileId': serializer.toJson<String>(profileId),
      'questionId': serializer.toJson<String>(questionId),
      'kpId': serializer.toJson<String>(kpId),
      'wrongAnswerJson': serializer.toJson<String>(wrongAnswerJson),
      'errorTagsJson': serializer.toJson<String>(errorTagsJson),
      'srsStage': serializer.toJson<int>(srsStage),
      'nextReviewAt': serializer.toJson<int>(nextReviewAt),
      'resolvedAt': serializer.toJson<int?>(resolvedAt),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  MistakeRecordsTableData copyWith({
    int? id,
    String? profileId,
    String? questionId,
    String? kpId,
    String? wrongAnswerJson,
    String? errorTagsJson,
    int? srsStage,
    int? nextReviewAt,
    Value<int?> resolvedAt = const Value.absent(),
    int? createdAt,
  }) => MistakeRecordsTableData(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    questionId: questionId ?? this.questionId,
    kpId: kpId ?? this.kpId,
    wrongAnswerJson: wrongAnswerJson ?? this.wrongAnswerJson,
    errorTagsJson: errorTagsJson ?? this.errorTagsJson,
    srsStage: srsStage ?? this.srsStage,
    nextReviewAt: nextReviewAt ?? this.nextReviewAt,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  MistakeRecordsTableData copyWithCompanion(MistakeRecordsTableCompanion data) {
    return MistakeRecordsTableData(
      id: data.id.present ? data.id.value : this.id,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      questionId: data.questionId.present
          ? data.questionId.value
          : this.questionId,
      kpId: data.kpId.present ? data.kpId.value : this.kpId,
      wrongAnswerJson: data.wrongAnswerJson.present
          ? data.wrongAnswerJson.value
          : this.wrongAnswerJson,
      errorTagsJson: data.errorTagsJson.present
          ? data.errorTagsJson.value
          : this.errorTagsJson,
      srsStage: data.srsStage.present ? data.srsStage.value : this.srsStage,
      nextReviewAt: data.nextReviewAt.present
          ? data.nextReviewAt.value
          : this.nextReviewAt,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MistakeRecordsTableData(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('questionId: $questionId, ')
          ..write('kpId: $kpId, ')
          ..write('wrongAnswerJson: $wrongAnswerJson, ')
          ..write('errorTagsJson: $errorTagsJson, ')
          ..write('srsStage: $srsStage, ')
          ..write('nextReviewAt: $nextReviewAt, ')
          ..write('resolvedAt: $resolvedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    questionId,
    kpId,
    wrongAnswerJson,
    errorTagsJson,
    srsStage,
    nextReviewAt,
    resolvedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MistakeRecordsTableData &&
          other.id == this.id &&
          other.profileId == this.profileId &&
          other.questionId == this.questionId &&
          other.kpId == this.kpId &&
          other.wrongAnswerJson == this.wrongAnswerJson &&
          other.errorTagsJson == this.errorTagsJson &&
          other.srsStage == this.srsStage &&
          other.nextReviewAt == this.nextReviewAt &&
          other.resolvedAt == this.resolvedAt &&
          other.createdAt == this.createdAt);
}

class MistakeRecordsTableCompanion
    extends UpdateCompanion<MistakeRecordsTableData> {
  final Value<int> id;
  final Value<String> profileId;
  final Value<String> questionId;
  final Value<String> kpId;
  final Value<String> wrongAnswerJson;
  final Value<String> errorTagsJson;
  final Value<int> srsStage;
  final Value<int> nextReviewAt;
  final Value<int?> resolvedAt;
  final Value<int> createdAt;
  const MistakeRecordsTableCompanion({
    this.id = const Value.absent(),
    this.profileId = const Value.absent(),
    this.questionId = const Value.absent(),
    this.kpId = const Value.absent(),
    this.wrongAnswerJson = const Value.absent(),
    this.errorTagsJson = const Value.absent(),
    this.srsStage = const Value.absent(),
    this.nextReviewAt = const Value.absent(),
    this.resolvedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  MistakeRecordsTableCompanion.insert({
    this.id = const Value.absent(),
    required String profileId,
    required String questionId,
    required String kpId,
    required String wrongAnswerJson,
    this.errorTagsJson = const Value.absent(),
    this.srsStage = const Value.absent(),
    required int nextReviewAt,
    this.resolvedAt = const Value.absent(),
    required int createdAt,
  }) : profileId = Value(profileId),
       questionId = Value(questionId),
       kpId = Value(kpId),
       wrongAnswerJson = Value(wrongAnswerJson),
       nextReviewAt = Value(nextReviewAt),
       createdAt = Value(createdAt);
  static Insertable<MistakeRecordsTableData> custom({
    Expression<int>? id,
    Expression<String>? profileId,
    Expression<String>? questionId,
    Expression<String>? kpId,
    Expression<String>? wrongAnswerJson,
    Expression<String>? errorTagsJson,
    Expression<int>? srsStage,
    Expression<int>? nextReviewAt,
    Expression<int>? resolvedAt,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (profileId != null) 'profile_id': profileId,
      if (questionId != null) 'question_id': questionId,
      if (kpId != null) 'kp_id': kpId,
      if (wrongAnswerJson != null) 'wrong_answer_json': wrongAnswerJson,
      if (errorTagsJson != null) 'error_tags_json': errorTagsJson,
      if (srsStage != null) 'srs_stage': srsStage,
      if (nextReviewAt != null) 'next_review_at': nextReviewAt,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  MistakeRecordsTableCompanion copyWith({
    Value<int>? id,
    Value<String>? profileId,
    Value<String>? questionId,
    Value<String>? kpId,
    Value<String>? wrongAnswerJson,
    Value<String>? errorTagsJson,
    Value<int>? srsStage,
    Value<int>? nextReviewAt,
    Value<int?>? resolvedAt,
    Value<int>? createdAt,
  }) {
    return MistakeRecordsTableCompanion(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      questionId: questionId ?? this.questionId,
      kpId: kpId ?? this.kpId,
      wrongAnswerJson: wrongAnswerJson ?? this.wrongAnswerJson,
      errorTagsJson: errorTagsJson ?? this.errorTagsJson,
      srsStage: srsStage ?? this.srsStage,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (questionId.present) {
      map['question_id'] = Variable<String>(questionId.value);
    }
    if (kpId.present) {
      map['kp_id'] = Variable<String>(kpId.value);
    }
    if (wrongAnswerJson.present) {
      map['wrong_answer_json'] = Variable<String>(wrongAnswerJson.value);
    }
    if (errorTagsJson.present) {
      map['error_tags_json'] = Variable<String>(errorTagsJson.value);
    }
    if (srsStage.present) {
      map['srs_stage'] = Variable<int>(srsStage.value);
    }
    if (nextReviewAt.present) {
      map['next_review_at'] = Variable<int>(nextReviewAt.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<int>(resolvedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MistakeRecordsTableCompanion(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('questionId: $questionId, ')
          ..write('kpId: $kpId, ')
          ..write('wrongAnswerJson: $wrongAnswerJson, ')
          ..write('errorTagsJson: $errorTagsJson, ')
          ..write('srsStage: $srsStage, ')
          ..write('nextReviewAt: $nextReviewAt, ')
          ..write('resolvedAt: $resolvedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $DailyQuestsTableTable extends DailyQuestsTable
    with TableInfo<$DailyQuestsTableTable, DailyQuestsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyQuestsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cadenceMeta = const VerificationMeta(
    'cadence',
  );
  @override
  late final GeneratedColumn<String> cadence = GeneratedColumn<String>(
    'cadence',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetCountMeta = const VerificationMeta(
    'targetCount',
  );
  @override
  late final GeneratedColumn<int> targetCount = GeneratedColumn<int>(
    'target_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _progressCountMeta = const VerificationMeta(
    'progressCount',
  );
  @override
  late final GeneratedColumn<int> progressCount = GeneratedColumn<int>(
    'progress_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _claimedMeta = const VerificationMeta(
    'claimed',
  );
  @override
  late final GeneratedColumn<bool> claimed = GeneratedColumn<bool>(
    'claimed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("claimed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    profileId,
    dateKey,
    templateId,
    cadence,
    targetCount,
    progressCount,
    claimed,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_quests';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyQuestsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    } else if (isInserting) {
      context.missing(_templateIdMeta);
    }
    if (data.containsKey('cadence')) {
      context.handle(
        _cadenceMeta,
        cadence.isAcceptableOrUnknown(data['cadence']!, _cadenceMeta),
      );
    } else if (isInserting) {
      context.missing(_cadenceMeta);
    }
    if (data.containsKey('target_count')) {
      context.handle(
        _targetCountMeta,
        targetCount.isAcceptableOrUnknown(
          data['target_count']!,
          _targetCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_targetCountMeta);
    }
    if (data.containsKey('progress_count')) {
      context.handle(
        _progressCountMeta,
        progressCount.isAcceptableOrUnknown(
          data['progress_count']!,
          _progressCountMeta,
        ),
      );
    }
    if (data.containsKey('claimed')) {
      context.handle(
        _claimedMeta,
        claimed.isAcceptableOrUnknown(data['claimed']!, _claimedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DailyQuestsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyQuestsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      )!,
      cadence: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cadence'],
      )!,
      targetCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_count'],
      )!,
      progressCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}progress_count'],
      )!,
      claimed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}claimed'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DailyQuestsTableTable createAlias(String alias) {
    return $DailyQuestsTableTable(attachedDatabase, alias);
  }
}

class DailyQuestsTableData extends DataClass
    implements Insertable<DailyQuestsTableData> {
  final String id;
  final String profileId;
  final String dateKey;
  final String templateId;
  final String cadence;
  final int targetCount;
  final int progressCount;
  final bool claimed;
  final int updatedAt;
  const DailyQuestsTableData({
    required this.id,
    required this.profileId,
    required this.dateKey,
    required this.templateId,
    required this.cadence,
    required this.targetCount,
    required this.progressCount,
    required this.claimed,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['profile_id'] = Variable<String>(profileId);
    map['date_key'] = Variable<String>(dateKey);
    map['template_id'] = Variable<String>(templateId);
    map['cadence'] = Variable<String>(cadence);
    map['target_count'] = Variable<int>(targetCount);
    map['progress_count'] = Variable<int>(progressCount);
    map['claimed'] = Variable<bool>(claimed);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  DailyQuestsTableCompanion toCompanion(bool nullToAbsent) {
    return DailyQuestsTableCompanion(
      id: Value(id),
      profileId: Value(profileId),
      dateKey: Value(dateKey),
      templateId: Value(templateId),
      cadence: Value(cadence),
      targetCount: Value(targetCount),
      progressCount: Value(progressCount),
      claimed: Value(claimed),
      updatedAt: Value(updatedAt),
    );
  }

  factory DailyQuestsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyQuestsTableData(
      id: serializer.fromJson<String>(json['id']),
      profileId: serializer.fromJson<String>(json['profileId']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      templateId: serializer.fromJson<String>(json['templateId']),
      cadence: serializer.fromJson<String>(json['cadence']),
      targetCount: serializer.fromJson<int>(json['targetCount']),
      progressCount: serializer.fromJson<int>(json['progressCount']),
      claimed: serializer.fromJson<bool>(json['claimed']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'profileId': serializer.toJson<String>(profileId),
      'dateKey': serializer.toJson<String>(dateKey),
      'templateId': serializer.toJson<String>(templateId),
      'cadence': serializer.toJson<String>(cadence),
      'targetCount': serializer.toJson<int>(targetCount),
      'progressCount': serializer.toJson<int>(progressCount),
      'claimed': serializer.toJson<bool>(claimed),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  DailyQuestsTableData copyWith({
    String? id,
    String? profileId,
    String? dateKey,
    String? templateId,
    String? cadence,
    int? targetCount,
    int? progressCount,
    bool? claimed,
    int? updatedAt,
  }) => DailyQuestsTableData(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    dateKey: dateKey ?? this.dateKey,
    templateId: templateId ?? this.templateId,
    cadence: cadence ?? this.cadence,
    targetCount: targetCount ?? this.targetCount,
    progressCount: progressCount ?? this.progressCount,
    claimed: claimed ?? this.claimed,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DailyQuestsTableData copyWithCompanion(DailyQuestsTableCompanion data) {
    return DailyQuestsTableData(
      id: data.id.present ? data.id.value : this.id,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      templateId: data.templateId.present
          ? data.templateId.value
          : this.templateId,
      cadence: data.cadence.present ? data.cadence.value : this.cadence,
      targetCount: data.targetCount.present
          ? data.targetCount.value
          : this.targetCount,
      progressCount: data.progressCount.present
          ? data.progressCount.value
          : this.progressCount,
      claimed: data.claimed.present ? data.claimed.value : this.claimed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyQuestsTableData(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('dateKey: $dateKey, ')
          ..write('templateId: $templateId, ')
          ..write('cadence: $cadence, ')
          ..write('targetCount: $targetCount, ')
          ..write('progressCount: $progressCount, ')
          ..write('claimed: $claimed, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    dateKey,
    templateId,
    cadence,
    targetCount,
    progressCount,
    claimed,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyQuestsTableData &&
          other.id == this.id &&
          other.profileId == this.profileId &&
          other.dateKey == this.dateKey &&
          other.templateId == this.templateId &&
          other.cadence == this.cadence &&
          other.targetCount == this.targetCount &&
          other.progressCount == this.progressCount &&
          other.claimed == this.claimed &&
          other.updatedAt == this.updatedAt);
}

class DailyQuestsTableCompanion extends UpdateCompanion<DailyQuestsTableData> {
  final Value<String> id;
  final Value<String> profileId;
  final Value<String> dateKey;
  final Value<String> templateId;
  final Value<String> cadence;
  final Value<int> targetCount;
  final Value<int> progressCount;
  final Value<bool> claimed;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const DailyQuestsTableCompanion({
    this.id = const Value.absent(),
    this.profileId = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.templateId = const Value.absent(),
    this.cadence = const Value.absent(),
    this.targetCount = const Value.absent(),
    this.progressCount = const Value.absent(),
    this.claimed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DailyQuestsTableCompanion.insert({
    required String id,
    required String profileId,
    required String dateKey,
    required String templateId,
    required String cadence,
    required int targetCount,
    this.progressCount = const Value.absent(),
    this.claimed = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       profileId = Value(profileId),
       dateKey = Value(dateKey),
       templateId = Value(templateId),
       cadence = Value(cadence),
       targetCount = Value(targetCount),
       updatedAt = Value(updatedAt);
  static Insertable<DailyQuestsTableData> custom({
    Expression<String>? id,
    Expression<String>? profileId,
    Expression<String>? dateKey,
    Expression<String>? templateId,
    Expression<String>? cadence,
    Expression<int>? targetCount,
    Expression<int>? progressCount,
    Expression<bool>? claimed,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (profileId != null) 'profile_id': profileId,
      if (dateKey != null) 'date_key': dateKey,
      if (templateId != null) 'template_id': templateId,
      if (cadence != null) 'cadence': cadence,
      if (targetCount != null) 'target_count': targetCount,
      if (progressCount != null) 'progress_count': progressCount,
      if (claimed != null) 'claimed': claimed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DailyQuestsTableCompanion copyWith({
    Value<String>? id,
    Value<String>? profileId,
    Value<String>? dateKey,
    Value<String>? templateId,
    Value<String>? cadence,
    Value<int>? targetCount,
    Value<int>? progressCount,
    Value<bool>? claimed,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return DailyQuestsTableCompanion(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      dateKey: dateKey ?? this.dateKey,
      templateId: templateId ?? this.templateId,
      cadence: cadence ?? this.cadence,
      targetCount: targetCount ?? this.targetCount,
      progressCount: progressCount ?? this.progressCount,
      claimed: claimed ?? this.claimed,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (cadence.present) {
      map['cadence'] = Variable<String>(cadence.value);
    }
    if (targetCount.present) {
      map['target_count'] = Variable<int>(targetCount.value);
    }
    if (progressCount.present) {
      map['progress_count'] = Variable<int>(progressCount.value);
    }
    if (claimed.present) {
      map['claimed'] = Variable<bool>(claimed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyQuestsTableCompanion(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('dateKey: $dateKey, ')
          ..write('templateId: $templateId, ')
          ..write('cadence: $cadence, ')
          ..write('targetCount: $targetCount, ')
          ..write('progressCount: $progressCount, ')
          ..write('claimed: $claimed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ParentSettingsTableTable extends ParentSettingsTable
    with TableInfo<$ParentSettingsTableTable, ParentSettingsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ParentSettingsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pinHashMeta = const VerificationMeta(
    'pinHash',
  );
  @override
  late final GeneratedColumn<String> pinHash = GeneratedColumn<String>(
    'pin_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledGradesJsonMeta = const VerificationMeta(
    'enabledGradesJson',
  );
  @override
  late final GeneratedColumn<String> enabledGradesJson =
      GeneratedColumn<String>(
        'enabled_grades_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[1]'),
      );
  static const VerificationMeta _enabledSubjectsJsonMeta =
      const VerificationMeta('enabledSubjectsJson');
  @override
  late final GeneratedColumn<String> enabledSubjectsJson =
      GeneratedColumn<String>(
        'enabled_subjects_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('["chinese","math","english","literacy"]'),
      );
  static const VerificationMeta _dailyLimitMinutesMeta = const VerificationMeta(
    'dailyLimitMinutes',
  );
  @override
  late final GeneratedColumn<int> dailyLimitMinutes = GeneratedColumn<int>(
    'daily_limit_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(40),
  );
  static const VerificationMeta _eyeRestIntervalMinutesMeta =
      const VerificationMeta('eyeRestIntervalMinutes');
  @override
  late final GeneratedColumn<int> eyeRestIntervalMinutes = GeneratedColumn<int>(
    'eye_rest_interval_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(20),
  );
  static const VerificationMeta _dailyQuestTargetMeta = const VerificationMeta(
    'dailyQuestTarget',
  );
  @override
  late final GeneratedColumn<int> dailyQuestTarget = GeneratedColumn<int>(
    'daily_quest_target',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3),
  );
  static const VerificationMeta _bgmEnabledMeta = const VerificationMeta(
    'bgmEnabled',
  );
  @override
  late final GeneratedColumn<bool> bgmEnabled = GeneratedColumn<bool>(
    'bgm_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("bgm_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _sfxEnabledMeta = const VerificationMeta(
    'sfxEnabled',
  );
  @override
  late final GeneratedColumn<bool> sfxEnabled = GeneratedColumn<bool>(
    'sfx_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("sfx_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _voiceAutoPlayMeta = const VerificationMeta(
    'voiceAutoPlay',
  );
  @override
  late final GeneratedColumn<bool> voiceAutoPlay = GeneratedColumn<bool>(
    'voice_auto_play',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("voice_auto_play" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    pinHash,
    enabledGradesJson,
    enabledSubjectsJson,
    dailyLimitMinutes,
    eyeRestIntervalMinutes,
    dailyQuestTarget,
    bgmEnabled,
    sfxEnabled,
    voiceAutoPlay,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'parent_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<ParentSettingsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('pin_hash')) {
      context.handle(
        _pinHashMeta,
        pinHash.isAcceptableOrUnknown(data['pin_hash']!, _pinHashMeta),
      );
    }
    if (data.containsKey('enabled_grades_json')) {
      context.handle(
        _enabledGradesJsonMeta,
        enabledGradesJson.isAcceptableOrUnknown(
          data['enabled_grades_json']!,
          _enabledGradesJsonMeta,
        ),
      );
    }
    if (data.containsKey('enabled_subjects_json')) {
      context.handle(
        _enabledSubjectsJsonMeta,
        enabledSubjectsJson.isAcceptableOrUnknown(
          data['enabled_subjects_json']!,
          _enabledSubjectsJsonMeta,
        ),
      );
    }
    if (data.containsKey('daily_limit_minutes')) {
      context.handle(
        _dailyLimitMinutesMeta,
        dailyLimitMinutes.isAcceptableOrUnknown(
          data['daily_limit_minutes']!,
          _dailyLimitMinutesMeta,
        ),
      );
    }
    if (data.containsKey('eye_rest_interval_minutes')) {
      context.handle(
        _eyeRestIntervalMinutesMeta,
        eyeRestIntervalMinutes.isAcceptableOrUnknown(
          data['eye_rest_interval_minutes']!,
          _eyeRestIntervalMinutesMeta,
        ),
      );
    }
    if (data.containsKey('daily_quest_target')) {
      context.handle(
        _dailyQuestTargetMeta,
        dailyQuestTarget.isAcceptableOrUnknown(
          data['daily_quest_target']!,
          _dailyQuestTargetMeta,
        ),
      );
    }
    if (data.containsKey('bgm_enabled')) {
      context.handle(
        _bgmEnabledMeta,
        bgmEnabled.isAcceptableOrUnknown(data['bgm_enabled']!, _bgmEnabledMeta),
      );
    }
    if (data.containsKey('sfx_enabled')) {
      context.handle(
        _sfxEnabledMeta,
        sfxEnabled.isAcceptableOrUnknown(data['sfx_enabled']!, _sfxEnabledMeta),
      );
    }
    if (data.containsKey('voice_auto_play')) {
      context.handle(
        _voiceAutoPlayMeta,
        voiceAutoPlay.isAcceptableOrUnknown(
          data['voice_auto_play']!,
          _voiceAutoPlayMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId};
  @override
  ParentSettingsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ParentSettingsTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      pinHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pin_hash'],
      ),
      enabledGradesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}enabled_grades_json'],
      )!,
      enabledSubjectsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}enabled_subjects_json'],
      )!,
      dailyLimitMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}daily_limit_minutes'],
      )!,
      eyeRestIntervalMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}eye_rest_interval_minutes'],
      )!,
      dailyQuestTarget: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}daily_quest_target'],
      )!,
      bgmEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}bgm_enabled'],
      )!,
      sfxEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}sfx_enabled'],
      )!,
      voiceAutoPlay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}voice_auto_play'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ParentSettingsTableTable createAlias(String alias) {
    return $ParentSettingsTableTable(attachedDatabase, alias);
  }
}

class ParentSettingsTableData extends DataClass
    implements Insertable<ParentSettingsTableData> {
  final String profileId;
  final String? pinHash;
  final String enabledGradesJson;
  final String enabledSubjectsJson;
  final int dailyLimitMinutes;
  final int eyeRestIntervalMinutes;
  final int dailyQuestTarget;
  final bool bgmEnabled;
  final bool sfxEnabled;
  final bool voiceAutoPlay;
  final int updatedAt;
  const ParentSettingsTableData({
    required this.profileId,
    this.pinHash,
    required this.enabledGradesJson,
    required this.enabledSubjectsJson,
    required this.dailyLimitMinutes,
    required this.eyeRestIntervalMinutes,
    required this.dailyQuestTarget,
    required this.bgmEnabled,
    required this.sfxEnabled,
    required this.voiceAutoPlay,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    if (!nullToAbsent || pinHash != null) {
      map['pin_hash'] = Variable<String>(pinHash);
    }
    map['enabled_grades_json'] = Variable<String>(enabledGradesJson);
    map['enabled_subjects_json'] = Variable<String>(enabledSubjectsJson);
    map['daily_limit_minutes'] = Variable<int>(dailyLimitMinutes);
    map['eye_rest_interval_minutes'] = Variable<int>(eyeRestIntervalMinutes);
    map['daily_quest_target'] = Variable<int>(dailyQuestTarget);
    map['bgm_enabled'] = Variable<bool>(bgmEnabled);
    map['sfx_enabled'] = Variable<bool>(sfxEnabled);
    map['voice_auto_play'] = Variable<bool>(voiceAutoPlay);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ParentSettingsTableCompanion toCompanion(bool nullToAbsent) {
    return ParentSettingsTableCompanion(
      profileId: Value(profileId),
      pinHash: pinHash == null && nullToAbsent
          ? const Value.absent()
          : Value(pinHash),
      enabledGradesJson: Value(enabledGradesJson),
      enabledSubjectsJson: Value(enabledSubjectsJson),
      dailyLimitMinutes: Value(dailyLimitMinutes),
      eyeRestIntervalMinutes: Value(eyeRestIntervalMinutes),
      dailyQuestTarget: Value(dailyQuestTarget),
      bgmEnabled: Value(bgmEnabled),
      sfxEnabled: Value(sfxEnabled),
      voiceAutoPlay: Value(voiceAutoPlay),
      updatedAt: Value(updatedAt),
    );
  }

  factory ParentSettingsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ParentSettingsTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      pinHash: serializer.fromJson<String?>(json['pinHash']),
      enabledGradesJson: serializer.fromJson<String>(json['enabledGradesJson']),
      enabledSubjectsJson: serializer.fromJson<String>(
        json['enabledSubjectsJson'],
      ),
      dailyLimitMinutes: serializer.fromJson<int>(json['dailyLimitMinutes']),
      eyeRestIntervalMinutes: serializer.fromJson<int>(
        json['eyeRestIntervalMinutes'],
      ),
      dailyQuestTarget: serializer.fromJson<int>(json['dailyQuestTarget']),
      bgmEnabled: serializer.fromJson<bool>(json['bgmEnabled']),
      sfxEnabled: serializer.fromJson<bool>(json['sfxEnabled']),
      voiceAutoPlay: serializer.fromJson<bool>(json['voiceAutoPlay']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'pinHash': serializer.toJson<String?>(pinHash),
      'enabledGradesJson': serializer.toJson<String>(enabledGradesJson),
      'enabledSubjectsJson': serializer.toJson<String>(enabledSubjectsJson),
      'dailyLimitMinutes': serializer.toJson<int>(dailyLimitMinutes),
      'eyeRestIntervalMinutes': serializer.toJson<int>(eyeRestIntervalMinutes),
      'dailyQuestTarget': serializer.toJson<int>(dailyQuestTarget),
      'bgmEnabled': serializer.toJson<bool>(bgmEnabled),
      'sfxEnabled': serializer.toJson<bool>(sfxEnabled),
      'voiceAutoPlay': serializer.toJson<bool>(voiceAutoPlay),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ParentSettingsTableData copyWith({
    String? profileId,
    Value<String?> pinHash = const Value.absent(),
    String? enabledGradesJson,
    String? enabledSubjectsJson,
    int? dailyLimitMinutes,
    int? eyeRestIntervalMinutes,
    int? dailyQuestTarget,
    bool? bgmEnabled,
    bool? sfxEnabled,
    bool? voiceAutoPlay,
    int? updatedAt,
  }) => ParentSettingsTableData(
    profileId: profileId ?? this.profileId,
    pinHash: pinHash.present ? pinHash.value : this.pinHash,
    enabledGradesJson: enabledGradesJson ?? this.enabledGradesJson,
    enabledSubjectsJson: enabledSubjectsJson ?? this.enabledSubjectsJson,
    dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
    eyeRestIntervalMinutes:
        eyeRestIntervalMinutes ?? this.eyeRestIntervalMinutes,
    dailyQuestTarget: dailyQuestTarget ?? this.dailyQuestTarget,
    bgmEnabled: bgmEnabled ?? this.bgmEnabled,
    sfxEnabled: sfxEnabled ?? this.sfxEnabled,
    voiceAutoPlay: voiceAutoPlay ?? this.voiceAutoPlay,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ParentSettingsTableData copyWithCompanion(ParentSettingsTableCompanion data) {
    return ParentSettingsTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      pinHash: data.pinHash.present ? data.pinHash.value : this.pinHash,
      enabledGradesJson: data.enabledGradesJson.present
          ? data.enabledGradesJson.value
          : this.enabledGradesJson,
      enabledSubjectsJson: data.enabledSubjectsJson.present
          ? data.enabledSubjectsJson.value
          : this.enabledSubjectsJson,
      dailyLimitMinutes: data.dailyLimitMinutes.present
          ? data.dailyLimitMinutes.value
          : this.dailyLimitMinutes,
      eyeRestIntervalMinutes: data.eyeRestIntervalMinutes.present
          ? data.eyeRestIntervalMinutes.value
          : this.eyeRestIntervalMinutes,
      dailyQuestTarget: data.dailyQuestTarget.present
          ? data.dailyQuestTarget.value
          : this.dailyQuestTarget,
      bgmEnabled: data.bgmEnabled.present
          ? data.bgmEnabled.value
          : this.bgmEnabled,
      sfxEnabled: data.sfxEnabled.present
          ? data.sfxEnabled.value
          : this.sfxEnabled,
      voiceAutoPlay: data.voiceAutoPlay.present
          ? data.voiceAutoPlay.value
          : this.voiceAutoPlay,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ParentSettingsTableData(')
          ..write('profileId: $profileId, ')
          ..write('pinHash: $pinHash, ')
          ..write('enabledGradesJson: $enabledGradesJson, ')
          ..write('enabledSubjectsJson: $enabledSubjectsJson, ')
          ..write('dailyLimitMinutes: $dailyLimitMinutes, ')
          ..write('eyeRestIntervalMinutes: $eyeRestIntervalMinutes, ')
          ..write('dailyQuestTarget: $dailyQuestTarget, ')
          ..write('bgmEnabled: $bgmEnabled, ')
          ..write('sfxEnabled: $sfxEnabled, ')
          ..write('voiceAutoPlay: $voiceAutoPlay, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    pinHash,
    enabledGradesJson,
    enabledSubjectsJson,
    dailyLimitMinutes,
    eyeRestIntervalMinutes,
    dailyQuestTarget,
    bgmEnabled,
    sfxEnabled,
    voiceAutoPlay,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ParentSettingsTableData &&
          other.profileId == this.profileId &&
          other.pinHash == this.pinHash &&
          other.enabledGradesJson == this.enabledGradesJson &&
          other.enabledSubjectsJson == this.enabledSubjectsJson &&
          other.dailyLimitMinutes == this.dailyLimitMinutes &&
          other.eyeRestIntervalMinutes == this.eyeRestIntervalMinutes &&
          other.dailyQuestTarget == this.dailyQuestTarget &&
          other.bgmEnabled == this.bgmEnabled &&
          other.sfxEnabled == this.sfxEnabled &&
          other.voiceAutoPlay == this.voiceAutoPlay &&
          other.updatedAt == this.updatedAt);
}

class ParentSettingsTableCompanion
    extends UpdateCompanion<ParentSettingsTableData> {
  final Value<String> profileId;
  final Value<String?> pinHash;
  final Value<String> enabledGradesJson;
  final Value<String> enabledSubjectsJson;
  final Value<int> dailyLimitMinutes;
  final Value<int> eyeRestIntervalMinutes;
  final Value<int> dailyQuestTarget;
  final Value<bool> bgmEnabled;
  final Value<bool> sfxEnabled;
  final Value<bool> voiceAutoPlay;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ParentSettingsTableCompanion({
    this.profileId = const Value.absent(),
    this.pinHash = const Value.absent(),
    this.enabledGradesJson = const Value.absent(),
    this.enabledSubjectsJson = const Value.absent(),
    this.dailyLimitMinutes = const Value.absent(),
    this.eyeRestIntervalMinutes = const Value.absent(),
    this.dailyQuestTarget = const Value.absent(),
    this.bgmEnabled = const Value.absent(),
    this.sfxEnabled = const Value.absent(),
    this.voiceAutoPlay = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ParentSettingsTableCompanion.insert({
    required String profileId,
    this.pinHash = const Value.absent(),
    this.enabledGradesJson = const Value.absent(),
    this.enabledSubjectsJson = const Value.absent(),
    this.dailyLimitMinutes = const Value.absent(),
    this.eyeRestIntervalMinutes = const Value.absent(),
    this.dailyQuestTarget = const Value.absent(),
    this.bgmEnabled = const Value.absent(),
    this.sfxEnabled = const Value.absent(),
    this.voiceAutoPlay = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       updatedAt = Value(updatedAt);
  static Insertable<ParentSettingsTableData> custom({
    Expression<String>? profileId,
    Expression<String>? pinHash,
    Expression<String>? enabledGradesJson,
    Expression<String>? enabledSubjectsJson,
    Expression<int>? dailyLimitMinutes,
    Expression<int>? eyeRestIntervalMinutes,
    Expression<int>? dailyQuestTarget,
    Expression<bool>? bgmEnabled,
    Expression<bool>? sfxEnabled,
    Expression<bool>? voiceAutoPlay,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (pinHash != null) 'pin_hash': pinHash,
      if (enabledGradesJson != null) 'enabled_grades_json': enabledGradesJson,
      if (enabledSubjectsJson != null)
        'enabled_subjects_json': enabledSubjectsJson,
      if (dailyLimitMinutes != null) 'daily_limit_minutes': dailyLimitMinutes,
      if (eyeRestIntervalMinutes != null)
        'eye_rest_interval_minutes': eyeRestIntervalMinutes,
      if (dailyQuestTarget != null) 'daily_quest_target': dailyQuestTarget,
      if (bgmEnabled != null) 'bgm_enabled': bgmEnabled,
      if (sfxEnabled != null) 'sfx_enabled': sfxEnabled,
      if (voiceAutoPlay != null) 'voice_auto_play': voiceAutoPlay,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ParentSettingsTableCompanion copyWith({
    Value<String>? profileId,
    Value<String?>? pinHash,
    Value<String>? enabledGradesJson,
    Value<String>? enabledSubjectsJson,
    Value<int>? dailyLimitMinutes,
    Value<int>? eyeRestIntervalMinutes,
    Value<int>? dailyQuestTarget,
    Value<bool>? bgmEnabled,
    Value<bool>? sfxEnabled,
    Value<bool>? voiceAutoPlay,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ParentSettingsTableCompanion(
      profileId: profileId ?? this.profileId,
      pinHash: pinHash ?? this.pinHash,
      enabledGradesJson: enabledGradesJson ?? this.enabledGradesJson,
      enabledSubjectsJson: enabledSubjectsJson ?? this.enabledSubjectsJson,
      dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
      eyeRestIntervalMinutes:
          eyeRestIntervalMinutes ?? this.eyeRestIntervalMinutes,
      dailyQuestTarget: dailyQuestTarget ?? this.dailyQuestTarget,
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      voiceAutoPlay: voiceAutoPlay ?? this.voiceAutoPlay,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (pinHash.present) {
      map['pin_hash'] = Variable<String>(pinHash.value);
    }
    if (enabledGradesJson.present) {
      map['enabled_grades_json'] = Variable<String>(enabledGradesJson.value);
    }
    if (enabledSubjectsJson.present) {
      map['enabled_subjects_json'] = Variable<String>(
        enabledSubjectsJson.value,
      );
    }
    if (dailyLimitMinutes.present) {
      map['daily_limit_minutes'] = Variable<int>(dailyLimitMinutes.value);
    }
    if (eyeRestIntervalMinutes.present) {
      map['eye_rest_interval_minutes'] = Variable<int>(
        eyeRestIntervalMinutes.value,
      );
    }
    if (dailyQuestTarget.present) {
      map['daily_quest_target'] = Variable<int>(dailyQuestTarget.value);
    }
    if (bgmEnabled.present) {
      map['bgm_enabled'] = Variable<bool>(bgmEnabled.value);
    }
    if (sfxEnabled.present) {
      map['sfx_enabled'] = Variable<bool>(sfxEnabled.value);
    }
    if (voiceAutoPlay.present) {
      map['voice_auto_play'] = Variable<bool>(voiceAutoPlay.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ParentSettingsTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('pinHash: $pinHash, ')
          ..write('enabledGradesJson: $enabledGradesJson, ')
          ..write('enabledSubjectsJson: $enabledSubjectsJson, ')
          ..write('dailyLimitMinutes: $dailyLimitMinutes, ')
          ..write('eyeRestIntervalMinutes: $eyeRestIntervalMinutes, ')
          ..write('dailyQuestTarget: $dailyQuestTarget, ')
          ..write('bgmEnabled: $bgmEnabled, ')
          ..write('sfxEnabled: $sfxEnabled, ')
          ..write('voiceAutoPlay: $voiceAutoPlay, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StreakStatesTableTable extends StreakStatesTable
    with TableInfo<$StreakStatesTableTable, StreakStatesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StreakStatesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentStreakMeta = const VerificationMeta(
    'currentStreak',
  );
  @override
  late final GeneratedColumn<int> currentStreak = GeneratedColumn<int>(
    'current_streak',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _longestStreakMeta = const VerificationMeta(
    'longestStreak',
  );
  @override
  late final GeneratedColumn<int> longestStreak = GeneratedColumn<int>(
    'longest_streak',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastCheckinDateKeyMeta =
      const VerificationMeta('lastCheckinDateKey');
  @override
  late final GeneratedColumn<String> lastCheckinDateKey =
      GeneratedColumn<String>(
        'last_checkin_date_key',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _restCardMonthKeyMeta = const VerificationMeta(
    'restCardMonthKey',
  );
  @override
  late final GeneratedColumn<String> restCardMonthKey = GeneratedColumn<String>(
    'rest_card_month_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _restCardsRemainingMeta =
      const VerificationMeta('restCardsRemaining');
  @override
  late final GeneratedColumn<int> restCardsRemaining = GeneratedColumn<int>(
    'rest_cards_remaining',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _checkedInDatesJsonMeta =
      const VerificationMeta('checkedInDatesJson');
  @override
  late final GeneratedColumn<String> checkedInDatesJson =
      GeneratedColumn<String>(
        'checked_in_dates_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _restCardUsedDatesJsonMeta =
      const VerificationMeta('restCardUsedDatesJson');
  @override
  late final GeneratedColumn<String> restCardUsedDatesJson =
      GeneratedColumn<String>(
        'rest_card_used_dates_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _claimedMilestonesJsonMeta =
      const VerificationMeta('claimedMilestonesJson');
  @override
  late final GeneratedColumn<String> claimedMilestonesJson =
      GeneratedColumn<String>(
        'claimed_milestones_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    currentStreak,
    longestStreak,
    lastCheckinDateKey,
    restCardMonthKey,
    restCardsRemaining,
    checkedInDatesJson,
    restCardUsedDatesJson,
    claimedMilestonesJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'streak_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<StreakStatesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('current_streak')) {
      context.handle(
        _currentStreakMeta,
        currentStreak.isAcceptableOrUnknown(
          data['current_streak']!,
          _currentStreakMeta,
        ),
      );
    }
    if (data.containsKey('longest_streak')) {
      context.handle(
        _longestStreakMeta,
        longestStreak.isAcceptableOrUnknown(
          data['longest_streak']!,
          _longestStreakMeta,
        ),
      );
    }
    if (data.containsKey('last_checkin_date_key')) {
      context.handle(
        _lastCheckinDateKeyMeta,
        lastCheckinDateKey.isAcceptableOrUnknown(
          data['last_checkin_date_key']!,
          _lastCheckinDateKeyMeta,
        ),
      );
    }
    if (data.containsKey('rest_card_month_key')) {
      context.handle(
        _restCardMonthKeyMeta,
        restCardMonthKey.isAcceptableOrUnknown(
          data['rest_card_month_key']!,
          _restCardMonthKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_restCardMonthKeyMeta);
    }
    if (data.containsKey('rest_cards_remaining')) {
      context.handle(
        _restCardsRemainingMeta,
        restCardsRemaining.isAcceptableOrUnknown(
          data['rest_cards_remaining']!,
          _restCardsRemainingMeta,
        ),
      );
    }
    if (data.containsKey('checked_in_dates_json')) {
      context.handle(
        _checkedInDatesJsonMeta,
        checkedInDatesJson.isAcceptableOrUnknown(
          data['checked_in_dates_json']!,
          _checkedInDatesJsonMeta,
        ),
      );
    }
    if (data.containsKey('rest_card_used_dates_json')) {
      context.handle(
        _restCardUsedDatesJsonMeta,
        restCardUsedDatesJson.isAcceptableOrUnknown(
          data['rest_card_used_dates_json']!,
          _restCardUsedDatesJsonMeta,
        ),
      );
    }
    if (data.containsKey('claimed_milestones_json')) {
      context.handle(
        _claimedMilestonesJsonMeta,
        claimedMilestonesJson.isAcceptableOrUnknown(
          data['claimed_milestones_json']!,
          _claimedMilestonesJsonMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId};
  @override
  StreakStatesTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StreakStatesTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      currentStreak: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_streak'],
      )!,
      longestStreak: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}longest_streak'],
      )!,
      lastCheckinDateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_checkin_date_key'],
      ),
      restCardMonthKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rest_card_month_key'],
      )!,
      restCardsRemaining: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_cards_remaining'],
      )!,
      checkedInDatesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checked_in_dates_json'],
      )!,
      restCardUsedDatesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rest_card_used_dates_json'],
      )!,
      claimedMilestonesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}claimed_milestones_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StreakStatesTableTable createAlias(String alias) {
    return $StreakStatesTableTable(attachedDatabase, alias);
  }
}

class StreakStatesTableData extends DataClass
    implements Insertable<StreakStatesTableData> {
  final String profileId;
  final int currentStreak;
  final int longestStreak;
  final String? lastCheckinDateKey;
  final String restCardMonthKey;
  final int restCardsRemaining;
  final String checkedInDatesJson;
  final String restCardUsedDatesJson;
  final String claimedMilestonesJson;
  final int updatedAt;
  const StreakStatesTableData({
    required this.profileId,
    required this.currentStreak,
    required this.longestStreak,
    this.lastCheckinDateKey,
    required this.restCardMonthKey,
    required this.restCardsRemaining,
    required this.checkedInDatesJson,
    required this.restCardUsedDatesJson,
    required this.claimedMilestonesJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['current_streak'] = Variable<int>(currentStreak);
    map['longest_streak'] = Variable<int>(longestStreak);
    if (!nullToAbsent || lastCheckinDateKey != null) {
      map['last_checkin_date_key'] = Variable<String>(lastCheckinDateKey);
    }
    map['rest_card_month_key'] = Variable<String>(restCardMonthKey);
    map['rest_cards_remaining'] = Variable<int>(restCardsRemaining);
    map['checked_in_dates_json'] = Variable<String>(checkedInDatesJson);
    map['rest_card_used_dates_json'] = Variable<String>(restCardUsedDatesJson);
    map['claimed_milestones_json'] = Variable<String>(claimedMilestonesJson);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  StreakStatesTableCompanion toCompanion(bool nullToAbsent) {
    return StreakStatesTableCompanion(
      profileId: Value(profileId),
      currentStreak: Value(currentStreak),
      longestStreak: Value(longestStreak),
      lastCheckinDateKey: lastCheckinDateKey == null && nullToAbsent
          ? const Value.absent()
          : Value(lastCheckinDateKey),
      restCardMonthKey: Value(restCardMonthKey),
      restCardsRemaining: Value(restCardsRemaining),
      checkedInDatesJson: Value(checkedInDatesJson),
      restCardUsedDatesJson: Value(restCardUsedDatesJson),
      claimedMilestonesJson: Value(claimedMilestonesJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory StreakStatesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StreakStatesTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      currentStreak: serializer.fromJson<int>(json['currentStreak']),
      longestStreak: serializer.fromJson<int>(json['longestStreak']),
      lastCheckinDateKey: serializer.fromJson<String?>(
        json['lastCheckinDateKey'],
      ),
      restCardMonthKey: serializer.fromJson<String>(json['restCardMonthKey']),
      restCardsRemaining: serializer.fromJson<int>(json['restCardsRemaining']),
      checkedInDatesJson: serializer.fromJson<String>(
        json['checkedInDatesJson'],
      ),
      restCardUsedDatesJson: serializer.fromJson<String>(
        json['restCardUsedDatesJson'],
      ),
      claimedMilestonesJson: serializer.fromJson<String>(
        json['claimedMilestonesJson'],
      ),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'currentStreak': serializer.toJson<int>(currentStreak),
      'longestStreak': serializer.toJson<int>(longestStreak),
      'lastCheckinDateKey': serializer.toJson<String?>(lastCheckinDateKey),
      'restCardMonthKey': serializer.toJson<String>(restCardMonthKey),
      'restCardsRemaining': serializer.toJson<int>(restCardsRemaining),
      'checkedInDatesJson': serializer.toJson<String>(checkedInDatesJson),
      'restCardUsedDatesJson': serializer.toJson<String>(restCardUsedDatesJson),
      'claimedMilestonesJson': serializer.toJson<String>(claimedMilestonesJson),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  StreakStatesTableData copyWith({
    String? profileId,
    int? currentStreak,
    int? longestStreak,
    Value<String?> lastCheckinDateKey = const Value.absent(),
    String? restCardMonthKey,
    int? restCardsRemaining,
    String? checkedInDatesJson,
    String? restCardUsedDatesJson,
    String? claimedMilestonesJson,
    int? updatedAt,
  }) => StreakStatesTableData(
    profileId: profileId ?? this.profileId,
    currentStreak: currentStreak ?? this.currentStreak,
    longestStreak: longestStreak ?? this.longestStreak,
    lastCheckinDateKey: lastCheckinDateKey.present
        ? lastCheckinDateKey.value
        : this.lastCheckinDateKey,
    restCardMonthKey: restCardMonthKey ?? this.restCardMonthKey,
    restCardsRemaining: restCardsRemaining ?? this.restCardsRemaining,
    checkedInDatesJson: checkedInDatesJson ?? this.checkedInDatesJson,
    restCardUsedDatesJson: restCardUsedDatesJson ?? this.restCardUsedDatesJson,
    claimedMilestonesJson: claimedMilestonesJson ?? this.claimedMilestonesJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StreakStatesTableData copyWithCompanion(StreakStatesTableCompanion data) {
    return StreakStatesTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      currentStreak: data.currentStreak.present
          ? data.currentStreak.value
          : this.currentStreak,
      longestStreak: data.longestStreak.present
          ? data.longestStreak.value
          : this.longestStreak,
      lastCheckinDateKey: data.lastCheckinDateKey.present
          ? data.lastCheckinDateKey.value
          : this.lastCheckinDateKey,
      restCardMonthKey: data.restCardMonthKey.present
          ? data.restCardMonthKey.value
          : this.restCardMonthKey,
      restCardsRemaining: data.restCardsRemaining.present
          ? data.restCardsRemaining.value
          : this.restCardsRemaining,
      checkedInDatesJson: data.checkedInDatesJson.present
          ? data.checkedInDatesJson.value
          : this.checkedInDatesJson,
      restCardUsedDatesJson: data.restCardUsedDatesJson.present
          ? data.restCardUsedDatesJson.value
          : this.restCardUsedDatesJson,
      claimedMilestonesJson: data.claimedMilestonesJson.present
          ? data.claimedMilestonesJson.value
          : this.claimedMilestonesJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StreakStatesTableData(')
          ..write('profileId: $profileId, ')
          ..write('currentStreak: $currentStreak, ')
          ..write('longestStreak: $longestStreak, ')
          ..write('lastCheckinDateKey: $lastCheckinDateKey, ')
          ..write('restCardMonthKey: $restCardMonthKey, ')
          ..write('restCardsRemaining: $restCardsRemaining, ')
          ..write('checkedInDatesJson: $checkedInDatesJson, ')
          ..write('restCardUsedDatesJson: $restCardUsedDatesJson, ')
          ..write('claimedMilestonesJson: $claimedMilestonesJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    currentStreak,
    longestStreak,
    lastCheckinDateKey,
    restCardMonthKey,
    restCardsRemaining,
    checkedInDatesJson,
    restCardUsedDatesJson,
    claimedMilestonesJson,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StreakStatesTableData &&
          other.profileId == this.profileId &&
          other.currentStreak == this.currentStreak &&
          other.longestStreak == this.longestStreak &&
          other.lastCheckinDateKey == this.lastCheckinDateKey &&
          other.restCardMonthKey == this.restCardMonthKey &&
          other.restCardsRemaining == this.restCardsRemaining &&
          other.checkedInDatesJson == this.checkedInDatesJson &&
          other.restCardUsedDatesJson == this.restCardUsedDatesJson &&
          other.claimedMilestonesJson == this.claimedMilestonesJson &&
          other.updatedAt == this.updatedAt);
}

class StreakStatesTableCompanion
    extends UpdateCompanion<StreakStatesTableData> {
  final Value<String> profileId;
  final Value<int> currentStreak;
  final Value<int> longestStreak;
  final Value<String?> lastCheckinDateKey;
  final Value<String> restCardMonthKey;
  final Value<int> restCardsRemaining;
  final Value<String> checkedInDatesJson;
  final Value<String> restCardUsedDatesJson;
  final Value<String> claimedMilestonesJson;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const StreakStatesTableCompanion({
    this.profileId = const Value.absent(),
    this.currentStreak = const Value.absent(),
    this.longestStreak = const Value.absent(),
    this.lastCheckinDateKey = const Value.absent(),
    this.restCardMonthKey = const Value.absent(),
    this.restCardsRemaining = const Value.absent(),
    this.checkedInDatesJson = const Value.absent(),
    this.restCardUsedDatesJson = const Value.absent(),
    this.claimedMilestonesJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StreakStatesTableCompanion.insert({
    required String profileId,
    this.currentStreak = const Value.absent(),
    this.longestStreak = const Value.absent(),
    this.lastCheckinDateKey = const Value.absent(),
    required String restCardMonthKey,
    this.restCardsRemaining = const Value.absent(),
    this.checkedInDatesJson = const Value.absent(),
    this.restCardUsedDatesJson = const Value.absent(),
    this.claimedMilestonesJson = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       restCardMonthKey = Value(restCardMonthKey),
       updatedAt = Value(updatedAt);
  static Insertable<StreakStatesTableData> custom({
    Expression<String>? profileId,
    Expression<int>? currentStreak,
    Expression<int>? longestStreak,
    Expression<String>? lastCheckinDateKey,
    Expression<String>? restCardMonthKey,
    Expression<int>? restCardsRemaining,
    Expression<String>? checkedInDatesJson,
    Expression<String>? restCardUsedDatesJson,
    Expression<String>? claimedMilestonesJson,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (currentStreak != null) 'current_streak': currentStreak,
      if (longestStreak != null) 'longest_streak': longestStreak,
      if (lastCheckinDateKey != null)
        'last_checkin_date_key': lastCheckinDateKey,
      if (restCardMonthKey != null) 'rest_card_month_key': restCardMonthKey,
      if (restCardsRemaining != null)
        'rest_cards_remaining': restCardsRemaining,
      if (checkedInDatesJson != null)
        'checked_in_dates_json': checkedInDatesJson,
      if (restCardUsedDatesJson != null)
        'rest_card_used_dates_json': restCardUsedDatesJson,
      if (claimedMilestonesJson != null)
        'claimed_milestones_json': claimedMilestonesJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StreakStatesTableCompanion copyWith({
    Value<String>? profileId,
    Value<int>? currentStreak,
    Value<int>? longestStreak,
    Value<String?>? lastCheckinDateKey,
    Value<String>? restCardMonthKey,
    Value<int>? restCardsRemaining,
    Value<String>? checkedInDatesJson,
    Value<String>? restCardUsedDatesJson,
    Value<String>? claimedMilestonesJson,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return StreakStatesTableCompanion(
      profileId: profileId ?? this.profileId,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      lastCheckinDateKey: lastCheckinDateKey ?? this.lastCheckinDateKey,
      restCardMonthKey: restCardMonthKey ?? this.restCardMonthKey,
      restCardsRemaining: restCardsRemaining ?? this.restCardsRemaining,
      checkedInDatesJson: checkedInDatesJson ?? this.checkedInDatesJson,
      restCardUsedDatesJson:
          restCardUsedDatesJson ?? this.restCardUsedDatesJson,
      claimedMilestonesJson:
          claimedMilestonesJson ?? this.claimedMilestonesJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (currentStreak.present) {
      map['current_streak'] = Variable<int>(currentStreak.value);
    }
    if (longestStreak.present) {
      map['longest_streak'] = Variable<int>(longestStreak.value);
    }
    if (lastCheckinDateKey.present) {
      map['last_checkin_date_key'] = Variable<String>(lastCheckinDateKey.value);
    }
    if (restCardMonthKey.present) {
      map['rest_card_month_key'] = Variable<String>(restCardMonthKey.value);
    }
    if (restCardsRemaining.present) {
      map['rest_cards_remaining'] = Variable<int>(restCardsRemaining.value);
    }
    if (checkedInDatesJson.present) {
      map['checked_in_dates_json'] = Variable<String>(checkedInDatesJson.value);
    }
    if (restCardUsedDatesJson.present) {
      map['rest_card_used_dates_json'] = Variable<String>(
        restCardUsedDatesJson.value,
      );
    }
    if (claimedMilestonesJson.present) {
      map['claimed_milestones_json'] = Variable<String>(
        claimedMilestonesJson.value,
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StreakStatesTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('currentStreak: $currentStreak, ')
          ..write('longestStreak: $longestStreak, ')
          ..write('lastCheckinDateKey: $lastCheckinDateKey, ')
          ..write('restCardMonthKey: $restCardMonthKey, ')
          ..write('restCardsRemaining: $restCardsRemaining, ')
          ..write('checkedInDatesJson: $checkedInDatesJson, ')
          ..write('restCardUsedDatesJson: $restCardUsedDatesJson, ')
          ..write('claimedMilestonesJson: $claimedMilestonesJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShopWeeklyPurchasesTableTable extends ShopWeeklyPurchasesTable
    with
        TableInfo<
          $ShopWeeklyPurchasesTableTable,
          ShopWeeklyPurchasesTableData
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShopWeeklyPurchasesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weekKeyMeta = const VerificationMeta(
    'weekKey',
  );
  @override
  late final GeneratedColumn<String> weekKey = GeneratedColumn<String>(
    'week_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shopItemIdMeta = const VerificationMeta(
    'shopItemId',
  );
  @override
  late final GeneratedColumn<String> shopItemId = GeneratedColumn<String>(
    'shop_item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _purchasedCountMeta = const VerificationMeta(
    'purchasedCount',
  );
  @override
  late final GeneratedColumn<int> purchasedCount = GeneratedColumn<int>(
    'purchased_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    weekKey,
    shopItemId,
    purchasedCount,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shop_weekly_purchases';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShopWeeklyPurchasesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('week_key')) {
      context.handle(
        _weekKeyMeta,
        weekKey.isAcceptableOrUnknown(data['week_key']!, _weekKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_weekKeyMeta);
    }
    if (data.containsKey('shop_item_id')) {
      context.handle(
        _shopItemIdMeta,
        shopItemId.isAcceptableOrUnknown(
          data['shop_item_id']!,
          _shopItemIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_shopItemIdMeta);
    }
    if (data.containsKey('purchased_count')) {
      context.handle(
        _purchasedCountMeta,
        purchasedCount.isAcceptableOrUnknown(
          data['purchased_count']!,
          _purchasedCountMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, weekKey, shopItemId};
  @override
  ShopWeeklyPurchasesTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShopWeeklyPurchasesTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      weekKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}week_key'],
      )!,
      shopItemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shop_item_id'],
      )!,
      purchasedCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}purchased_count'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ShopWeeklyPurchasesTableTable createAlias(String alias) {
    return $ShopWeeklyPurchasesTableTable(attachedDatabase, alias);
  }
}

class ShopWeeklyPurchasesTableData extends DataClass
    implements Insertable<ShopWeeklyPurchasesTableData> {
  final String profileId;
  final String weekKey;
  final String shopItemId;
  final int purchasedCount;
  final int updatedAt;
  const ShopWeeklyPurchasesTableData({
    required this.profileId,
    required this.weekKey,
    required this.shopItemId,
    required this.purchasedCount,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['week_key'] = Variable<String>(weekKey);
    map['shop_item_id'] = Variable<String>(shopItemId);
    map['purchased_count'] = Variable<int>(purchasedCount);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ShopWeeklyPurchasesTableCompanion toCompanion(bool nullToAbsent) {
    return ShopWeeklyPurchasesTableCompanion(
      profileId: Value(profileId),
      weekKey: Value(weekKey),
      shopItemId: Value(shopItemId),
      purchasedCount: Value(purchasedCount),
      updatedAt: Value(updatedAt),
    );
  }

  factory ShopWeeklyPurchasesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShopWeeklyPurchasesTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      weekKey: serializer.fromJson<String>(json['weekKey']),
      shopItemId: serializer.fromJson<String>(json['shopItemId']),
      purchasedCount: serializer.fromJson<int>(json['purchasedCount']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'weekKey': serializer.toJson<String>(weekKey),
      'shopItemId': serializer.toJson<String>(shopItemId),
      'purchasedCount': serializer.toJson<int>(purchasedCount),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ShopWeeklyPurchasesTableData copyWith({
    String? profileId,
    String? weekKey,
    String? shopItemId,
    int? purchasedCount,
    int? updatedAt,
  }) => ShopWeeklyPurchasesTableData(
    profileId: profileId ?? this.profileId,
    weekKey: weekKey ?? this.weekKey,
    shopItemId: shopItemId ?? this.shopItemId,
    purchasedCount: purchasedCount ?? this.purchasedCount,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ShopWeeklyPurchasesTableData copyWithCompanion(
    ShopWeeklyPurchasesTableCompanion data,
  ) {
    return ShopWeeklyPurchasesTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      weekKey: data.weekKey.present ? data.weekKey.value : this.weekKey,
      shopItemId: data.shopItemId.present
          ? data.shopItemId.value
          : this.shopItemId,
      purchasedCount: data.purchasedCount.present
          ? data.purchasedCount.value
          : this.purchasedCount,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShopWeeklyPurchasesTableData(')
          ..write('profileId: $profileId, ')
          ..write('weekKey: $weekKey, ')
          ..write('shopItemId: $shopItemId, ')
          ..write('purchasedCount: $purchasedCount, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(profileId, weekKey, shopItemId, purchasedCount, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShopWeeklyPurchasesTableData &&
          other.profileId == this.profileId &&
          other.weekKey == this.weekKey &&
          other.shopItemId == this.shopItemId &&
          other.purchasedCount == this.purchasedCount &&
          other.updatedAt == this.updatedAt);
}

class ShopWeeklyPurchasesTableCompanion
    extends UpdateCompanion<ShopWeeklyPurchasesTableData> {
  final Value<String> profileId;
  final Value<String> weekKey;
  final Value<String> shopItemId;
  final Value<int> purchasedCount;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ShopWeeklyPurchasesTableCompanion({
    this.profileId = const Value.absent(),
    this.weekKey = const Value.absent(),
    this.shopItemId = const Value.absent(),
    this.purchasedCount = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShopWeeklyPurchasesTableCompanion.insert({
    required String profileId,
    required String weekKey,
    required String shopItemId,
    this.purchasedCount = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       weekKey = Value(weekKey),
       shopItemId = Value(shopItemId),
       updatedAt = Value(updatedAt);
  static Insertable<ShopWeeklyPurchasesTableData> custom({
    Expression<String>? profileId,
    Expression<String>? weekKey,
    Expression<String>? shopItemId,
    Expression<int>? purchasedCount,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (weekKey != null) 'week_key': weekKey,
      if (shopItemId != null) 'shop_item_id': shopItemId,
      if (purchasedCount != null) 'purchased_count': purchasedCount,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShopWeeklyPurchasesTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? weekKey,
    Value<String>? shopItemId,
    Value<int>? purchasedCount,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ShopWeeklyPurchasesTableCompanion(
      profileId: profileId ?? this.profileId,
      weekKey: weekKey ?? this.weekKey,
      shopItemId: shopItemId ?? this.shopItemId,
      purchasedCount: purchasedCount ?? this.purchasedCount,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (weekKey.present) {
      map['week_key'] = Variable<String>(weekKey.value);
    }
    if (shopItemId.present) {
      map['shop_item_id'] = Variable<String>(shopItemId.value);
    }
    if (purchasedCount.present) {
      map['purchased_count'] = Variable<int>(purchasedCount.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShopWeeklyPurchasesTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('weekKey: $weekKey, ')
          ..write('shopItemId: $shopItemId, ')
          ..write('purchasedCount: $purchasedCount, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DailyPacingStatesTableTable extends DailyPacingStatesTable
    with TableInfo<$DailyPacingStatesTableTable, DailyPacingStatesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyPacingStatesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accumulatedSecMeta = const VerificationMeta(
    'accumulatedSec',
  );
  @override
  late final GeneratedColumn<int> accumulatedSec = GeneratedColumn<int>(
    'accumulated_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _continuousSecMeta = const VerificationMeta(
    'continuousSec',
  );
  @override
  late final GeneratedColumn<int> continuousSec = GeneratedColumn<int>(
    'continuous_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _extraGrantedMinutesMeta =
      const VerificationMeta('extraGrantedMinutes');
  @override
  late final GeneratedColumn<int> extraGrantedMinutes = GeneratedColumn<int>(
    'extra_granted_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _eyeRestBreaksTakenMeta =
      const VerificationMeta('eyeRestBreaksTaken');
  @override
  late final GeneratedColumn<int> eyeRestBreaksTaken = GeneratedColumn<int>(
    'eye_rest_breaks_taken',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    dateKey,
    accumulatedSec,
    continuousSec,
    extraGrantedMinutes,
    eyeRestBreaksTaken,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_pacing_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyPacingStatesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('accumulated_sec')) {
      context.handle(
        _accumulatedSecMeta,
        accumulatedSec.isAcceptableOrUnknown(
          data['accumulated_sec']!,
          _accumulatedSecMeta,
        ),
      );
    }
    if (data.containsKey('continuous_sec')) {
      context.handle(
        _continuousSecMeta,
        continuousSec.isAcceptableOrUnknown(
          data['continuous_sec']!,
          _continuousSecMeta,
        ),
      );
    }
    if (data.containsKey('extra_granted_minutes')) {
      context.handle(
        _extraGrantedMinutesMeta,
        extraGrantedMinutes.isAcceptableOrUnknown(
          data['extra_granted_minutes']!,
          _extraGrantedMinutesMeta,
        ),
      );
    }
    if (data.containsKey('eye_rest_breaks_taken')) {
      context.handle(
        _eyeRestBreaksTakenMeta,
        eyeRestBreaksTaken.isAcceptableOrUnknown(
          data['eye_rest_breaks_taken']!,
          _eyeRestBreaksTakenMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, dateKey};
  @override
  DailyPacingStatesTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyPacingStatesTableData(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      accumulatedSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}accumulated_sec'],
      )!,
      continuousSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}continuous_sec'],
      )!,
      extraGrantedMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}extra_granted_minutes'],
      )!,
      eyeRestBreaksTaken: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}eye_rest_breaks_taken'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DailyPacingStatesTableTable createAlias(String alias) {
    return $DailyPacingStatesTableTable(attachedDatabase, alias);
  }
}

class DailyPacingStatesTableData extends DataClass
    implements Insertable<DailyPacingStatesTableData> {
  final String profileId;
  final String dateKey;
  final int accumulatedSec;
  final int continuousSec;
  final int extraGrantedMinutes;
  final int eyeRestBreaksTaken;
  final int updatedAt;
  const DailyPacingStatesTableData({
    required this.profileId,
    required this.dateKey,
    required this.accumulatedSec,
    required this.continuousSec,
    required this.extraGrantedMinutes,
    required this.eyeRestBreaksTaken,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['date_key'] = Variable<String>(dateKey);
    map['accumulated_sec'] = Variable<int>(accumulatedSec);
    map['continuous_sec'] = Variable<int>(continuousSec);
    map['extra_granted_minutes'] = Variable<int>(extraGrantedMinutes);
    map['eye_rest_breaks_taken'] = Variable<int>(eyeRestBreaksTaken);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  DailyPacingStatesTableCompanion toCompanion(bool nullToAbsent) {
    return DailyPacingStatesTableCompanion(
      profileId: Value(profileId),
      dateKey: Value(dateKey),
      accumulatedSec: Value(accumulatedSec),
      continuousSec: Value(continuousSec),
      extraGrantedMinutes: Value(extraGrantedMinutes),
      eyeRestBreaksTaken: Value(eyeRestBreaksTaken),
      updatedAt: Value(updatedAt),
    );
  }

  factory DailyPacingStatesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyPacingStatesTableData(
      profileId: serializer.fromJson<String>(json['profileId']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      accumulatedSec: serializer.fromJson<int>(json['accumulatedSec']),
      continuousSec: serializer.fromJson<int>(json['continuousSec']),
      extraGrantedMinutes: serializer.fromJson<int>(
        json['extraGrantedMinutes'],
      ),
      eyeRestBreaksTaken: serializer.fromJson<int>(json['eyeRestBreaksTaken']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'dateKey': serializer.toJson<String>(dateKey),
      'accumulatedSec': serializer.toJson<int>(accumulatedSec),
      'continuousSec': serializer.toJson<int>(continuousSec),
      'extraGrantedMinutes': serializer.toJson<int>(extraGrantedMinutes),
      'eyeRestBreaksTaken': serializer.toJson<int>(eyeRestBreaksTaken),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  DailyPacingStatesTableData copyWith({
    String? profileId,
    String? dateKey,
    int? accumulatedSec,
    int? continuousSec,
    int? extraGrantedMinutes,
    int? eyeRestBreaksTaken,
    int? updatedAt,
  }) => DailyPacingStatesTableData(
    profileId: profileId ?? this.profileId,
    dateKey: dateKey ?? this.dateKey,
    accumulatedSec: accumulatedSec ?? this.accumulatedSec,
    continuousSec: continuousSec ?? this.continuousSec,
    extraGrantedMinutes: extraGrantedMinutes ?? this.extraGrantedMinutes,
    eyeRestBreaksTaken: eyeRestBreaksTaken ?? this.eyeRestBreaksTaken,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DailyPacingStatesTableData copyWithCompanion(
    DailyPacingStatesTableCompanion data,
  ) {
    return DailyPacingStatesTableData(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      accumulatedSec: data.accumulatedSec.present
          ? data.accumulatedSec.value
          : this.accumulatedSec,
      continuousSec: data.continuousSec.present
          ? data.continuousSec.value
          : this.continuousSec,
      extraGrantedMinutes: data.extraGrantedMinutes.present
          ? data.extraGrantedMinutes.value
          : this.extraGrantedMinutes,
      eyeRestBreaksTaken: data.eyeRestBreaksTaken.present
          ? data.eyeRestBreaksTaken.value
          : this.eyeRestBreaksTaken,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyPacingStatesTableData(')
          ..write('profileId: $profileId, ')
          ..write('dateKey: $dateKey, ')
          ..write('accumulatedSec: $accumulatedSec, ')
          ..write('continuousSec: $continuousSec, ')
          ..write('extraGrantedMinutes: $extraGrantedMinutes, ')
          ..write('eyeRestBreaksTaken: $eyeRestBreaksTaken, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    dateKey,
    accumulatedSec,
    continuousSec,
    extraGrantedMinutes,
    eyeRestBreaksTaken,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyPacingStatesTableData &&
          other.profileId == this.profileId &&
          other.dateKey == this.dateKey &&
          other.accumulatedSec == this.accumulatedSec &&
          other.continuousSec == this.continuousSec &&
          other.extraGrantedMinutes == this.extraGrantedMinutes &&
          other.eyeRestBreaksTaken == this.eyeRestBreaksTaken &&
          other.updatedAt == this.updatedAt);
}

class DailyPacingStatesTableCompanion
    extends UpdateCompanion<DailyPacingStatesTableData> {
  final Value<String> profileId;
  final Value<String> dateKey;
  final Value<int> accumulatedSec;
  final Value<int> continuousSec;
  final Value<int> extraGrantedMinutes;
  final Value<int> eyeRestBreaksTaken;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const DailyPacingStatesTableCompanion({
    this.profileId = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.accumulatedSec = const Value.absent(),
    this.continuousSec = const Value.absent(),
    this.extraGrantedMinutes = const Value.absent(),
    this.eyeRestBreaksTaken = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DailyPacingStatesTableCompanion.insert({
    required String profileId,
    required String dateKey,
    this.accumulatedSec = const Value.absent(),
    this.continuousSec = const Value.absent(),
    this.extraGrantedMinutes = const Value.absent(),
    this.eyeRestBreaksTaken = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       dateKey = Value(dateKey),
       updatedAt = Value(updatedAt);
  static Insertable<DailyPacingStatesTableData> custom({
    Expression<String>? profileId,
    Expression<String>? dateKey,
    Expression<int>? accumulatedSec,
    Expression<int>? continuousSec,
    Expression<int>? extraGrantedMinutes,
    Expression<int>? eyeRestBreaksTaken,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (dateKey != null) 'date_key': dateKey,
      if (accumulatedSec != null) 'accumulated_sec': accumulatedSec,
      if (continuousSec != null) 'continuous_sec': continuousSec,
      if (extraGrantedMinutes != null)
        'extra_granted_minutes': extraGrantedMinutes,
      if (eyeRestBreaksTaken != null)
        'eye_rest_breaks_taken': eyeRestBreaksTaken,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DailyPacingStatesTableCompanion copyWith({
    Value<String>? profileId,
    Value<String>? dateKey,
    Value<int>? accumulatedSec,
    Value<int>? continuousSec,
    Value<int>? extraGrantedMinutes,
    Value<int>? eyeRestBreaksTaken,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return DailyPacingStatesTableCompanion(
      profileId: profileId ?? this.profileId,
      dateKey: dateKey ?? this.dateKey,
      accumulatedSec: accumulatedSec ?? this.accumulatedSec,
      continuousSec: continuousSec ?? this.continuousSec,
      extraGrantedMinutes: extraGrantedMinutes ?? this.extraGrantedMinutes,
      eyeRestBreaksTaken: eyeRestBreaksTaken ?? this.eyeRestBreaksTaken,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (accumulatedSec.present) {
      map['accumulated_sec'] = Variable<int>(accumulatedSec.value);
    }
    if (continuousSec.present) {
      map['continuous_sec'] = Variable<int>(continuousSec.value);
    }
    if (extraGrantedMinutes.present) {
      map['extra_granted_minutes'] = Variable<int>(extraGrantedMinutes.value);
    }
    if (eyeRestBreaksTaken.present) {
      map['eye_rest_breaks_taken'] = Variable<int>(eyeRestBreaksTaken.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyPacingStatesTableCompanion(')
          ..write('profileId: $profileId, ')
          ..write('dateKey: $dateKey, ')
          ..write('accumulatedSec: $accumulatedSec, ')
          ..write('continuousSec: $continuousSec, ')
          ..write('extraGrantedMinutes: $extraGrantedMinutes, ')
          ..write('eyeRestBreaksTaken: $eyeRestBreaksTaken, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ChildProfilesTableTable childProfilesTable =
      $ChildProfilesTableTable(this);
  late final $InstalledPacksTableTable installedPacksTable =
      $InstalledPacksTableTable(this);
  late final $KpMasteryTableTable kpMasteryTable = $KpMasteryTableTable(this);
  late final $DungeonProgressTableTable dungeonProgressTable =
      $DungeonProgressTableTable(this);
  late final $CompanionStatesTableTable companionStatesTable =
      $CompanionStatesTableTable(this);
  late final $InventoryItemsTableTable inventoryItemsTable =
      $InventoryItemsTableTable(this);
  late final $StoryProgressTableTable storyProgressTable =
      $StoryProgressTableTable(this);
  late final $SessionLogsTableTable sessionLogsTable = $SessionLogsTableTable(
    this,
  );
  late final $MistakeRecordsTableTable mistakeRecordsTable =
      $MistakeRecordsTableTable(this);
  late final $DailyQuestsTableTable dailyQuestsTable = $DailyQuestsTableTable(
    this,
  );
  late final $ParentSettingsTableTable parentSettingsTable =
      $ParentSettingsTableTable(this);
  late final $StreakStatesTableTable streakStatesTable =
      $StreakStatesTableTable(this);
  late final $ShopWeeklyPurchasesTableTable shopWeeklyPurchasesTable =
      $ShopWeeklyPurchasesTableTable(this);
  late final $DailyPacingStatesTableTable dailyPacingStatesTable =
      $DailyPacingStatesTableTable(this);
  late final Index idxSessionLogsProfileTime = Index(
    'idx_session_logs_profile_time',
    'CREATE INDEX idx_session_logs_profile_time ON session_logs (profile_id, created_at)',
  );
  late final Index idxMistakeRecordsProfileReview = Index(
    'idx_mistake_records_profile_review',
    'CREATE INDEX idx_mistake_records_profile_review ON mistake_records (profile_id, next_review_at)',
  );
  late final Index idxDailyQuestsProfileDate = Index(
    'idx_daily_quests_profile_date',
    'CREATE INDEX idx_daily_quests_profile_date ON daily_quests (profile_id, date_key)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    childProfilesTable,
    installedPacksTable,
    kpMasteryTable,
    dungeonProgressTable,
    companionStatesTable,
    inventoryItemsTable,
    storyProgressTable,
    sessionLogsTable,
    mistakeRecordsTable,
    dailyQuestsTable,
    parentSettingsTable,
    streakStatesTable,
    shopWeeklyPurchasesTable,
    dailyPacingStatesTable,
    idxSessionLogsProfileTime,
    idxMistakeRecordsProfileReview,
    idxDailyQuestsProfileDate,
  ];
}

typedef $$ChildProfilesTableTableCreateCompanionBuilder =
    ChildProfilesTableCompanion Function({
      required String id,
      required String nickname,
      required String avatarId,
      required int grade,
      required String semester,
      Value<int> level,
      Value<int> xp,
      Value<int> stardust,
      required String activeCompanionId,
      Value<bool> onboardingCompleted,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ChildProfilesTableTableUpdateCompanionBuilder =
    ChildProfilesTableCompanion Function({
      Value<String> id,
      Value<String> nickname,
      Value<String> avatarId,
      Value<int> grade,
      Value<String> semester,
      Value<int> level,
      Value<int> xp,
      Value<int> stardust,
      Value<String> activeCompanionId,
      Value<bool> onboardingCompleted,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ChildProfilesTableTableFilterComposer
    extends Composer<_$AppDatabase, $ChildProfilesTableTable> {
  $$ChildProfilesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarId => $composableBuilder(
    column: $table.avatarId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get semester => $composableBuilder(
    column: $table.semester,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get xp => $composableBuilder(
    column: $table.xp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get stardust => $composableBuilder(
    column: $table.stardust,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeCompanionId => $composableBuilder(
    column: $table.activeCompanionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChildProfilesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $ChildProfilesTableTable> {
  $$ChildProfilesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarId => $composableBuilder(
    column: $table.avatarId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get semester => $composableBuilder(
    column: $table.semester,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get xp => $composableBuilder(
    column: $table.xp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get stardust => $composableBuilder(
    column: $table.stardust,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeCompanionId => $composableBuilder(
    column: $table.activeCompanionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChildProfilesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChildProfilesTableTable> {
  $$ChildProfilesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nickname =>
      $composableBuilder(column: $table.nickname, builder: (column) => column);

  GeneratedColumn<String> get avatarId =>
      $composableBuilder(column: $table.avatarId, builder: (column) => column);

  GeneratedColumn<int> get grade =>
      $composableBuilder(column: $table.grade, builder: (column) => column);

  GeneratedColumn<String> get semester =>
      $composableBuilder(column: $table.semester, builder: (column) => column);

  GeneratedColumn<int> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<int> get xp =>
      $composableBuilder(column: $table.xp, builder: (column) => column);

  GeneratedColumn<int> get stardust =>
      $composableBuilder(column: $table.stardust, builder: (column) => column);

  GeneratedColumn<String> get activeCompanionId => $composableBuilder(
    column: $table.activeCompanionId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ChildProfilesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChildProfilesTableTable,
          ChildProfilesTableData,
          $$ChildProfilesTableTableFilterComposer,
          $$ChildProfilesTableTableOrderingComposer,
          $$ChildProfilesTableTableAnnotationComposer,
          $$ChildProfilesTableTableCreateCompanionBuilder,
          $$ChildProfilesTableTableUpdateCompanionBuilder,
          (
            ChildProfilesTableData,
            BaseReferences<
              _$AppDatabase,
              $ChildProfilesTableTable,
              ChildProfilesTableData
            >,
          ),
          ChildProfilesTableData,
          PrefetchHooks Function()
        > {
  $$ChildProfilesTableTableTableManager(
    _$AppDatabase db,
    $ChildProfilesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChildProfilesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChildProfilesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChildProfilesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nickname = const Value.absent(),
                Value<String> avatarId = const Value.absent(),
                Value<int> grade = const Value.absent(),
                Value<String> semester = const Value.absent(),
                Value<int> level = const Value.absent(),
                Value<int> xp = const Value.absent(),
                Value<int> stardust = const Value.absent(),
                Value<String> activeCompanionId = const Value.absent(),
                Value<bool> onboardingCompleted = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChildProfilesTableCompanion(
                id: id,
                nickname: nickname,
                avatarId: avatarId,
                grade: grade,
                semester: semester,
                level: level,
                xp: xp,
                stardust: stardust,
                activeCompanionId: activeCompanionId,
                onboardingCompleted: onboardingCompleted,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nickname,
                required String avatarId,
                required int grade,
                required String semester,
                Value<int> level = const Value.absent(),
                Value<int> xp = const Value.absent(),
                Value<int> stardust = const Value.absent(),
                required String activeCompanionId,
                Value<bool> onboardingCompleted = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ChildProfilesTableCompanion.insert(
                id: id,
                nickname: nickname,
                avatarId: avatarId,
                grade: grade,
                semester: semester,
                level: level,
                xp: xp,
                stardust: stardust,
                activeCompanionId: activeCompanionId,
                onboardingCompleted: onboardingCompleted,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChildProfilesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChildProfilesTableTable,
      ChildProfilesTableData,
      $$ChildProfilesTableTableFilterComposer,
      $$ChildProfilesTableTableOrderingComposer,
      $$ChildProfilesTableTableAnnotationComposer,
      $$ChildProfilesTableTableCreateCompanionBuilder,
      $$ChildProfilesTableTableUpdateCompanionBuilder,
      (
        ChildProfilesTableData,
        BaseReferences<
          _$AppDatabase,
          $ChildProfilesTableTable,
          ChildProfilesTableData
        >,
      ),
      ChildProfilesTableData,
      PrefetchHooks Function()
    >;
typedef $$InstalledPacksTableTableCreateCompanionBuilder =
    InstalledPacksTableCompanion Function({
      required String packId,
      required String version,
      required int editionYear,
      required String source,
      required String checksum,
      required int installedAt,
      Value<int> rowid,
    });
typedef $$InstalledPacksTableTableUpdateCompanionBuilder =
    InstalledPacksTableCompanion Function({
      Value<String> packId,
      Value<String> version,
      Value<int> editionYear,
      Value<String> source,
      Value<String> checksum,
      Value<int> installedAt,
      Value<int> rowid,
    });

class $$InstalledPacksTableTableFilterComposer
    extends Composer<_$AppDatabase, $InstalledPacksTableTable> {
  $$InstalledPacksTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get packId => $composableBuilder(
    column: $table.packId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get editionYear => $composableBuilder(
    column: $table.editionYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InstalledPacksTableTableOrderingComposer
    extends Composer<_$AppDatabase, $InstalledPacksTableTable> {
  $$InstalledPacksTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get packId => $composableBuilder(
    column: $table.packId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get editionYear => $composableBuilder(
    column: $table.editionYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InstalledPacksTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $InstalledPacksTableTable> {
  $$InstalledPacksTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get packId =>
      $composableBuilder(column: $table.packId, builder: (column) => column);

  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get editionYear => $composableBuilder(
    column: $table.editionYear,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumn<int> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => column,
  );
}

class $$InstalledPacksTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InstalledPacksTableTable,
          InstalledPacksTableData,
          $$InstalledPacksTableTableFilterComposer,
          $$InstalledPacksTableTableOrderingComposer,
          $$InstalledPacksTableTableAnnotationComposer,
          $$InstalledPacksTableTableCreateCompanionBuilder,
          $$InstalledPacksTableTableUpdateCompanionBuilder,
          (
            InstalledPacksTableData,
            BaseReferences<
              _$AppDatabase,
              $InstalledPacksTableTable,
              InstalledPacksTableData
            >,
          ),
          InstalledPacksTableData,
          PrefetchHooks Function()
        > {
  $$InstalledPacksTableTableTableManager(
    _$AppDatabase db,
    $InstalledPacksTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InstalledPacksTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InstalledPacksTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$InstalledPacksTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> packId = const Value.absent(),
                Value<String> version = const Value.absent(),
                Value<int> editionYear = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> checksum = const Value.absent(),
                Value<int> installedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InstalledPacksTableCompanion(
                packId: packId,
                version: version,
                editionYear: editionYear,
                source: source,
                checksum: checksum,
                installedAt: installedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String packId,
                required String version,
                required int editionYear,
                required String source,
                required String checksum,
                required int installedAt,
                Value<int> rowid = const Value.absent(),
              }) => InstalledPacksTableCompanion.insert(
                packId: packId,
                version: version,
                editionYear: editionYear,
                source: source,
                checksum: checksum,
                installedAt: installedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InstalledPacksTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InstalledPacksTableTable,
      InstalledPacksTableData,
      $$InstalledPacksTableTableFilterComposer,
      $$InstalledPacksTableTableOrderingComposer,
      $$InstalledPacksTableTableAnnotationComposer,
      $$InstalledPacksTableTableCreateCompanionBuilder,
      $$InstalledPacksTableTableUpdateCompanionBuilder,
      (
        InstalledPacksTableData,
        BaseReferences<
          _$AppDatabase,
          $InstalledPacksTableTable,
          InstalledPacksTableData
        >,
      ),
      InstalledPacksTableData,
      PrefetchHooks Function()
    >;
typedef $$KpMasteryTableTableCreateCompanionBuilder =
    KpMasteryTableCompanion Function({
      required String profileId,
      required String kpId,
      Value<double> masteryScore,
      Value<int> attempts,
      Value<int> correctCount,
      required int lastPracticedAt,
      Value<int> rowid,
    });
typedef $$KpMasteryTableTableUpdateCompanionBuilder =
    KpMasteryTableCompanion Function({
      Value<String> profileId,
      Value<String> kpId,
      Value<double> masteryScore,
      Value<int> attempts,
      Value<int> correctCount,
      Value<int> lastPracticedAt,
      Value<int> rowid,
    });

class $$KpMasteryTableTableFilterComposer
    extends Composer<_$AppDatabase, $KpMasteryTableTable> {
  $$KpMasteryTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kpId => $composableBuilder(
    column: $table.kpId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get masteryScore => $composableBuilder(
    column: $table.masteryScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get correctCount => $composableBuilder(
    column: $table.correctCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPracticedAt => $composableBuilder(
    column: $table.lastPracticedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KpMasteryTableTableOrderingComposer
    extends Composer<_$AppDatabase, $KpMasteryTableTable> {
  $$KpMasteryTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kpId => $composableBuilder(
    column: $table.kpId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get masteryScore => $composableBuilder(
    column: $table.masteryScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get correctCount => $composableBuilder(
    column: $table.correctCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPracticedAt => $composableBuilder(
    column: $table.lastPracticedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KpMasteryTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $KpMasteryTableTable> {
  $$KpMasteryTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get kpId =>
      $composableBuilder(column: $table.kpId, builder: (column) => column);

  GeneratedColumn<double> get masteryScore => $composableBuilder(
    column: $table.masteryScore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get correctCount => $composableBuilder(
    column: $table.correctCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastPracticedAt => $composableBuilder(
    column: $table.lastPracticedAt,
    builder: (column) => column,
  );
}

class $$KpMasteryTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KpMasteryTableTable,
          KpMasteryTableData,
          $$KpMasteryTableTableFilterComposer,
          $$KpMasteryTableTableOrderingComposer,
          $$KpMasteryTableTableAnnotationComposer,
          $$KpMasteryTableTableCreateCompanionBuilder,
          $$KpMasteryTableTableUpdateCompanionBuilder,
          (
            KpMasteryTableData,
            BaseReferences<
              _$AppDatabase,
              $KpMasteryTableTable,
              KpMasteryTableData
            >,
          ),
          KpMasteryTableData,
          PrefetchHooks Function()
        > {
  $$KpMasteryTableTableTableManager(
    _$AppDatabase db,
    $KpMasteryTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KpMasteryTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KpMasteryTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KpMasteryTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> kpId = const Value.absent(),
                Value<double> masteryScore = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> correctCount = const Value.absent(),
                Value<int> lastPracticedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KpMasteryTableCompanion(
                profileId: profileId,
                kpId: kpId,
                masteryScore: masteryScore,
                attempts: attempts,
                correctCount: correctCount,
                lastPracticedAt: lastPracticedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String kpId,
                Value<double> masteryScore = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> correctCount = const Value.absent(),
                required int lastPracticedAt,
                Value<int> rowid = const Value.absent(),
              }) => KpMasteryTableCompanion.insert(
                profileId: profileId,
                kpId: kpId,
                masteryScore: masteryScore,
                attempts: attempts,
                correctCount: correctCount,
                lastPracticedAt: lastPracticedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KpMasteryTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KpMasteryTableTable,
      KpMasteryTableData,
      $$KpMasteryTableTableFilterComposer,
      $$KpMasteryTableTableOrderingComposer,
      $$KpMasteryTableTableAnnotationComposer,
      $$KpMasteryTableTableCreateCompanionBuilder,
      $$KpMasteryTableTableUpdateCompanionBuilder,
      (
        KpMasteryTableData,
        BaseReferences<_$AppDatabase, $KpMasteryTableTable, KpMasteryTableData>,
      ),
      KpMasteryTableData,
      PrefetchHooks Function()
    >;
typedef $$DungeonProgressTableTableCreateCompanionBuilder =
    DungeonProgressTableCompanion Function({
      required String profileId,
      required String dungeonId,
      Value<int> bestStars,
      Value<int> clearCount,
      Value<bool> unlocked,
      Value<int?> lastClearedAt,
      Value<int> rowid,
    });
typedef $$DungeonProgressTableTableUpdateCompanionBuilder =
    DungeonProgressTableCompanion Function({
      Value<String> profileId,
      Value<String> dungeonId,
      Value<int> bestStars,
      Value<int> clearCount,
      Value<bool> unlocked,
      Value<int?> lastClearedAt,
      Value<int> rowid,
    });

class $$DungeonProgressTableTableFilterComposer
    extends Composer<_$AppDatabase, $DungeonProgressTableTable> {
  $$DungeonProgressTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dungeonId => $composableBuilder(
    column: $table.dungeonId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bestStars => $composableBuilder(
    column: $table.bestStars,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get clearCount => $composableBuilder(
    column: $table.clearCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get unlocked => $composableBuilder(
    column: $table.unlocked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastClearedAt => $composableBuilder(
    column: $table.lastClearedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DungeonProgressTableTableOrderingComposer
    extends Composer<_$AppDatabase, $DungeonProgressTableTable> {
  $$DungeonProgressTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dungeonId => $composableBuilder(
    column: $table.dungeonId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bestStars => $composableBuilder(
    column: $table.bestStars,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get clearCount => $composableBuilder(
    column: $table.clearCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get unlocked => $composableBuilder(
    column: $table.unlocked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastClearedAt => $composableBuilder(
    column: $table.lastClearedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DungeonProgressTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $DungeonProgressTableTable> {
  $$DungeonProgressTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get dungeonId =>
      $composableBuilder(column: $table.dungeonId, builder: (column) => column);

  GeneratedColumn<int> get bestStars =>
      $composableBuilder(column: $table.bestStars, builder: (column) => column);

  GeneratedColumn<int> get clearCount => $composableBuilder(
    column: $table.clearCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get unlocked =>
      $composableBuilder(column: $table.unlocked, builder: (column) => column);

  GeneratedColumn<int> get lastClearedAt => $composableBuilder(
    column: $table.lastClearedAt,
    builder: (column) => column,
  );
}

class $$DungeonProgressTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DungeonProgressTableTable,
          DungeonProgressTableData,
          $$DungeonProgressTableTableFilterComposer,
          $$DungeonProgressTableTableOrderingComposer,
          $$DungeonProgressTableTableAnnotationComposer,
          $$DungeonProgressTableTableCreateCompanionBuilder,
          $$DungeonProgressTableTableUpdateCompanionBuilder,
          (
            DungeonProgressTableData,
            BaseReferences<
              _$AppDatabase,
              $DungeonProgressTableTable,
              DungeonProgressTableData
            >,
          ),
          DungeonProgressTableData,
          PrefetchHooks Function()
        > {
  $$DungeonProgressTableTableTableManager(
    _$AppDatabase db,
    $DungeonProgressTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DungeonProgressTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DungeonProgressTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DungeonProgressTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> dungeonId = const Value.absent(),
                Value<int> bestStars = const Value.absent(),
                Value<int> clearCount = const Value.absent(),
                Value<bool> unlocked = const Value.absent(),
                Value<int?> lastClearedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DungeonProgressTableCompanion(
                profileId: profileId,
                dungeonId: dungeonId,
                bestStars: bestStars,
                clearCount: clearCount,
                unlocked: unlocked,
                lastClearedAt: lastClearedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String dungeonId,
                Value<int> bestStars = const Value.absent(),
                Value<int> clearCount = const Value.absent(),
                Value<bool> unlocked = const Value.absent(),
                Value<int?> lastClearedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DungeonProgressTableCompanion.insert(
                profileId: profileId,
                dungeonId: dungeonId,
                bestStars: bestStars,
                clearCount: clearCount,
                unlocked: unlocked,
                lastClearedAt: lastClearedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DungeonProgressTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DungeonProgressTableTable,
      DungeonProgressTableData,
      $$DungeonProgressTableTableFilterComposer,
      $$DungeonProgressTableTableOrderingComposer,
      $$DungeonProgressTableTableAnnotationComposer,
      $$DungeonProgressTableTableCreateCompanionBuilder,
      $$DungeonProgressTableTableUpdateCompanionBuilder,
      (
        DungeonProgressTableData,
        BaseReferences<
          _$AppDatabase,
          $DungeonProgressTableTable,
          DungeonProgressTableData
        >,
      ),
      DungeonProgressTableData,
      PrefetchHooks Function()
    >;
typedef $$CompanionStatesTableTableCreateCompanionBuilder =
    CompanionStatesTableCompanion Function({
      required String profileId,
      required String companionId,
      Value<int> bondPoints,
      Value<int> evolutionStage,
      Value<String?> equippedPetGearId,
      required int unlockedAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$CompanionStatesTableTableUpdateCompanionBuilder =
    CompanionStatesTableCompanion Function({
      Value<String> profileId,
      Value<String> companionId,
      Value<int> bondPoints,
      Value<int> evolutionStage,
      Value<String?> equippedPetGearId,
      Value<int> unlockedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$CompanionStatesTableTableFilterComposer
    extends Composer<_$AppDatabase, $CompanionStatesTableTable> {
  $$CompanionStatesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get companionId => $composableBuilder(
    column: $table.companionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bondPoints => $composableBuilder(
    column: $table.bondPoints,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get evolutionStage => $composableBuilder(
    column: $table.evolutionStage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equippedPetGearId => $composableBuilder(
    column: $table.equippedPetGearId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CompanionStatesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $CompanionStatesTableTable> {
  $$CompanionStatesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get companionId => $composableBuilder(
    column: $table.companionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bondPoints => $composableBuilder(
    column: $table.bondPoints,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get evolutionStage => $composableBuilder(
    column: $table.evolutionStage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equippedPetGearId => $composableBuilder(
    column: $table.equippedPetGearId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CompanionStatesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $CompanionStatesTableTable> {
  $$CompanionStatesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get companionId => $composableBuilder(
    column: $table.companionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bondPoints => $composableBuilder(
    column: $table.bondPoints,
    builder: (column) => column,
  );

  GeneratedColumn<int> get evolutionStage => $composableBuilder(
    column: $table.evolutionStage,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equippedPetGearId => $composableBuilder(
    column: $table.equippedPetGearId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CompanionStatesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CompanionStatesTableTable,
          CompanionStatesTableData,
          $$CompanionStatesTableTableFilterComposer,
          $$CompanionStatesTableTableOrderingComposer,
          $$CompanionStatesTableTableAnnotationComposer,
          $$CompanionStatesTableTableCreateCompanionBuilder,
          $$CompanionStatesTableTableUpdateCompanionBuilder,
          (
            CompanionStatesTableData,
            BaseReferences<
              _$AppDatabase,
              $CompanionStatesTableTable,
              CompanionStatesTableData
            >,
          ),
          CompanionStatesTableData,
          PrefetchHooks Function()
        > {
  $$CompanionStatesTableTableTableManager(
    _$AppDatabase db,
    $CompanionStatesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CompanionStatesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CompanionStatesTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CompanionStatesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> companionId = const Value.absent(),
                Value<int> bondPoints = const Value.absent(),
                Value<int> evolutionStage = const Value.absent(),
                Value<String?> equippedPetGearId = const Value.absent(),
                Value<int> unlockedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CompanionStatesTableCompanion(
                profileId: profileId,
                companionId: companionId,
                bondPoints: bondPoints,
                evolutionStage: evolutionStage,
                equippedPetGearId: equippedPetGearId,
                unlockedAt: unlockedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String companionId,
                Value<int> bondPoints = const Value.absent(),
                Value<int> evolutionStage = const Value.absent(),
                Value<String?> equippedPetGearId = const Value.absent(),
                required int unlockedAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => CompanionStatesTableCompanion.insert(
                profileId: profileId,
                companionId: companionId,
                bondPoints: bondPoints,
                evolutionStage: evolutionStage,
                equippedPetGearId: equippedPetGearId,
                unlockedAt: unlockedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CompanionStatesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CompanionStatesTableTable,
      CompanionStatesTableData,
      $$CompanionStatesTableTableFilterComposer,
      $$CompanionStatesTableTableOrderingComposer,
      $$CompanionStatesTableTableAnnotationComposer,
      $$CompanionStatesTableTableCreateCompanionBuilder,
      $$CompanionStatesTableTableUpdateCompanionBuilder,
      (
        CompanionStatesTableData,
        BaseReferences<
          _$AppDatabase,
          $CompanionStatesTableTable,
          CompanionStatesTableData
        >,
      ),
      CompanionStatesTableData,
      PrefetchHooks Function()
    >;
typedef $$InventoryItemsTableTableCreateCompanionBuilder =
    InventoryItemsTableCompanion Function({
      required String profileId,
      required String rewardId,
      required String category,
      Value<int> quantity,
      Value<int> upgradeLevel,
      Value<String?> equippedSlot,
      required int unlockedAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$InventoryItemsTableTableUpdateCompanionBuilder =
    InventoryItemsTableCompanion Function({
      Value<String> profileId,
      Value<String> rewardId,
      Value<String> category,
      Value<int> quantity,
      Value<int> upgradeLevel,
      Value<String?> equippedSlot,
      Value<int> unlockedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$InventoryItemsTableTableFilterComposer
    extends Composer<_$AppDatabase, $InventoryItemsTableTable> {
  $$InventoryItemsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rewardId => $composableBuilder(
    column: $table.rewardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get upgradeLevel => $composableBuilder(
    column: $table.upgradeLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equippedSlot => $composableBuilder(
    column: $table.equippedSlot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InventoryItemsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $InventoryItemsTableTable> {
  $$InventoryItemsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rewardId => $composableBuilder(
    column: $table.rewardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get upgradeLevel => $composableBuilder(
    column: $table.upgradeLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equippedSlot => $composableBuilder(
    column: $table.equippedSlot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InventoryItemsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $InventoryItemsTableTable> {
  $$InventoryItemsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get rewardId =>
      $composableBuilder(column: $table.rewardId, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<int> get upgradeLevel => $composableBuilder(
    column: $table.upgradeLevel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equippedSlot => $composableBuilder(
    column: $table.equippedSlot,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$InventoryItemsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InventoryItemsTableTable,
          InventoryItemsTableData,
          $$InventoryItemsTableTableFilterComposer,
          $$InventoryItemsTableTableOrderingComposer,
          $$InventoryItemsTableTableAnnotationComposer,
          $$InventoryItemsTableTableCreateCompanionBuilder,
          $$InventoryItemsTableTableUpdateCompanionBuilder,
          (
            InventoryItemsTableData,
            BaseReferences<
              _$AppDatabase,
              $InventoryItemsTableTable,
              InventoryItemsTableData
            >,
          ),
          InventoryItemsTableData,
          PrefetchHooks Function()
        > {
  $$InventoryItemsTableTableTableManager(
    _$AppDatabase db,
    $InventoryItemsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InventoryItemsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InventoryItemsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$InventoryItemsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> rewardId = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> quantity = const Value.absent(),
                Value<int> upgradeLevel = const Value.absent(),
                Value<String?> equippedSlot = const Value.absent(),
                Value<int> unlockedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InventoryItemsTableCompanion(
                profileId: profileId,
                rewardId: rewardId,
                category: category,
                quantity: quantity,
                upgradeLevel: upgradeLevel,
                equippedSlot: equippedSlot,
                unlockedAt: unlockedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String rewardId,
                required String category,
                Value<int> quantity = const Value.absent(),
                Value<int> upgradeLevel = const Value.absent(),
                Value<String?> equippedSlot = const Value.absent(),
                required int unlockedAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => InventoryItemsTableCompanion.insert(
                profileId: profileId,
                rewardId: rewardId,
                category: category,
                quantity: quantity,
                upgradeLevel: upgradeLevel,
                equippedSlot: equippedSlot,
                unlockedAt: unlockedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InventoryItemsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InventoryItemsTableTable,
      InventoryItemsTableData,
      $$InventoryItemsTableTableFilterComposer,
      $$InventoryItemsTableTableOrderingComposer,
      $$InventoryItemsTableTableAnnotationComposer,
      $$InventoryItemsTableTableCreateCompanionBuilder,
      $$InventoryItemsTableTableUpdateCompanionBuilder,
      (
        InventoryItemsTableData,
        BaseReferences<
          _$AppDatabase,
          $InventoryItemsTableTable,
          InventoryItemsTableData
        >,
      ),
      InventoryItemsTableData,
      PrefetchHooks Function()
    >;
typedef $$StoryProgressTableTableCreateCompanionBuilder =
    StoryProgressTableCompanion Function({
      required String profileId,
      required String storyId,
      Value<String?> storybookPageId,
      Value<bool> completed,
      Value<String> lastChoiceIdsJson,
      Value<int?> completedAt,
      Value<int> rowid,
    });
typedef $$StoryProgressTableTableUpdateCompanionBuilder =
    StoryProgressTableCompanion Function({
      Value<String> profileId,
      Value<String> storyId,
      Value<String?> storybookPageId,
      Value<bool> completed,
      Value<String> lastChoiceIdsJson,
      Value<int?> completedAt,
      Value<int> rowid,
    });

class $$StoryProgressTableTableFilterComposer
    extends Composer<_$AppDatabase, $StoryProgressTableTable> {
  $$StoryProgressTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storybookPageId => $composableBuilder(
    column: $table.storybookPageId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastChoiceIdsJson => $composableBuilder(
    column: $table.lastChoiceIdsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoryProgressTableTableOrderingComposer
    extends Composer<_$AppDatabase, $StoryProgressTableTable> {
  $$StoryProgressTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storybookPageId => $composableBuilder(
    column: $table.storybookPageId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastChoiceIdsJson => $composableBuilder(
    column: $table.lastChoiceIdsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoryProgressTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $StoryProgressTableTable> {
  $$StoryProgressTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumn<String> get storybookPageId => $composableBuilder(
    column: $table.storybookPageId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<String> get lastChoiceIdsJson => $composableBuilder(
    column: $table.lastChoiceIdsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$StoryProgressTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StoryProgressTableTable,
          StoryProgressTableData,
          $$StoryProgressTableTableFilterComposer,
          $$StoryProgressTableTableOrderingComposer,
          $$StoryProgressTableTableAnnotationComposer,
          $$StoryProgressTableTableCreateCompanionBuilder,
          $$StoryProgressTableTableUpdateCompanionBuilder,
          (
            StoryProgressTableData,
            BaseReferences<
              _$AppDatabase,
              $StoryProgressTableTable,
              StoryProgressTableData
            >,
          ),
          StoryProgressTableData,
          PrefetchHooks Function()
        > {
  $$StoryProgressTableTableTableManager(
    _$AppDatabase db,
    $StoryProgressTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoryProgressTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoryProgressTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoryProgressTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> storyId = const Value.absent(),
                Value<String?> storybookPageId = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<String> lastChoiceIdsJson = const Value.absent(),
                Value<int?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoryProgressTableCompanion(
                profileId: profileId,
                storyId: storyId,
                storybookPageId: storybookPageId,
                completed: completed,
                lastChoiceIdsJson: lastChoiceIdsJson,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String storyId,
                Value<String?> storybookPageId = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<String> lastChoiceIdsJson = const Value.absent(),
                Value<int?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoryProgressTableCompanion.insert(
                profileId: profileId,
                storyId: storyId,
                storybookPageId: storybookPageId,
                completed: completed,
                lastChoiceIdsJson: lastChoiceIdsJson,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoryProgressTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StoryProgressTableTable,
      StoryProgressTableData,
      $$StoryProgressTableTableFilterComposer,
      $$StoryProgressTableTableOrderingComposer,
      $$StoryProgressTableTableAnnotationComposer,
      $$StoryProgressTableTableCreateCompanionBuilder,
      $$StoryProgressTableTableUpdateCompanionBuilder,
      (
        StoryProgressTableData,
        BaseReferences<
          _$AppDatabase,
          $StoryProgressTableTable,
          StoryProgressTableData
        >,
      ),
      StoryProgressTableData,
      PrefetchHooks Function()
    >;
typedef $$SessionLogsTableTableCreateCompanionBuilder =
    SessionLogsTableCompanion Function({
      Value<int> id,
      required String profileId,
      required String dungeonId,
      required String scenarioType,
      required String subject,
      required int durationSec,
      required int correctCount,
      required int totalCount,
      required double correctRate,
      required int hintsUsed,
      required int starsEarned,
      required int xpEarned,
      required int stardustEarned,
      required int createdAt,
    });
typedef $$SessionLogsTableTableUpdateCompanionBuilder =
    SessionLogsTableCompanion Function({
      Value<int> id,
      Value<String> profileId,
      Value<String> dungeonId,
      Value<String> scenarioType,
      Value<String> subject,
      Value<int> durationSec,
      Value<int> correctCount,
      Value<int> totalCount,
      Value<double> correctRate,
      Value<int> hintsUsed,
      Value<int> starsEarned,
      Value<int> xpEarned,
      Value<int> stardustEarned,
      Value<int> createdAt,
    });

class $$SessionLogsTableTableFilterComposer
    extends Composer<_$AppDatabase, $SessionLogsTableTable> {
  $$SessionLogsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dungeonId => $composableBuilder(
    column: $table.dungeonId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scenarioType => $composableBuilder(
    column: $table.scenarioType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subject => $composableBuilder(
    column: $table.subject,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get correctCount => $composableBuilder(
    column: $table.correctCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalCount => $composableBuilder(
    column: $table.totalCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get correctRate => $composableBuilder(
    column: $table.correctRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hintsUsed => $composableBuilder(
    column: $table.hintsUsed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get starsEarned => $composableBuilder(
    column: $table.starsEarned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get xpEarned => $composableBuilder(
    column: $table.xpEarned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get stardustEarned => $composableBuilder(
    column: $table.stardustEarned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionLogsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionLogsTableTable> {
  $$SessionLogsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dungeonId => $composableBuilder(
    column: $table.dungeonId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scenarioType => $composableBuilder(
    column: $table.scenarioType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subject => $composableBuilder(
    column: $table.subject,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get correctCount => $composableBuilder(
    column: $table.correctCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalCount => $composableBuilder(
    column: $table.totalCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get correctRate => $composableBuilder(
    column: $table.correctRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hintsUsed => $composableBuilder(
    column: $table.hintsUsed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get starsEarned => $composableBuilder(
    column: $table.starsEarned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get xpEarned => $composableBuilder(
    column: $table.xpEarned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get stardustEarned => $composableBuilder(
    column: $table.stardustEarned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionLogsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionLogsTableTable> {
  $$SessionLogsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get dungeonId =>
      $composableBuilder(column: $table.dungeonId, builder: (column) => column);

  GeneratedColumn<String> get scenarioType => $composableBuilder(
    column: $table.scenarioType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get subject =>
      $composableBuilder(column: $table.subject, builder: (column) => column);

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get correctCount => $composableBuilder(
    column: $table.correctCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalCount => $composableBuilder(
    column: $table.totalCount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get correctRate => $composableBuilder(
    column: $table.correctRate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get hintsUsed =>
      $composableBuilder(column: $table.hintsUsed, builder: (column) => column);

  GeneratedColumn<int> get starsEarned => $composableBuilder(
    column: $table.starsEarned,
    builder: (column) => column,
  );

  GeneratedColumn<int> get xpEarned =>
      $composableBuilder(column: $table.xpEarned, builder: (column) => column);

  GeneratedColumn<int> get stardustEarned => $composableBuilder(
    column: $table.stardustEarned,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SessionLogsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionLogsTableTable,
          SessionLogsTableData,
          $$SessionLogsTableTableFilterComposer,
          $$SessionLogsTableTableOrderingComposer,
          $$SessionLogsTableTableAnnotationComposer,
          $$SessionLogsTableTableCreateCompanionBuilder,
          $$SessionLogsTableTableUpdateCompanionBuilder,
          (
            SessionLogsTableData,
            BaseReferences<
              _$AppDatabase,
              $SessionLogsTableTable,
              SessionLogsTableData
            >,
          ),
          SessionLogsTableData,
          PrefetchHooks Function()
        > {
  $$SessionLogsTableTableTableManager(
    _$AppDatabase db,
    $SessionLogsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionLogsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionLogsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionLogsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> dungeonId = const Value.absent(),
                Value<String> scenarioType = const Value.absent(),
                Value<String> subject = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<int> correctCount = const Value.absent(),
                Value<int> totalCount = const Value.absent(),
                Value<double> correctRate = const Value.absent(),
                Value<int> hintsUsed = const Value.absent(),
                Value<int> starsEarned = const Value.absent(),
                Value<int> xpEarned = const Value.absent(),
                Value<int> stardustEarned = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => SessionLogsTableCompanion(
                id: id,
                profileId: profileId,
                dungeonId: dungeonId,
                scenarioType: scenarioType,
                subject: subject,
                durationSec: durationSec,
                correctCount: correctCount,
                totalCount: totalCount,
                correctRate: correctRate,
                hintsUsed: hintsUsed,
                starsEarned: starsEarned,
                xpEarned: xpEarned,
                stardustEarned: stardustEarned,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String profileId,
                required String dungeonId,
                required String scenarioType,
                required String subject,
                required int durationSec,
                required int correctCount,
                required int totalCount,
                required double correctRate,
                required int hintsUsed,
                required int starsEarned,
                required int xpEarned,
                required int stardustEarned,
                required int createdAt,
              }) => SessionLogsTableCompanion.insert(
                id: id,
                profileId: profileId,
                dungeonId: dungeonId,
                scenarioType: scenarioType,
                subject: subject,
                durationSec: durationSec,
                correctCount: correctCount,
                totalCount: totalCount,
                correctRate: correctRate,
                hintsUsed: hintsUsed,
                starsEarned: starsEarned,
                xpEarned: xpEarned,
                stardustEarned: stardustEarned,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionLogsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionLogsTableTable,
      SessionLogsTableData,
      $$SessionLogsTableTableFilterComposer,
      $$SessionLogsTableTableOrderingComposer,
      $$SessionLogsTableTableAnnotationComposer,
      $$SessionLogsTableTableCreateCompanionBuilder,
      $$SessionLogsTableTableUpdateCompanionBuilder,
      (
        SessionLogsTableData,
        BaseReferences<
          _$AppDatabase,
          $SessionLogsTableTable,
          SessionLogsTableData
        >,
      ),
      SessionLogsTableData,
      PrefetchHooks Function()
    >;
typedef $$MistakeRecordsTableTableCreateCompanionBuilder =
    MistakeRecordsTableCompanion Function({
      Value<int> id,
      required String profileId,
      required String questionId,
      required String kpId,
      required String wrongAnswerJson,
      Value<String> errorTagsJson,
      Value<int> srsStage,
      required int nextReviewAt,
      Value<int?> resolvedAt,
      required int createdAt,
    });
typedef $$MistakeRecordsTableTableUpdateCompanionBuilder =
    MistakeRecordsTableCompanion Function({
      Value<int> id,
      Value<String> profileId,
      Value<String> questionId,
      Value<String> kpId,
      Value<String> wrongAnswerJson,
      Value<String> errorTagsJson,
      Value<int> srsStage,
      Value<int> nextReviewAt,
      Value<int?> resolvedAt,
      Value<int> createdAt,
    });

class $$MistakeRecordsTableTableFilterComposer
    extends Composer<_$AppDatabase, $MistakeRecordsTableTable> {
  $$MistakeRecordsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kpId => $composableBuilder(
    column: $table.kpId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wrongAnswerJson => $composableBuilder(
    column: $table.wrongAnswerJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorTagsJson => $composableBuilder(
    column: $table.errorTagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get srsStage => $composableBuilder(
    column: $table.srsStage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextReviewAt => $composableBuilder(
    column: $table.nextReviewAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MistakeRecordsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $MistakeRecordsTableTable> {
  $$MistakeRecordsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kpId => $composableBuilder(
    column: $table.kpId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wrongAnswerJson => $composableBuilder(
    column: $table.wrongAnswerJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorTagsJson => $composableBuilder(
    column: $table.errorTagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get srsStage => $composableBuilder(
    column: $table.srsStage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextReviewAt => $composableBuilder(
    column: $table.nextReviewAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MistakeRecordsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $MistakeRecordsTableTable> {
  $$MistakeRecordsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kpId =>
      $composableBuilder(column: $table.kpId, builder: (column) => column);

  GeneratedColumn<String> get wrongAnswerJson => $composableBuilder(
    column: $table.wrongAnswerJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorTagsJson => $composableBuilder(
    column: $table.errorTagsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get srsStage =>
      $composableBuilder(column: $table.srsStage, builder: (column) => column);

  GeneratedColumn<int> get nextReviewAt => $composableBuilder(
    column: $table.nextReviewAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$MistakeRecordsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MistakeRecordsTableTable,
          MistakeRecordsTableData,
          $$MistakeRecordsTableTableFilterComposer,
          $$MistakeRecordsTableTableOrderingComposer,
          $$MistakeRecordsTableTableAnnotationComposer,
          $$MistakeRecordsTableTableCreateCompanionBuilder,
          $$MistakeRecordsTableTableUpdateCompanionBuilder,
          (
            MistakeRecordsTableData,
            BaseReferences<
              _$AppDatabase,
              $MistakeRecordsTableTable,
              MistakeRecordsTableData
            >,
          ),
          MistakeRecordsTableData,
          PrefetchHooks Function()
        > {
  $$MistakeRecordsTableTableTableManager(
    _$AppDatabase db,
    $MistakeRecordsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MistakeRecordsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MistakeRecordsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MistakeRecordsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> questionId = const Value.absent(),
                Value<String> kpId = const Value.absent(),
                Value<String> wrongAnswerJson = const Value.absent(),
                Value<String> errorTagsJson = const Value.absent(),
                Value<int> srsStage = const Value.absent(),
                Value<int> nextReviewAt = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => MistakeRecordsTableCompanion(
                id: id,
                profileId: profileId,
                questionId: questionId,
                kpId: kpId,
                wrongAnswerJson: wrongAnswerJson,
                errorTagsJson: errorTagsJson,
                srsStage: srsStage,
                nextReviewAt: nextReviewAt,
                resolvedAt: resolvedAt,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String profileId,
                required String questionId,
                required String kpId,
                required String wrongAnswerJson,
                Value<String> errorTagsJson = const Value.absent(),
                Value<int> srsStage = const Value.absent(),
                required int nextReviewAt,
                Value<int?> resolvedAt = const Value.absent(),
                required int createdAt,
              }) => MistakeRecordsTableCompanion.insert(
                id: id,
                profileId: profileId,
                questionId: questionId,
                kpId: kpId,
                wrongAnswerJson: wrongAnswerJson,
                errorTagsJson: errorTagsJson,
                srsStage: srsStage,
                nextReviewAt: nextReviewAt,
                resolvedAt: resolvedAt,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MistakeRecordsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MistakeRecordsTableTable,
      MistakeRecordsTableData,
      $$MistakeRecordsTableTableFilterComposer,
      $$MistakeRecordsTableTableOrderingComposer,
      $$MistakeRecordsTableTableAnnotationComposer,
      $$MistakeRecordsTableTableCreateCompanionBuilder,
      $$MistakeRecordsTableTableUpdateCompanionBuilder,
      (
        MistakeRecordsTableData,
        BaseReferences<
          _$AppDatabase,
          $MistakeRecordsTableTable,
          MistakeRecordsTableData
        >,
      ),
      MistakeRecordsTableData,
      PrefetchHooks Function()
    >;
typedef $$DailyQuestsTableTableCreateCompanionBuilder =
    DailyQuestsTableCompanion Function({
      required String id,
      required String profileId,
      required String dateKey,
      required String templateId,
      required String cadence,
      required int targetCount,
      Value<int> progressCount,
      Value<bool> claimed,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$DailyQuestsTableTableUpdateCompanionBuilder =
    DailyQuestsTableCompanion Function({
      Value<String> id,
      Value<String> profileId,
      Value<String> dateKey,
      Value<String> templateId,
      Value<String> cadence,
      Value<int> targetCount,
      Value<int> progressCount,
      Value<bool> claimed,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$DailyQuestsTableTableFilterComposer
    extends Composer<_$AppDatabase, $DailyQuestsTableTable> {
  $$DailyQuestsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cadence => $composableBuilder(
    column: $table.cadence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get progressCount => $composableBuilder(
    column: $table.progressCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get claimed => $composableBuilder(
    column: $table.claimed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DailyQuestsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $DailyQuestsTableTable> {
  $$DailyQuestsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cadence => $composableBuilder(
    column: $table.cadence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get progressCount => $composableBuilder(
    column: $table.progressCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get claimed => $composableBuilder(
    column: $table.claimed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DailyQuestsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $DailyQuestsTableTable> {
  $$DailyQuestsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cadence =>
      $composableBuilder(column: $table.cadence, builder: (column) => column);

  GeneratedColumn<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get progressCount => $composableBuilder(
    column: $table.progressCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get claimed =>
      $composableBuilder(column: $table.claimed, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DailyQuestsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyQuestsTableTable,
          DailyQuestsTableData,
          $$DailyQuestsTableTableFilterComposer,
          $$DailyQuestsTableTableOrderingComposer,
          $$DailyQuestsTableTableAnnotationComposer,
          $$DailyQuestsTableTableCreateCompanionBuilder,
          $$DailyQuestsTableTableUpdateCompanionBuilder,
          (
            DailyQuestsTableData,
            BaseReferences<
              _$AppDatabase,
              $DailyQuestsTableTable,
              DailyQuestsTableData
            >,
          ),
          DailyQuestsTableData,
          PrefetchHooks Function()
        > {
  $$DailyQuestsTableTableTableManager(
    _$AppDatabase db,
    $DailyQuestsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyQuestsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyQuestsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyQuestsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> templateId = const Value.absent(),
                Value<String> cadence = const Value.absent(),
                Value<int> targetCount = const Value.absent(),
                Value<int> progressCount = const Value.absent(),
                Value<bool> claimed = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyQuestsTableCompanion(
                id: id,
                profileId: profileId,
                dateKey: dateKey,
                templateId: templateId,
                cadence: cadence,
                targetCount: targetCount,
                progressCount: progressCount,
                claimed: claimed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String profileId,
                required String dateKey,
                required String templateId,
                required String cadence,
                required int targetCount,
                Value<int> progressCount = const Value.absent(),
                Value<bool> claimed = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DailyQuestsTableCompanion.insert(
                id: id,
                profileId: profileId,
                dateKey: dateKey,
                templateId: templateId,
                cadence: cadence,
                targetCount: targetCount,
                progressCount: progressCount,
                claimed: claimed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyQuestsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyQuestsTableTable,
      DailyQuestsTableData,
      $$DailyQuestsTableTableFilterComposer,
      $$DailyQuestsTableTableOrderingComposer,
      $$DailyQuestsTableTableAnnotationComposer,
      $$DailyQuestsTableTableCreateCompanionBuilder,
      $$DailyQuestsTableTableUpdateCompanionBuilder,
      (
        DailyQuestsTableData,
        BaseReferences<
          _$AppDatabase,
          $DailyQuestsTableTable,
          DailyQuestsTableData
        >,
      ),
      DailyQuestsTableData,
      PrefetchHooks Function()
    >;
typedef $$ParentSettingsTableTableCreateCompanionBuilder =
    ParentSettingsTableCompanion Function({
      required String profileId,
      Value<String?> pinHash,
      Value<String> enabledGradesJson,
      Value<String> enabledSubjectsJson,
      Value<int> dailyLimitMinutes,
      Value<int> eyeRestIntervalMinutes,
      Value<int> dailyQuestTarget,
      Value<bool> bgmEnabled,
      Value<bool> sfxEnabled,
      Value<bool> voiceAutoPlay,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ParentSettingsTableTableUpdateCompanionBuilder =
    ParentSettingsTableCompanion Function({
      Value<String> profileId,
      Value<String?> pinHash,
      Value<String> enabledGradesJson,
      Value<String> enabledSubjectsJson,
      Value<int> dailyLimitMinutes,
      Value<int> eyeRestIntervalMinutes,
      Value<int> dailyQuestTarget,
      Value<bool> bgmEnabled,
      Value<bool> sfxEnabled,
      Value<bool> voiceAutoPlay,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ParentSettingsTableTableFilterComposer
    extends Composer<_$AppDatabase, $ParentSettingsTableTable> {
  $$ParentSettingsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pinHash => $composableBuilder(
    column: $table.pinHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get enabledGradesJson => $composableBuilder(
    column: $table.enabledGradesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get enabledSubjectsJson => $composableBuilder(
    column: $table.enabledSubjectsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dailyLimitMinutes => $composableBuilder(
    column: $table.dailyLimitMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get eyeRestIntervalMinutes => $composableBuilder(
    column: $table.eyeRestIntervalMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dailyQuestTarget => $composableBuilder(
    column: $table.dailyQuestTarget,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get bgmEnabled => $composableBuilder(
    column: $table.bgmEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get sfxEnabled => $composableBuilder(
    column: $table.sfxEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get voiceAutoPlay => $composableBuilder(
    column: $table.voiceAutoPlay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ParentSettingsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $ParentSettingsTableTable> {
  $$ParentSettingsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pinHash => $composableBuilder(
    column: $table.pinHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get enabledGradesJson => $composableBuilder(
    column: $table.enabledGradesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get enabledSubjectsJson => $composableBuilder(
    column: $table.enabledSubjectsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dailyLimitMinutes => $composableBuilder(
    column: $table.dailyLimitMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get eyeRestIntervalMinutes => $composableBuilder(
    column: $table.eyeRestIntervalMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dailyQuestTarget => $composableBuilder(
    column: $table.dailyQuestTarget,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get bgmEnabled => $composableBuilder(
    column: $table.bgmEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get sfxEnabled => $composableBuilder(
    column: $table.sfxEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get voiceAutoPlay => $composableBuilder(
    column: $table.voiceAutoPlay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ParentSettingsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $ParentSettingsTableTable> {
  $$ParentSettingsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get pinHash =>
      $composableBuilder(column: $table.pinHash, builder: (column) => column);

  GeneratedColumn<String> get enabledGradesJson => $composableBuilder(
    column: $table.enabledGradesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get enabledSubjectsJson => $composableBuilder(
    column: $table.enabledSubjectsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dailyLimitMinutes => $composableBuilder(
    column: $table.dailyLimitMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get eyeRestIntervalMinutes => $composableBuilder(
    column: $table.eyeRestIntervalMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dailyQuestTarget => $composableBuilder(
    column: $table.dailyQuestTarget,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get bgmEnabled => $composableBuilder(
    column: $table.bgmEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get sfxEnabled => $composableBuilder(
    column: $table.sfxEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get voiceAutoPlay => $composableBuilder(
    column: $table.voiceAutoPlay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ParentSettingsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ParentSettingsTableTable,
          ParentSettingsTableData,
          $$ParentSettingsTableTableFilterComposer,
          $$ParentSettingsTableTableOrderingComposer,
          $$ParentSettingsTableTableAnnotationComposer,
          $$ParentSettingsTableTableCreateCompanionBuilder,
          $$ParentSettingsTableTableUpdateCompanionBuilder,
          (
            ParentSettingsTableData,
            BaseReferences<
              _$AppDatabase,
              $ParentSettingsTableTable,
              ParentSettingsTableData
            >,
          ),
          ParentSettingsTableData,
          PrefetchHooks Function()
        > {
  $$ParentSettingsTableTableTableManager(
    _$AppDatabase db,
    $ParentSettingsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ParentSettingsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ParentSettingsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ParentSettingsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String?> pinHash = const Value.absent(),
                Value<String> enabledGradesJson = const Value.absent(),
                Value<String> enabledSubjectsJson = const Value.absent(),
                Value<int> dailyLimitMinutes = const Value.absent(),
                Value<int> eyeRestIntervalMinutes = const Value.absent(),
                Value<int> dailyQuestTarget = const Value.absent(),
                Value<bool> bgmEnabled = const Value.absent(),
                Value<bool> sfxEnabled = const Value.absent(),
                Value<bool> voiceAutoPlay = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ParentSettingsTableCompanion(
                profileId: profileId,
                pinHash: pinHash,
                enabledGradesJson: enabledGradesJson,
                enabledSubjectsJson: enabledSubjectsJson,
                dailyLimitMinutes: dailyLimitMinutes,
                eyeRestIntervalMinutes: eyeRestIntervalMinutes,
                dailyQuestTarget: dailyQuestTarget,
                bgmEnabled: bgmEnabled,
                sfxEnabled: sfxEnabled,
                voiceAutoPlay: voiceAutoPlay,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                Value<String?> pinHash = const Value.absent(),
                Value<String> enabledGradesJson = const Value.absent(),
                Value<String> enabledSubjectsJson = const Value.absent(),
                Value<int> dailyLimitMinutes = const Value.absent(),
                Value<int> eyeRestIntervalMinutes = const Value.absent(),
                Value<int> dailyQuestTarget = const Value.absent(),
                Value<bool> bgmEnabled = const Value.absent(),
                Value<bool> sfxEnabled = const Value.absent(),
                Value<bool> voiceAutoPlay = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ParentSettingsTableCompanion.insert(
                profileId: profileId,
                pinHash: pinHash,
                enabledGradesJson: enabledGradesJson,
                enabledSubjectsJson: enabledSubjectsJson,
                dailyLimitMinutes: dailyLimitMinutes,
                eyeRestIntervalMinutes: eyeRestIntervalMinutes,
                dailyQuestTarget: dailyQuestTarget,
                bgmEnabled: bgmEnabled,
                sfxEnabled: sfxEnabled,
                voiceAutoPlay: voiceAutoPlay,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ParentSettingsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ParentSettingsTableTable,
      ParentSettingsTableData,
      $$ParentSettingsTableTableFilterComposer,
      $$ParentSettingsTableTableOrderingComposer,
      $$ParentSettingsTableTableAnnotationComposer,
      $$ParentSettingsTableTableCreateCompanionBuilder,
      $$ParentSettingsTableTableUpdateCompanionBuilder,
      (
        ParentSettingsTableData,
        BaseReferences<
          _$AppDatabase,
          $ParentSettingsTableTable,
          ParentSettingsTableData
        >,
      ),
      ParentSettingsTableData,
      PrefetchHooks Function()
    >;
typedef $$StreakStatesTableTableCreateCompanionBuilder =
    StreakStatesTableCompanion Function({
      required String profileId,
      Value<int> currentStreak,
      Value<int> longestStreak,
      Value<String?> lastCheckinDateKey,
      required String restCardMonthKey,
      Value<int> restCardsRemaining,
      Value<String> checkedInDatesJson,
      Value<String> restCardUsedDatesJson,
      Value<String> claimedMilestonesJson,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$StreakStatesTableTableUpdateCompanionBuilder =
    StreakStatesTableCompanion Function({
      Value<String> profileId,
      Value<int> currentStreak,
      Value<int> longestStreak,
      Value<String?> lastCheckinDateKey,
      Value<String> restCardMonthKey,
      Value<int> restCardsRemaining,
      Value<String> checkedInDatesJson,
      Value<String> restCardUsedDatesJson,
      Value<String> claimedMilestonesJson,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$StreakStatesTableTableFilterComposer
    extends Composer<_$AppDatabase, $StreakStatesTableTable> {
  $$StreakStatesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentStreak => $composableBuilder(
    column: $table.currentStreak,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get longestStreak => $composableBuilder(
    column: $table.longestStreak,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastCheckinDateKey => $composableBuilder(
    column: $table.lastCheckinDateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get restCardMonthKey => $composableBuilder(
    column: $table.restCardMonthKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restCardsRemaining => $composableBuilder(
    column: $table.restCardsRemaining,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checkedInDatesJson => $composableBuilder(
    column: $table.checkedInDatesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get restCardUsedDatesJson => $composableBuilder(
    column: $table.restCardUsedDatesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get claimedMilestonesJson => $composableBuilder(
    column: $table.claimedMilestonesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StreakStatesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $StreakStatesTableTable> {
  $$StreakStatesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentStreak => $composableBuilder(
    column: $table.currentStreak,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get longestStreak => $composableBuilder(
    column: $table.longestStreak,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastCheckinDateKey => $composableBuilder(
    column: $table.lastCheckinDateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get restCardMonthKey => $composableBuilder(
    column: $table.restCardMonthKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restCardsRemaining => $composableBuilder(
    column: $table.restCardsRemaining,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checkedInDatesJson => $composableBuilder(
    column: $table.checkedInDatesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get restCardUsedDatesJson => $composableBuilder(
    column: $table.restCardUsedDatesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get claimedMilestonesJson => $composableBuilder(
    column: $table.claimedMilestonesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StreakStatesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $StreakStatesTableTable> {
  $$StreakStatesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<int> get currentStreak => $composableBuilder(
    column: $table.currentStreak,
    builder: (column) => column,
  );

  GeneratedColumn<int> get longestStreak => $composableBuilder(
    column: $table.longestStreak,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastCheckinDateKey => $composableBuilder(
    column: $table.lastCheckinDateKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get restCardMonthKey => $composableBuilder(
    column: $table.restCardMonthKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restCardsRemaining => $composableBuilder(
    column: $table.restCardsRemaining,
    builder: (column) => column,
  );

  GeneratedColumn<String> get checkedInDatesJson => $composableBuilder(
    column: $table.checkedInDatesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get restCardUsedDatesJson => $composableBuilder(
    column: $table.restCardUsedDatesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get claimedMilestonesJson => $composableBuilder(
    column: $table.claimedMilestonesJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StreakStatesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StreakStatesTableTable,
          StreakStatesTableData,
          $$StreakStatesTableTableFilterComposer,
          $$StreakStatesTableTableOrderingComposer,
          $$StreakStatesTableTableAnnotationComposer,
          $$StreakStatesTableTableCreateCompanionBuilder,
          $$StreakStatesTableTableUpdateCompanionBuilder,
          (
            StreakStatesTableData,
            BaseReferences<
              _$AppDatabase,
              $StreakStatesTableTable,
              StreakStatesTableData
            >,
          ),
          StreakStatesTableData,
          PrefetchHooks Function()
        > {
  $$StreakStatesTableTableTableManager(
    _$AppDatabase db,
    $StreakStatesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StreakStatesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StreakStatesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StreakStatesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<int> currentStreak = const Value.absent(),
                Value<int> longestStreak = const Value.absent(),
                Value<String?> lastCheckinDateKey = const Value.absent(),
                Value<String> restCardMonthKey = const Value.absent(),
                Value<int> restCardsRemaining = const Value.absent(),
                Value<String> checkedInDatesJson = const Value.absent(),
                Value<String> restCardUsedDatesJson = const Value.absent(),
                Value<String> claimedMilestonesJson = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StreakStatesTableCompanion(
                profileId: profileId,
                currentStreak: currentStreak,
                longestStreak: longestStreak,
                lastCheckinDateKey: lastCheckinDateKey,
                restCardMonthKey: restCardMonthKey,
                restCardsRemaining: restCardsRemaining,
                checkedInDatesJson: checkedInDatesJson,
                restCardUsedDatesJson: restCardUsedDatesJson,
                claimedMilestonesJson: claimedMilestonesJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                Value<int> currentStreak = const Value.absent(),
                Value<int> longestStreak = const Value.absent(),
                Value<String?> lastCheckinDateKey = const Value.absent(),
                required String restCardMonthKey,
                Value<int> restCardsRemaining = const Value.absent(),
                Value<String> checkedInDatesJson = const Value.absent(),
                Value<String> restCardUsedDatesJson = const Value.absent(),
                Value<String> claimedMilestonesJson = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StreakStatesTableCompanion.insert(
                profileId: profileId,
                currentStreak: currentStreak,
                longestStreak: longestStreak,
                lastCheckinDateKey: lastCheckinDateKey,
                restCardMonthKey: restCardMonthKey,
                restCardsRemaining: restCardsRemaining,
                checkedInDatesJson: checkedInDatesJson,
                restCardUsedDatesJson: restCardUsedDatesJson,
                claimedMilestonesJson: claimedMilestonesJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StreakStatesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StreakStatesTableTable,
      StreakStatesTableData,
      $$StreakStatesTableTableFilterComposer,
      $$StreakStatesTableTableOrderingComposer,
      $$StreakStatesTableTableAnnotationComposer,
      $$StreakStatesTableTableCreateCompanionBuilder,
      $$StreakStatesTableTableUpdateCompanionBuilder,
      (
        StreakStatesTableData,
        BaseReferences<
          _$AppDatabase,
          $StreakStatesTableTable,
          StreakStatesTableData
        >,
      ),
      StreakStatesTableData,
      PrefetchHooks Function()
    >;
typedef $$ShopWeeklyPurchasesTableTableCreateCompanionBuilder =
    ShopWeeklyPurchasesTableCompanion Function({
      required String profileId,
      required String weekKey,
      required String shopItemId,
      Value<int> purchasedCount,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ShopWeeklyPurchasesTableTableUpdateCompanionBuilder =
    ShopWeeklyPurchasesTableCompanion Function({
      Value<String> profileId,
      Value<String> weekKey,
      Value<String> shopItemId,
      Value<int> purchasedCount,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ShopWeeklyPurchasesTableTableFilterComposer
    extends Composer<_$AppDatabase, $ShopWeeklyPurchasesTableTable> {
  $$ShopWeeklyPurchasesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weekKey => $composableBuilder(
    column: $table.weekKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shopItemId => $composableBuilder(
    column: $table.shopItemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get purchasedCount => $composableBuilder(
    column: $table.purchasedCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShopWeeklyPurchasesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $ShopWeeklyPurchasesTableTable> {
  $$ShopWeeklyPurchasesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weekKey => $composableBuilder(
    column: $table.weekKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shopItemId => $composableBuilder(
    column: $table.shopItemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get purchasedCount => $composableBuilder(
    column: $table.purchasedCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShopWeeklyPurchasesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShopWeeklyPurchasesTableTable> {
  $$ShopWeeklyPurchasesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get weekKey =>
      $composableBuilder(column: $table.weekKey, builder: (column) => column);

  GeneratedColumn<String> get shopItemId => $composableBuilder(
    column: $table.shopItemId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get purchasedCount => $composableBuilder(
    column: $table.purchasedCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ShopWeeklyPurchasesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ShopWeeklyPurchasesTableTable,
          ShopWeeklyPurchasesTableData,
          $$ShopWeeklyPurchasesTableTableFilterComposer,
          $$ShopWeeklyPurchasesTableTableOrderingComposer,
          $$ShopWeeklyPurchasesTableTableAnnotationComposer,
          $$ShopWeeklyPurchasesTableTableCreateCompanionBuilder,
          $$ShopWeeklyPurchasesTableTableUpdateCompanionBuilder,
          (
            ShopWeeklyPurchasesTableData,
            BaseReferences<
              _$AppDatabase,
              $ShopWeeklyPurchasesTableTable,
              ShopWeeklyPurchasesTableData
            >,
          ),
          ShopWeeklyPurchasesTableData,
          PrefetchHooks Function()
        > {
  $$ShopWeeklyPurchasesTableTableTableManager(
    _$AppDatabase db,
    $ShopWeeklyPurchasesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShopWeeklyPurchasesTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ShopWeeklyPurchasesTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ShopWeeklyPurchasesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> weekKey = const Value.absent(),
                Value<String> shopItemId = const Value.absent(),
                Value<int> purchasedCount = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShopWeeklyPurchasesTableCompanion(
                profileId: profileId,
                weekKey: weekKey,
                shopItemId: shopItemId,
                purchasedCount: purchasedCount,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String weekKey,
                required String shopItemId,
                Value<int> purchasedCount = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ShopWeeklyPurchasesTableCompanion.insert(
                profileId: profileId,
                weekKey: weekKey,
                shopItemId: shopItemId,
                purchasedCount: purchasedCount,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ShopWeeklyPurchasesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ShopWeeklyPurchasesTableTable,
      ShopWeeklyPurchasesTableData,
      $$ShopWeeklyPurchasesTableTableFilterComposer,
      $$ShopWeeklyPurchasesTableTableOrderingComposer,
      $$ShopWeeklyPurchasesTableTableAnnotationComposer,
      $$ShopWeeklyPurchasesTableTableCreateCompanionBuilder,
      $$ShopWeeklyPurchasesTableTableUpdateCompanionBuilder,
      (
        ShopWeeklyPurchasesTableData,
        BaseReferences<
          _$AppDatabase,
          $ShopWeeklyPurchasesTableTable,
          ShopWeeklyPurchasesTableData
        >,
      ),
      ShopWeeklyPurchasesTableData,
      PrefetchHooks Function()
    >;
typedef $$DailyPacingStatesTableTableCreateCompanionBuilder =
    DailyPacingStatesTableCompanion Function({
      required String profileId,
      required String dateKey,
      Value<int> accumulatedSec,
      Value<int> continuousSec,
      Value<int> extraGrantedMinutes,
      Value<int> eyeRestBreaksTaken,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$DailyPacingStatesTableTableUpdateCompanionBuilder =
    DailyPacingStatesTableCompanion Function({
      Value<String> profileId,
      Value<String> dateKey,
      Value<int> accumulatedSec,
      Value<int> continuousSec,
      Value<int> extraGrantedMinutes,
      Value<int> eyeRestBreaksTaken,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$DailyPacingStatesTableTableFilterComposer
    extends Composer<_$AppDatabase, $DailyPacingStatesTableTable> {
  $$DailyPacingStatesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get accumulatedSec => $composableBuilder(
    column: $table.accumulatedSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get continuousSec => $composableBuilder(
    column: $table.continuousSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get extraGrantedMinutes => $composableBuilder(
    column: $table.extraGrantedMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get eyeRestBreaksTaken => $composableBuilder(
    column: $table.eyeRestBreaksTaken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DailyPacingStatesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $DailyPacingStatesTableTable> {
  $$DailyPacingStatesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get accumulatedSec => $composableBuilder(
    column: $table.accumulatedSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get continuousSec => $composableBuilder(
    column: $table.continuousSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get extraGrantedMinutes => $composableBuilder(
    column: $table.extraGrantedMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get eyeRestBreaksTaken => $composableBuilder(
    column: $table.eyeRestBreaksTaken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DailyPacingStatesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $DailyPacingStatesTableTable> {
  $$DailyPacingStatesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<int> get accumulatedSec => $composableBuilder(
    column: $table.accumulatedSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get continuousSec => $composableBuilder(
    column: $table.continuousSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get extraGrantedMinutes => $composableBuilder(
    column: $table.extraGrantedMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get eyeRestBreaksTaken => $composableBuilder(
    column: $table.eyeRestBreaksTaken,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DailyPacingStatesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyPacingStatesTableTable,
          DailyPacingStatesTableData,
          $$DailyPacingStatesTableTableFilterComposer,
          $$DailyPacingStatesTableTableOrderingComposer,
          $$DailyPacingStatesTableTableAnnotationComposer,
          $$DailyPacingStatesTableTableCreateCompanionBuilder,
          $$DailyPacingStatesTableTableUpdateCompanionBuilder,
          (
            DailyPacingStatesTableData,
            BaseReferences<
              _$AppDatabase,
              $DailyPacingStatesTableTable,
              DailyPacingStatesTableData
            >,
          ),
          DailyPacingStatesTableData,
          PrefetchHooks Function()
        > {
  $$DailyPacingStatesTableTableTableManager(
    _$AppDatabase db,
    $DailyPacingStatesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyPacingStatesTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$DailyPacingStatesTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DailyPacingStatesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<int> accumulatedSec = const Value.absent(),
                Value<int> continuousSec = const Value.absent(),
                Value<int> extraGrantedMinutes = const Value.absent(),
                Value<int> eyeRestBreaksTaken = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyPacingStatesTableCompanion(
                profileId: profileId,
                dateKey: dateKey,
                accumulatedSec: accumulatedSec,
                continuousSec: continuousSec,
                extraGrantedMinutes: extraGrantedMinutes,
                eyeRestBreaksTaken: eyeRestBreaksTaken,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String dateKey,
                Value<int> accumulatedSec = const Value.absent(),
                Value<int> continuousSec = const Value.absent(),
                Value<int> extraGrantedMinutes = const Value.absent(),
                Value<int> eyeRestBreaksTaken = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DailyPacingStatesTableCompanion.insert(
                profileId: profileId,
                dateKey: dateKey,
                accumulatedSec: accumulatedSec,
                continuousSec: continuousSec,
                extraGrantedMinutes: extraGrantedMinutes,
                eyeRestBreaksTaken: eyeRestBreaksTaken,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyPacingStatesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyPacingStatesTableTable,
      DailyPacingStatesTableData,
      $$DailyPacingStatesTableTableFilterComposer,
      $$DailyPacingStatesTableTableOrderingComposer,
      $$DailyPacingStatesTableTableAnnotationComposer,
      $$DailyPacingStatesTableTableCreateCompanionBuilder,
      $$DailyPacingStatesTableTableUpdateCompanionBuilder,
      (
        DailyPacingStatesTableData,
        BaseReferences<
          _$AppDatabase,
          $DailyPacingStatesTableTable,
          DailyPacingStatesTableData
        >,
      ),
      DailyPacingStatesTableData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ChildProfilesTableTableTableManager get childProfilesTable =>
      $$ChildProfilesTableTableTableManager(_db, _db.childProfilesTable);
  $$InstalledPacksTableTableTableManager get installedPacksTable =>
      $$InstalledPacksTableTableTableManager(_db, _db.installedPacksTable);
  $$KpMasteryTableTableTableManager get kpMasteryTable =>
      $$KpMasteryTableTableTableManager(_db, _db.kpMasteryTable);
  $$DungeonProgressTableTableTableManager get dungeonProgressTable =>
      $$DungeonProgressTableTableTableManager(_db, _db.dungeonProgressTable);
  $$CompanionStatesTableTableTableManager get companionStatesTable =>
      $$CompanionStatesTableTableTableManager(_db, _db.companionStatesTable);
  $$InventoryItemsTableTableTableManager get inventoryItemsTable =>
      $$InventoryItemsTableTableTableManager(_db, _db.inventoryItemsTable);
  $$StoryProgressTableTableTableManager get storyProgressTable =>
      $$StoryProgressTableTableTableManager(_db, _db.storyProgressTable);
  $$SessionLogsTableTableTableManager get sessionLogsTable =>
      $$SessionLogsTableTableTableManager(_db, _db.sessionLogsTable);
  $$MistakeRecordsTableTableTableManager get mistakeRecordsTable =>
      $$MistakeRecordsTableTableTableManager(_db, _db.mistakeRecordsTable);
  $$DailyQuestsTableTableTableManager get dailyQuestsTable =>
      $$DailyQuestsTableTableTableManager(_db, _db.dailyQuestsTable);
  $$ParentSettingsTableTableTableManager get parentSettingsTable =>
      $$ParentSettingsTableTableTableManager(_db, _db.parentSettingsTable);
  $$StreakStatesTableTableTableManager get streakStatesTable =>
      $$StreakStatesTableTableTableManager(_db, _db.streakStatesTable);
  $$ShopWeeklyPurchasesTableTableTableManager get shopWeeklyPurchasesTable =>
      $$ShopWeeklyPurchasesTableTableTableManager(
        _db,
        _db.shopWeeklyPurchasesTable,
      );
  $$DailyPacingStatesTableTableTableManager get dailyPacingStatesTable =>
      $$DailyPacingStatesTableTableTableManager(
        _db,
        _db.dailyPacingStatesTable,
      );
}
