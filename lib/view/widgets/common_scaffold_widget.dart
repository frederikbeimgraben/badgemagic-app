import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';

class CommonScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final Key? scaffoldKey;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  /// Shown below the title, for example tabs.
  final PreferredSizeWidget? bottom;

  /// Shown in place of the back button, which only pushed screens have.
  final Widget? leading;

  const CommonScaffold({
    super.key,
    required this.body,
    required this.title,
    this.scaffoldKey,
    this.actions,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
    this.bottom,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: colorSurface,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      appBar: AppBar(
        leading: leading,
        foregroundColor: colorOnPrimary,
        backgroundColor: colorPrimary,
        surfaceTintColor: colorTransparent,
        title: Text(
          title,
          style: const TextStyle(color: colorOnPrimary),
        ),
        actions: [
          Consumer<AnimationBadgeProvider>(
            builder: (context, animProvider, _) {
              if (!animProvider.isNgConnected) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.only(right: 12.w),
                child: Center(
                  child: Tooltip(
                      // Next to other buttons there is only room for the dot.
                      message: l10n.connected,
                      child: Container(
                        padding: EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12.r),
                          border:
                              Border.all(color: Colors.greenAccent, width: 1.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8.w,
                              height: 8.w,
                              decoration: const BoxDecoration(
                                color: Colors.greenAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (actions == null) ...[
                              SizedBox(width: 6.w),
                              Text(
                                l10n.connected,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      )),
                ),
              );
            },
          ),
          // Like the title, which would otherwise be pushed out.
          for (final action in actions ?? const <Widget>[])
            MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.34, child: action),
        ],
        bottom: bottom,
      ),
      body: SafeArea(
        top: false,
        child: body,
      ),
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
