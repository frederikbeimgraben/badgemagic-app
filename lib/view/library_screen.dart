import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/view/save_badge_screen.dart';
import 'package:badgemagic/view/saved_clipart_screen.dart';
import 'package:badgemagic/view/widgets/back_to_create.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

/// Everything the user has saved: badges and emojis they drew.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  final _navigation = GetIt.instance<MainNavigation>();
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: LibraryTab.values.length,
      initialIndex: _navigation.libraryTab.index,
      vsync: this,
    );
    _navigation.addListener(_showChosenTab);
  }

  @override
  void dispose() {
    _navigation.removeListener(_showChosenTab);
    _tabController.dispose();
    super.dispose();
  }

  void _showChosenTab() {
    setState(() => _tabController.index = _navigation.libraryTab.index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tabs = TabBar(
      controller: _tabController,
      onTap: (index) => _navigation.open(AppPage.library,
          libraryTab: LibraryTab.values[index]),
      labelColor: colorOnPrimary,
      labelStyle: const TextStyle(fontWeight: FontWeight.bold),
      unselectedLabelColor: colorOnPrimary.withValues(alpha: 0.8),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal),
      indicatorColor: colorOnPrimary,
      // Away from the edge, where it would melt into the white page.
      indicatorPadding: const EdgeInsets.only(bottom: 6),
      dividerColor: colorTransparent,
      tabs: [Tab(text: l10n.badges), Tab(text: l10n.myEmojis)],
    );
    return switch (_navigation.libraryTab) {
      LibraryTab.badges => SaveBadgeScreen(tabs: tabs),
      LibraryTab.emojis => BackToCreate(child: SavedClipartScreen(tabs: tabs)),
    };
  }
}
