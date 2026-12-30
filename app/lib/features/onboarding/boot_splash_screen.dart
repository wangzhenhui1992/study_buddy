import 'package:material_ui/material_ui.dart';

import '../../domain/pack_models/common_models.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Warm cream picture-book splash displayed while loading the offline content
/// pack and local storage bundle.
class BootSplashScreen extends StatelessWidget {
  const BootSplashScreen({
    super.key,
    this.errorMessage,
    this.onRetry,
  });

  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const CompanionIllustration(
                  companionId: 'cmp.mili_fox',
                  expression: CompanionExpression.happy,
                  size: 136,
                ),
                const SizedBox(height: 16),
                Text(
                  '学伴冒险 · 星光群岛',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                if (errorMessage == null) ...<Widget>[
                  Text(
                    '正在打开你的离线冒险绘本……',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: StudyBuddyColors.inkSecondary,
                        ),
                  ),
                ] else ...<Widget>[
                  Text(
                    errorMessage!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: StudyBuddyColors.gentleRetryText,
                        ),
                  ),
                  if (onRetry != null) ...<Widget>[
                    const SizedBox(height: 16),
                    TactileGameButton(
                      onPressed: onRetry,
                      child: const Text('重新加载'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
