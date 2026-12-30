import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';

class AniContainer extends StatefulWidget {
  final String animation;
  final String animationName;
  final int index;

  const AniContainer({
    super.key,
    required this.animation,
    required this.animationName,
    required this.index,
  });

  @override
  State<AniContainer> createState() => _AniContainerState();
}

class _AniContainerState extends State<AniContainer> {
  BadgeAnimation? badgeAnimation;

  @override
  void initState() {
    badgeAnimation = animationMap[widget.index];
    super.initState();
  }

  void _select(AnimationBadgeProvider animationCardState) {
    final imageProvider =
        Provider.of<InlineImageProvider>(context, listen: false);
    final textController = imageProvider.getController();

    if (animationCardState.isSceneActive) imageProvider.restoreText();
    final currentIndex = animationCardState.getAnimationIndex();

    if (currentIndex == 5 && widget.index != 5) {
      imageProvider.savedMultiFrameText = textController.text;

      int activeIndex = 0;
      final parts = textController.text.split('|');
      final cursorPosition = textController.selection.isValid
          ? textController.selection.baseOffset
          : textController.text.length;

      int currentPos = 0;
      for (int i = 0; i < parts.length; i++) {
        currentPos += parts[i].length + 1;
        if (cursorPosition < currentPos) {
          activeIndex = i;
          break;
        }
      }
      imageProvider.savedActiveFrameIndex = activeIndex;

      if (parts.isNotEmpty) {
        textController.text = parts[activeIndex];
      }

      imageProvider.activeFrameController = null;
    } else if (currentIndex != 5 && widget.index == 5) {
      if (imageProvider.savedMultiFrameText != null) {
        List<String> parts = imageProvider.savedMultiFrameText!.split('|');
        int activeIndex = imageProvider.savedActiveFrameIndex ?? 0;

        if (activeIndex < parts.length) {
          parts[activeIndex] = textController.text;
        } else if (parts.isEmpty) {
          parts = [textController.text];
        }

        textController.text = parts.join('|');

        imageProvider.savedMultiFrameText = null;
        imageProvider.savedActiveFrameIndex = null;
      }
    }

    animationCardState.setAnimationMode(badgeAnimation);
  }

  @override
  Widget build(BuildContext context) {
    AnimationBadgeProvider animationCardState =
        Provider.of<AnimationBadgeProvider>(context);
    final isActive = animationCardState.isAnimationActive(badgeAnimation);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 5.w, vertical: 4.h),
      height: 65.h,
      child: Semantics(
        button: true,
        selected: isActive,
        label: widget.animationName,
        excludeSemantics: true,
        onTap: () => _select(animationCardState),
        child: GestureDetector(
          onTap: () => _select(animationCardState),
          child: Card(
            surfaceTintColor: colorSurface,
            color: isActive ? colorPrimaryDark : drawerHeaderTitle,
            elevation: 5,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Image.asset(
                    widget.animation,
                    fit: BoxFit.fill,
                    color: isActive ? colorOnPrimary : null,
                    colorBlendMode: isActive ? BlendMode.srcIn : null,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: Text(
                    widget.animationName,
                    style: TextStyle(
                      fontSize: 9.sp,
                      color: isActive ? colorOnPrimary : colorOnSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
