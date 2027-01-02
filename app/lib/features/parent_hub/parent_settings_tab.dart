import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../domain/pacing/pacing.dart';
import '../../domain/quests/quests.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'parent_voice_check.dart';

/// Tab 1 of [ParentHubScreen]: offline learning scope, pacing thresholds,
/// daily quest target, audio toggles, and salted SHA-256 4-digit PIN editor.
class ParentSettingsTab extends ConsumerStatefulWidget {
  const ParentSettingsTab({
    super.key,
    required this.gameState,
  });

  final AppGameState gameState;

  @override
  ConsumerState<ParentSettingsTab> createState() => _ParentSettingsTabState();
}

class _ParentSettingsTabState extends ConsumerState<ParentSettingsTab> {
  static const List<String> _kAllSubjects = <String>[
    'chinese',
    'math',
    'english',
    'literacy',
  ];

  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _pinConfirmController = TextEditingController();

  late int _selectedGrade;
  late String _selectedSemester;
  late Set<String> _enabledSubjects;
  late int _dailyLimitMinutes;
  late int _eyeRestIntervalMinutes;
  late int _dailyQuestTarget;
  late bool _bgmEnabled;
  late bool _sfxEnabled;
  late bool _voiceAutoPlay;
  bool _clearPinRequested = false;

  bool _isSaving = false;
  String? _statusMessage;
  bool _statusIsError = false;
  String? _syncedProfileSignature;

  @override
  void initState() {
    super.initState();
    _loadFromGameState(widget.gameState);
  }

