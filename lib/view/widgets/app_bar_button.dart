import 'package:badgemagic/constants.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

/// An outlined button with a text label for the app bar.
class AppBarButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const AppBarButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(end: 8.w),
      child: Center(
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: colorOnPrimary,
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            minimumSize: const Size(0, 36),
            side: const BorderSide(color: colorOnPrimary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.small.r),
            ),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}
