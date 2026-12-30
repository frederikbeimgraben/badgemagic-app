import 'package:badgemagic/providers/main_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

/// Makes the back button return to the Create page instead of leaving the app.
class BackToCreate extends StatelessWidget {
  final Widget child;

  const BackToCreate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) GetIt.instance<MainNavigation>().open(AppPage.create);
      },
      child: child,
    );
  }
}