  @override
  void didUpdateWidget(covariant ParentSettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSig = _signatureFor(widget.gameState);
    if (nextSig != _syncedProfileSignature && !_isSaving) {
      _loadFromGameState(widget.gameState);
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    _pinConfirmController.dispose();
    super.dispose();
  }

  String _signatureFor(AppGameState gs) {
    final p = gs.profile;
    final s = gs.settings;
    return '${p?.id}:${p?.grade}:${p?.semester}:${s?.updatedAt}:${s?.pinHash}';
  }

  void _loadFromGameState(AppGameState gs) {
    final profile = gs.profile;
    final settings = gs.settings;
    _selectedGrade = (profile?.grade ?? 1).clamp(1, 5);
    _selectedSemester = profile?.semester == 's2' ? 's2' : 's1';
    final rawSubjects = settings?.enabledSubjects ?? _kAllSubjects;
    _enabledSubjects = rawSubjects
        .where(_kAllSubjects.contains)
        .toSet();
    if (_enabledSubjects.isEmpty) {
      _enabledSubjects = <String>{'math'};
    }
    _dailyLimitMinutes = (settings?.dailyLimitMinutes ??
            PacingController.kDefaultDailyLimitMinutes)
        .clamp(
      PacingController.kMinDailyLimitMinutes,
      PacingController.kMaxDailyLimitMinutes,
    );
    _eyeRestIntervalMinutes = (settings?.eyeRestIntervalMinutes ??
            PacingController.kDefaultEyeRestIntervalMinutes)
        .clamp(
      PacingController.kMinEyeRestIntervalMinutes,
      PacingController.kMaxEyeRestIntervalMinutes,
    );
    _dailyQuestTarget = (settings?.dailyQuestTarget ?? 3).clamp(
      QuestBoardEngine.kMinDailyQuests,
      QuestBoardEngine.kMaxDailyQuests,
    );
    _bgmEnabled = settings?.bgmEnabled ?? true;
    _sfxEnabled = settings?.sfxEnabled ?? true;
    _voiceAutoPlay = settings?.voiceAutoPlay ?? true;
    _clearPinRequested = false;
    _syncedProfileSignature = _signatureFor(gs);
  }

  void _toggleSubject(String subject) {
    setState(() {
      if (_enabledSubjects.contains(subject)) {
        if (_enabledSubjects.length <= 1) {
          _statusMessage = '至少需要保留 1 门启蒙学科，不能全部关闭哦。';
          _statusIsError = true;
          return;
        }
        _enabledSubjects.remove(subject);
      } else {
        _enabledSubjects.add(subject);
      }
      _statusMessage = null;
    });
  }

  Future<void> _handleSave() async {
    if (_isSaving) {
      return;
    }
    final profile = widget.gameState.profile;
    if (profile == null) {
      return;
    }

    final gateService = ref.read(parentGateServiceProvider);
    final newPin = _pinController.text.trim();
    final confirmPin = _pinConfirmController.text.trim();

    String? nextPinHash;
    var clearPinHash = false;

    if (newPin.isNotEmpty || confirmPin.isNotEmpty) {
      if (!gateService.isValidPinFormat(newPin)) {
        setState(() {
          _statusMessage = '家长 PIN 码必须为 4 位数字（例如 2580）。';
          _statusIsError = true;
        });
        return;
      }
      if (newPin != confirmPin) {
        setState(() {
          _statusMessage = '两次输入的 4 位 PIN 码不一致，请重新核对。';
          _statusIsError = true;
        });
        return;
      }
      // Always hash with random 128-bit salt + SHA-256; never store plaintext.
      nextPinHash = gateService.hashPin(newPin);
      clearPinHash = false;
    } else if (_clearPinRequested) {
      clearPinHash = true;
    }

    final orderedSubjects = <String>[
      for (final s in _kAllSubjects)
        if (_enabledSubjects.contains(s)) s,
    ];

    final baseSettings = widget.gameState.settings ??
        ParentSettingsRecord(
          profileId: profile.id,
          updatedAt: ref.read(clockProvider)(),
        );

    final updatedSettings = baseSettings.copyWith(
      pinHash: nextPinHash,
      clearPinHash: clearPinHash,
      enabledGrades: <int>[_selectedGrade],
      enabledSubjects: orderedSubjects,
      dailyLimitMinutes: _dailyLimitMinutes,
      eyeRestIntervalMinutes: _eyeRestIntervalMinutes,
      dailyQuestTarget: _dailyQuestTarget,
      bgmEnabled: _bgmEnabled,
      sfxEnabled: _sfxEnabled,
      voiceAutoPlay: _voiceAutoPlay,
    );

    setState(() {
      _isSaving = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      await ref.read(gameSessionControllerProvider.notifier).saveParentSettings(
            updatedSettings,
            grade: _selectedGrade,
            semester: _selectedSemester,
          );
      if (!mounted) {
        return;
      }
      _pinController.clear();
      _pinConfirmController.clear();
      setState(() {
        _clearPinRequested = false;
        _statusMessage = '家长配置已保存并立即生效！';
        _statusIsError = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = '保存设置时遇到一点小状况，请重试：$error';
        _statusIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gateService = ref.watch(parentGateServiceProvider);
    final hasConfiguredPin =
        gateService.hasConfiguredPin(widget.gameState.settings?.pinHash);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        return SingleChildScrollView(
          key: const ValueKey<String>('parent_settings_scroll'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_statusMessage != null) ...<Widget>[
                _buildStatusBanner(_statusMessage!, isError: _statusIsError),
                const SizedBox(height: 14),
              ],
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 11,
                      child: Column(
                        children: <Widget>[
                          _buildScopeCard(),
                          const SizedBox(height: 16),
                          _buildPacingAndQuestCard(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 9,
                      child: Column(
                        children: <Widget>[
                          _buildAudioCard(),
                          const SizedBox(height: 16),
                          _buildPinSecurityCard(
                            hasConfiguredPin: hasConfiguredPin,
                          ),
                          const SizedBox(height: 16),
                          _buildSaveFooter(),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildScopeCard(),
                    const SizedBox(height: 16),
                    _buildPacingAndQuestCard(),
                    const SizedBox(height: 16),
                    _buildAudioCard(),
                    const SizedBox(height: 16),
                    _buildPinSecurityCard(hasConfiguredPin: hasConfiguredPin),
                    const SizedBox(height: 16),
                    _buildSaveFooter(),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusBanner(String message, {required bool isError}) {
    return Container(
      key: const ValueKey<String>('parent_settings_status_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isError
            ? StudyBuddyColors.gentleRetryBg
            : StudyBuddyColors.forestSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isError
              ? StudyBuddyColors.gentleRetryBorder
              : StudyBuddyColors.forestLeaf,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isError
                ? Icons.info_outline_rounded
                : Icons.check_circle_rounded,
            color: isError
                ? StudyBuddyColors.gentleRetryText
                : StudyBuddyColors.forestEmerald,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: isError
                    ? StudyBuddyColors.gentleRetryText
                    : StudyBuddyColors.forestDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: StudyBuddyColors.outlineWarm,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: StudyBuddyColors.forestSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: StudyBuddyColors.forestEmerald, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildScopeCard() {
    const gradeLabels = <int, String>{
      1: '一年级',
      2: '二年级',
      3: '三年级',
      4: '四年级',
      5: '五年级',
    };

    return _buildSectionCard(
      icon: Icons.school_rounded,
      title: '当前学习范围（沪教版五·四制）',
      subtitle: '调整孩子当前年级、学期与启用的探索学科（至少保留 1 科）',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '年级与学期',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final grade in gradeLabels.keys)
                _buildChoicePill(
                  key: ValueKey<String>('parent_grade_$grade'),
                  label: gradeLabels[grade]!,
                  selected: _selectedGrade == grade,
                  onTap: () {
                    setState(() {
                      _selectedGrade = grade;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _buildChoicePill(
                  key: const ValueKey<String>('parent_semester_s1'),
                  label: '上学期（S1）',
                  selected: _selectedSemester == 's1',
                  onTap: () => setState(() => _selectedSemester = 's1'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildChoicePill(
                  key: const ValueKey<String>('parent_semester_s2'),
                  label: '下学期（S2）',
                  selected: _selectedSemester == 's2',
                  onTap: () => setState(() => _selectedSemester = 's2'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '启用学科',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              for (final subject in _kAllSubjects)
                _buildSubjectToggle(subject),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectToggle(String subject) {
    final meta = CurriculumMetadataStyle.subjectMeta(subject);
    final selected = _enabledSubjects.contains(subject);
    return InkWell(
      key: ValueKey<String>('parent_subject_$subject'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => _toggleSubject(subject),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? meta.softBgColor : StudyBuddyColors.creamCanvas,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? meta.accentColor : StudyBuddyColors.outlineWarm,
            width: selected ? 2.2 : 1.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              meta.icon,
              size: 20,
              color: selected ? meta.accentColor : StudyBuddyColors.inkSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              meta.label,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? StudyBuddyColors.inkPrimary
                    : StudyBuddyColors.inkSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: selected ? meta.accentColor : StudyBuddyColors.outlineWarm,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPacingAndQuestCard() {
    return _buildSectionCard(
      icon: Icons.visibility_rounded,
      title: '护眼节奏与每日任务目标',
      subtitle: '保护视力与专注节奏，达每日上限后允许体面打完当前关',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildSliderRow(
            label: '每日学习时长上限',
            valueText: '$_dailyLimitMinutes 分钟',
            valueKey: const ValueKey<String>('parent_daily_limit_value'),
            sliderKey: const ValueKey<String>('parent_daily_limit_slider'),
            minusKey: const ValueKey<String>('parent_daily_limit_minus_btn'),
            plusKey: const ValueKey<String>('parent_daily_limit_plus_btn'),
            value: _dailyLimitMinutes,
            min: PacingController.kMinDailyLimitMinutes,
            max: PacingController.kMaxDailyLimitMinutes,
            step: 5,
            onChanged: (next) => setState(() => _dailyLimitMinutes = next),
          ),
          const SizedBox(height: 14),
          _buildSliderRow(
            label: '护眼远眺提醒间隔',
            valueText: '$_eyeRestIntervalMinutes 分钟',
            valueKey: const ValueKey<String>('parent_eye_rest_value'),
            sliderKey: const ValueKey<String>('parent_eye_rest_slider'),
            minusKey: const ValueKey<String>('parent_eye_rest_minus_btn'),
            plusKey: const ValueKey<String>('parent_eye_rest_plus_btn'),
            value: _eyeRestIntervalMinutes,
            min: PacingController.kMinEyeRestIntervalMinutes,
            max: PacingController.kMaxEyeRestIntervalMinutes,
            step: 5,
            onChanged: (next) => setState(() => _eyeRestIntervalMinutes = next),
          ),
          const SizedBox(height: 14),
          const Text(
            '每日轻量任务数量（3–5 项）',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (var count = QuestBoardEngine.kMinDailyQuests;
                  count <= QuestBoardEngine.kMaxDailyQuests;
                  count++) ...<Widget>[
                Expanded(
                  child: _buildChoicePill(
                    key: ValueKey<String>('parent_quest_target_$count'),
                    label: '$count 项任务',
                    selected: _dailyQuestTarget == count,
                    onTap: () => setState(() => _dailyQuestTarget = count),
                  ),
                ),
                if (count < QuestBoardEngine.kMaxDailyQuests)
                  const SizedBox(width: 10),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSliderRow({
    required String label,
    required String valueText,
    required Key valueKey,
    required Key sliderKey,
    required Key minusKey,
    required Key plusKey,
    required int value,
    required int min,
    required int max,
    required int step,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: StudyBuddyColors.forestSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                valueText,
                key: valueKey,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.forestDeep,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            IconButton.filledTonal(
              key: minusKey,
              onPressed: value > min
                  ? () => onChanged((value - step).clamp(min, max))
                  : null,
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: StudyBuddyColors.softParchment,
                foregroundColor: StudyBuddyColors.inkPrimary,
              ),
              icon: const Icon(Icons.remove_rounded),
            ),
            Expanded(
              child: Slider(
                key: sliderKey,
                value: value.toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: (max - min) ~/ step,
                activeColor: StudyBuddyColors.forestEmerald,
                inactiveColor: StudyBuddyColors.warmSand,
                onChanged: (raw) => onChanged(raw.round().clamp(min, max)),
              ),
            ),
            IconButton.filledTonal(
              key: plusKey,
              onPressed: value < max
                  ? () => onChanged((value + step).clamp(min, max))
                  : null,
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: StudyBuddyColors.softParchment,
                foregroundColor: StudyBuddyColors.inkPrimary,
              ),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAudioCard() {
    return _buildSectionCard(
      icon: Icons.volume_up_rounded,
      title: '声音与朗读',
      subtitle: '开关调整后请点「保存设置」。试听随时可用。',
      child: Column(
        children: <Widget>[
          _buildSwitchRow(
            switchKey: const ValueKey<String>('parent_toggle_bgm'),
            icon: Icons.music_note_rounded,
            title: '背景轻音乐（BGM）',
            subtitle: '朗读语音时自动压低背景音量保护听力',
            value: _bgmEnabled,
            onChanged: (v) => setState(() => _bgmEnabled = v),
          ),
          const Divider(height: 16, color: StudyBuddyColors.outlineWarm),
          _buildSwitchRow(
            switchKey: const ValueKey<String>('parent_toggle_sfx'),
            icon: Icons.notifications_active_rounded,
            title: '温润互动音效（SFX）',
            subtitle: '按键、答对与敲锤锻造时的柔和木琴/星光音效',
            value: _sfxEnabled,
            onChanged: (v) => setState(() => _sfxEnabled = v),
          ),
          const Divider(height: 16, color: StudyBuddyColors.outlineWarm),
          _buildSwitchRow(
            switchKey: const ValueKey<String>('parent_toggle_voice_autoplay'),
            icon: Icons.record_voice_over_rounded,
            title: '自动朗读',
            subtitle: '自动读题、讲故事和提醒休息。关闭后仍可点小喇叭。',
            value: _voiceAutoPlay,
            onChanged: (v) => setState(() => _voiceAutoPlay = v),
          ),
          const ParentVoiceCheck(),
        ],
      ),
    );
  }

  Widget _buildSwitchRow({
    required Key switchKey,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: <Widget>[
        Icon(icon, color: StudyBuddyColors.forestEmerald, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: StudyBuddyColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        Switch(
          key: switchKey,
          value: value,
          activeTrackColor: StudyBuddyColors.forestLeaf,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildPinSecurityCard({required bool hasConfiguredPin}) {
    return _buildSectionCard(
      icon: Icons.lock_rounded,
      title: '家长门禁 4 位 PIN 码',
      subtitle: '本地加盐 SHA-256 哈希存储，绝不保存明文；忘码可随时改用算式验证',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: hasConfiguredPin && !_clearPinRequested
                  ? StudyBuddyColors.forestSoft
                  : StudyBuddyColors.softParchment,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  hasConfiguredPin && !_clearPinRequested
                      ? Icons.verified_user_rounded
                      : Icons.calculate_rounded,
                  size: 18,
                  color: hasConfiguredPin && !_clearPinRequested
                      ? StudyBuddyColors.forestDeep
                      : StudyBuddyColors.barkBrown,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _clearPinRequested
                        ? '将在点击保存后清除 PIN（恢复数学算式验证）'
                        : hasConfiguredPin
                            ? '当前状态：已启用 4 位加盐哈希 PIN 保护'
                            : '当前状态：未设 PIN（默认使用两位数乘除算式验证）',
                    key: const ValueKey<String>('parent_pin_status_text'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const ValueKey<String>('parent_pin_input'),
                  controller: _pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: InputDecoration(
                    labelText: hasConfiguredPin ? '修改 4 位新 PIN' : '设置 4 位 PIN',
                    hintText: '如 2580',
                  ),
                  onChanged: (_) {
                    if (_clearPinRequested) {
                      setState(() => _clearPinRequested = false);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const ValueKey<String>('parent_pin_confirm_input'),
                  controller: _pinConfirmController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: const InputDecoration(
                    labelText: '再次确认 PIN',
                    hintText: '重复 4 位数字',
                  ),
                ),
              ),
            ],
          ),
          if (hasConfiguredPin) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey<String>('parent_pin_clear_btn'),
              onPressed: () {
                _pinController.clear();
                _pinConfirmController.clear();
                setState(() {
                  _clearPinRequested = !_clearPinRequested;
                });
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: StudyBuddyColors.coralDeep,
                side: const BorderSide(
                  color: StudyBuddyColors.warmCoral,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: Icon(
                _clearPinRequested
                    ? Icons.undo_rounded
                    : Icons.delete_outline_rounded,
                size: 18,
              ),
              label: Text(
                _clearPinRequested ? '取消清除 PIN' : '清除 4 位 PIN（改用算式）',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSaveFooter() {
    return SizedBox(
      width: double.infinity,
      child: TactileGameButton(
        key: const ValueKey<String>('parent_settings_save_btn'),
        onPressed: _isSaving ? null : _handleSave,
        minHeight: StudyBuddyColors.minButtonHeight,
        backgroundColor: StudyBuddyColors.forestEmerald,
        shadowColor: StudyBuddyColors.forestDeep,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              _isSaving ? Icons.hourglass_top_rounded : Icons.save_rounded,
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(_isSaving ? '正在保存配置...' : '保存设置'),
          ],
        ),
      ),
    );
  }

  Widget _buildChoicePill({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? StudyBuddyColors.forestEmerald
              : StudyBuddyColors.creamCanvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? StudyBuddyColors.forestDeep
                : StudyBuddyColors.outlineWarm,
            width: selected ? 2.2 : 1.6,
          ),
        ),
        child: Center(
          // Size grade choices to their labels inside Wrap. Full-width pills
          // would push the semester controls below the compact two-row header.
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : StudyBuddyColors.inkPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
