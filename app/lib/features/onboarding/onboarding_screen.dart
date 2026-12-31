import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/audio/audio_voice_service.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Zero-account child explorer onboarding screen:
/// - Preset kid-friendly nickname chips + custom input
/// - 4 custom vector explorer avatars
/// - Shanghai elementary Grades 1-5 selector
/// - Dynamic starter companion adoption from `pack.starterCompanions`
/// All buttons maintain >= 56dp kid-safe touch targets and landscape zero overflow.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static const List<String> presetNicknames = <String>[
    '星光小果',
    '小星',
    '朵朵',
    '乐乐',
    '果果',
    '奇奇',
  ];

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final TextEditingController _nicknameController = TextEditingController();
  String _selectedAvatarId = kExplorerAvatarOptions.first.avatarId;
  int _selectedGrade = 1;
  String? _selectedCompanionId;
  bool _isSubmitting = false;
  String? _validationHint;
  String? _submitErrorMessage;

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  void _selectPresetNickname(String nickname) {
    setState(() {
      _nicknameController.text = nickname;
      _validationHint = null;
      _submitErrorMessage = null;
    });
  }

  void _selectCompanion(
    CompanionDefinition companion,
    String packRoot,
  ) {
    setState(() {
      _selectedCompanionId = companion.companionId;
      _submitErrorMessage = null;
    });
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            companion.greetingVoice,
            packRootPath: packRoot,
          ),
    );
  }

  Future<void> _submitProfile(AppGameState gameState) async {
    if (_isSubmitting) {
      return;
    }
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      setState(() {
        _validationHint = '先点选一个可爱昵称，或者写上你的小名吧！';
      });
      return;
    }

    final starters = gameState.pack.starterCompanions;
    final companionId = _selectedCompanionId ??
        (starters.isNotEmpty ? starters.first.companionId : '');
    if (companionId.isEmpty) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _validationHint = null;
      _submitErrorMessage = null;
    });

    try {
      await ref.read(gameSessionControllerProvider.notifier).createProfile(
            nickname: nickname,
            avatarId: _selectedAvatarId,
            grade: _selectedGrade,
            companionId: companionId,
          );
    } catch (_) {
      unawaited(
        ref.read(audioVoiceServiceProvider).playSfx(
              SfxCue.gentleRetry,
              packRootPath: gameState.pack.packRoot,
            ),
      );
      if (mounted) {
        setState(() {
          _submitErrorMessage = '准备树叶小船时遇到一点小波动，请再点一次「开启冒险」试试哦！';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    if (gameState == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在准备冒险启航……')),
      );
    }

    final starters = gameState.pack.starterCompanions;
    final activeCompanion = starters.isEmpty
        ? null
        : starters.firstWhere(
            (c) => c.companionId == _selectedCompanionId,
            orElse: () => starters.first,
          );

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscapeWide = constraints.maxWidth >= 760;
            final compactHeight = constraints.maxHeight < 650;
            final outerPadding = compactHeight ? 14.0 : 20.0;

            return Padding(
              padding: EdgeInsets.all(outerPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildHeader(compact: compactHeight),
                  SizedBox(height: compactHeight ? 10 : 14),
                  Expanded(
                    child: isLandscapeWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                flex: 11,
                                child: _buildExplorerSetupCard(
                                  compact: compactHeight,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: 10,
                                child: _buildCompanionAdoptionCard(
                                  gameState: gameState,
                                  starters: starters,
                                  activeCompanion: activeCompanion,
                                  compact: compactHeight,
                                  expandPreview: true,
                                ),
                              ),
                            ],
                          )
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _buildExplorerSetupCard(compact: true),
                                const SizedBox(height: 14),
                                _buildCompanionAdoptionCard(
                                  gameState: gameState,
                                  starters: starters,
                                  activeCompanion: activeCompanion,
                                  compact: true,
                                  expandPreview: false,
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader({required bool compact}) {
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: StudyBuddyColors.starlightSoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 2,
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.auto_awesome_rounded,
                color: StudyBuddyColors.starlightDeep,
                size: 22,
              ),
              SizedBox(width: 6),
              Text(
                '欢迎来到星光群岛',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '不用注册账号，创建你的小小探险家并领养伙伴吧！',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 15 : 17,
              fontWeight: FontWeight.w700,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExplorerSetupCard({required bool compact}) {
    final gap = compact ? 10.0 : 14.0;
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '1. 给自己取个冒险昵称',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('onboarding_nickname_input'),
              controller: _nicknameController,
              maxLength: 12,
              onChanged: (_) {
                if (_validationHint != null || _submitErrorMessage != null) {
                  setState(() {
                    _validationHint = null;
                    _submitErrorMessage = null;
                  });
                }
              },
              decoration: const InputDecoration(
                hintText: '点选下面可爱昵称，或输入你的小名',
                counterText: '',
                prefixIcon: Icon(
                  Icons.edit_rounded,
                  color: StudyBuddyColors.forestEmerald,
                ),
              ),
            ),
            if (_validationHint != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                _validationHint!,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: StudyBuddyColors.gentleRetryText,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                for (final name in OnboardingScreen.presetNicknames)
                  TactileGameButton(
                    key: ValueKey<String>('preset_nickname_$name'),
                    onPressed: () => _selectPresetNickname(name),
                    minHeight: StudyBuddyColors.minButtonHeight,
                    // Keep all six presets on one line on a 1024 × 600 tablet,
                    // including the area reserved for Android system bars.
                    minWidth: compact ? 60 : 72,
                    borderRadius: 18,
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 10 : 14,
                      vertical: 10,
                    ),
                    backgroundColor: _nicknameController.text.trim() == name
                        ? StudyBuddyColors.starlightGold
                        : StudyBuddyColors.softParchment,
                    shadowColor: _nicknameController.text.trim() == name
                        ? StudyBuddyColors.starlightDeep
                        : StudyBuddyColors.warmSand,
                    foregroundColor: StudyBuddyColors.inkPrimary,
                    debounceDuration: Duration.zero,
                    child: Text(name, style: const TextStyle(fontSize: 15)),
                  ),
              ],
            ),
            SizedBox(height: gap),
            const Text(
              '2. 挑选探险家形象',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: <Widget>[
                for (final option in kExplorerAvatarOptions)
                  _buildAvatarTile(option, compact: compact),
              ],
            ),
            SizedBox(height: gap),
            Text(
              _selectedGrade == 1
                  ? '3. 选择所在年级（上海小学五·四制）'
                  : '3. ${_gradeLabel(_selectedGrade)}课程，开场后请家长安装',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                for (var g = 1; g <= 5; g++)
                  TactileGameButton(
                    key: ValueKey<String>('onboarding_grade_$g'),
                    onPressed: () => setState(() => _selectedGrade = g),
                    minHeight: StudyBuddyColors.minButtonHeight,
                    minWidth: 82,
                    borderRadius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    backgroundColor: _selectedGrade == g
                        ? StudyBuddyColors.forestEmerald
                        : StudyBuddyColors.softParchment,
                    shadowColor: _selectedGrade == g
                        ? StudyBuddyColors.forestDeep
                        : StudyBuddyColors.warmSand,
                    foregroundColor: _selectedGrade == g
                        ? Colors.white
                        : StudyBuddyColors.inkPrimary,
                    debounceDuration: Duration.zero,
                    child: Text(_gradeLabel(g)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarTile(
    ExplorerAvatarOption option, {
    required bool compact,
  }) {
    final selected = _selectedAvatarId == option.avatarId;
    return GestureDetector(
      key: ValueKey<String>('onboarding_avatar_${option.avatarId}'),
      onTap: () => setState(() => _selectedAvatarId = option.avatarId),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        constraints: const BoxConstraints(
          minWidth: 82,
          minHeight: StudyBuddyColors.minButtonHeight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? StudyBuddyColors.starlightSoft
              : StudyBuddyColors.creamCanvas,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? StudyBuddyColors.starlightGold
                : StudyBuddyColors.outlineWarm,
            width: selected ? 3 : 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExplorerAvatarIllustration(
              avatarId: option.avatarId,
              size: compact ? 48 : 56,
            ),
            const SizedBox(height: 4),
            Text(
              option.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanionAdoptionCard({
    required AppGameState gameState,
    required List<CompanionDefinition> starters,
    required CompanionDefinition? activeCompanion,
    required bool compact,
    required bool expandPreview,
  }) {
    Widget? previewCard;
    if (activeCompanion != null) {
      final previewInner = Container(
        padding: EdgeInsets.all(compact ? 12 : 16),
        decoration: BoxDecoration(
          color: StudyBuddyColors.creamCanvas,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: StudyBuddyColors.outlineWarm,
            width: 2,
          ),
        ),
        child: SingleChildScrollView(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              PackArtworkView(
                mediaRef: activeCompanion.visual,
                fallbackKey: activeCompanion.companionId,
                packRootPath: gameState.pack.packRoot,
                companionExpression: CompanionExpression.happy,
                width: compact ? 104 : 128,
                height: compact ? 104 : 128,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${activeCompanion.species} · ${activeCompanion.name}',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ),
                        VoiceSpeakerButton(
                          key: const ValueKey<String>(
                            'onboarding_companion_voice_btn',
                          ),
                          size: StudyBuddyColors.minButtonHeight,
                          onPressed: () {
                            unawaited(
                              ref.read(audioVoiceServiceProvider).speak(
                                    activeCompanion.greetingVoice,
                                    packRootPath: gameState.pack.packRoot,
                                  ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      activeCompanion.personality,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                    if (activeCompanion.petSkill != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.forestSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '专属技能「${activeCompanion.petSkill!.name}」：${activeCompanion.petSkill!.description}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: StudyBuddyColors.forestDeep,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      previewCard = expandPreview ? Expanded(child: previewInner) : previewInner;
    }

    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            '4. 领养你的初始学伴',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              for (final companion in starters)
                TactileGameButton(
                  key: ValueKey<String>(
                    'onboarding_companion_${companion.companionId}',
                  ),
                  onPressed: () =>
                      _selectCompanion(companion, gameState.pack.packRoot),
                  minHeight: StudyBuddyColors.minButtonHeight,
                  minWidth: 104,
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  backgroundColor:
                      activeCompanion?.companionId == companion.companionId
                          ? StudyBuddyColors.skyBlue
                          : StudyBuddyColors.softParchment,
                  shadowColor:
                      activeCompanion?.companionId == companion.companionId
                          ? StudyBuddyColors.skyDeep
                          : StudyBuddyColors.warmSand,
                  foregroundColor:
                      activeCompanion?.companionId == companion.companionId
                          ? Colors.white
                          : StudyBuddyColors.inkPrimary,
                  debounceDuration: Duration.zero,
                  child: Text('${companion.species}${companion.name}'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ?previewCard,
          if (_submitErrorMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            _buildSubmitErrorBanner(_submitErrorMessage!),
          ],
          const SizedBox(height: 12),
          TactileGameButton(
            key: const ValueKey<String>('onboarding_start_adventure_btn'),
            onPressed: _isSubmitting ? null : () => _submitProfile(gameState),
            minHeight: 62,
            backgroundColor: StudyBuddyColors.warmCoral,
            shadowColor: StudyBuddyColors.coralDeep,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.explore_rounded, size: 26),
                const SizedBox(width: 8),
                Text(
                  _isSubmitting ? '正在准备树叶小船……' : '开启冒险',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitErrorBanner(String message) {
    return Container(
      key: const ValueKey<String>('onboarding_submit_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.coralSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StudyBuddyColors.warmCoral, width: 2),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.refresh_rounded,
            color: StudyBuddyColors.coralDeep,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.coralDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _gradeLabel(int grade) {
    const names = <String>['一年级', '二年级', '三年级', '四年级', '五年级'];
    return names[(grade - 1).clamp(0, 4)];
  }
}
