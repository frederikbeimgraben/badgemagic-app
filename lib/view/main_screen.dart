import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/library_screen.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:badgemagic/view/widgets/back_to_create.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

/// The first screen, with the bottom bar that switches between the pages.
class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  void _open(int index) {
    // The hidden editor must not keep the keyboard.
    FocusManager.instance.primaryFocus?.unfocus();
    GetIt.instance<MainNavigation>().open(AppPage.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final navigation = GetIt.instance<MainNavigation>();
    return ListenableBuilder(
      listenable: navigation,
      builder: (context, _) {
        final page = navigation.page;
        return Scaffold(
          backgroundColor: colorSurface,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // The editor stays alive, because it holds the draft and an
              // open connection to a badge.
              Offstage(
                offstage: page != AppPage.create,
                child: ExcludeFocus(
                  excluding: page != AppPage.create,
                  child: const HomeScreen(),
                ),
              ),
              if (page == AppPage.library) const LibraryScreen(),
              if (page == AppPage.settings)
                const BackToCreate(child: SettingsScreen()),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            height: 64,
            backgroundColor: colorSurface,
            indicatorColor: colorPrimary.withValues(alpha: 0.12),
            selectedIndex: page.index,
            onDestinationSelected: _open,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.edit_outlined),
                selectedIcon: const Icon(Icons.edit, color: colorPrimary),
                label: l10n.create,
              ),
              NavigationDestination(
                icon: const Icon(Icons.collections_bookmark_outlined),
                selectedIcon:
                    const Icon(Icons.collections_bookmark, color: colorPrimary),
                label: l10n.library,
              ),
              NavigationDestination(
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings, color: colorPrimary),
                label: l10n.settings,
              ),
            ],
          ),
        );
      },
    );
  }
}
