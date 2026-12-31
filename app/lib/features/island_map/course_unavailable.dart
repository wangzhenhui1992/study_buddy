import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/theme/theme.dart';

/// A locally bookmarked route can outlive either its pack or its permissions.
class CourseUnavailable extends StatelessWidget {
  const CourseUnavailable({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('course_unavailable'),
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.map_rounded,
              size: 56,
              color: StudyBuddyColors.forestDeep,
            ),
            const SizedBox(height: 12),
            Text('这次先去别处探险吧', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 18),
            TactileGameButton(
              key: const ValueKey('course_unavailable_back'),
              onPressed: () => context.go('/island'),
              child: const Text('返回地图'),
            ),
          ],
        ),
      ),
    );
  }
}
