import 'package:badgemagic/view/widgets/effect_tab.dart';
import 'package:badgemagic/view/widgets/motion_tab.dart';
import 'package:badgemagic/view/widgets/scenes_tab.dart';
import 'package:badgemagic/view/widgets/text_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class BadgeControlTabView extends StatelessWidget {
  final TabController controller;
  final VoidCallback onTextStyleChanged;
  final ValueChanged<int> onSceneSelected;
  final ValueChanged<String> onGifSelected;
  final VoidCallback onSceneStopped;
  final String? selectedGifPath;

  const BadgeControlTabView({
    super.key,
    required this.controller,
    required this.onTextStyleChanged,
    required this.onSceneSelected,
    required this.onGifSelected,
    required this.onSceneStopped,
    this.selectedGifPath,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
      child: TabBarView(
        physics: const NeverScrollableScrollPhysics(),
        controller: controller,
        children: [
          TextTab(onChanged: onTextStyleChanged),
          const MotionTab(),
          const EffectTab(),
          ScenesTab(
            onSceneSelected: onSceneSelected,
            onGifSelected: onGifSelected,
            onStopped: onSceneStopped,
            selectedGifPath: selectedGifPath,
          ),
        ],
      ),
    );
  }
}
