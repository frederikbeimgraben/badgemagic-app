import 'package:flutter/foundation.dart';

/// The pages of the bottom bar, in the order they are shown.
enum AppPage { create, library, settings }

/// The tabs of the Library, in the order they are shown.
enum LibraryTab { badges, emojis }

/// Decides which page of the bottom bar is shown, also from dialogs.
class MainNavigation extends ChangeNotifier {
  AppPage get page => _page;
  AppPage _page = AppPage.create;

  LibraryTab get libraryTab => _libraryTab;
  LibraryTab _libraryTab = LibraryTab.badges;

  void open(AppPage page, {LibraryTab? libraryTab}) {
    if (page == _page && (libraryTab ?? _libraryTab) == _libraryTab) return;
    _page = page;
    _libraryTab = libraryTab ?? _libraryTab;
    notifyListeners();
  }
}
