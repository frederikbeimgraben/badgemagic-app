import 'dart:io';

import 'package:badgemagic/main.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/firmware_flash_state.dart';
import 'package:badgemagic/providers/firmware_update_ble.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/view/about_us_screen.dart';
import 'package:badgemagic/view/draw_badge_screen.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/save_badge_screen.dart';
import 'package:badgemagic/view/saved_clipart_screen.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:badgemagic/view/widgets/animated_badge.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:badgemagic/view/widgets/firmware_update_dialog.dart';
import 'package:badgemagic/view/widgets/save_badge_card.dart';
import 'package:badgemagic/view/widgets/save_badge_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import 'utils/app_harness.dart';

const _clipart = '[[1,0,1],[0,1,0],[1,0,1]]';

void main() {
  setUpApp();

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Finder destination(String label) =>
      find.widgetWithText(NavigationDestination, label);

  int selectedPage(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  testWidgets('The bottom bar switches pages and keeps the draft',
      (tester) async {
    await pumpMain(tester);
    final editor = tester.element(find.byType(BadgeTextInputField));
    images.getController().text = 'Draft';
    await settle(tester);
    expect(find.byType(BackButton), findsNothing);
    expect(find.byIcon(Icons.menu), findsNothing);

    await tapAndSettle(tester, destination('Library'));
    expect(find.byType(SaveBadgeScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await tapAndSettle(tester, destination('Settings'));
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(SaveBadgeScreen), findsNothing);
    await tapAndSettle(tester, destination('Create'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(images.getController().text, 'Draft');
    expect(tester.element(find.byType(BadgeTextInputField)), same(editor));
    await close(tester);
  });

  testWidgets('Leaving the editor takes the focus from its text field',
      (tester) async {
    await pumpMain(tester);
    await tapAndSettle(tester, find.byType(BadgeTextInputField));
    expect(tester.testTextInput.isVisible, isTrue);
    await tapAndSettle(tester, destination('Settings'));
    expect(tester.testTextInput.isVisible, isFalse);
    await close(tester);
  });

  testWidgets('Back returns to Create, then leaves the app', (tester) async {
    var hasLeft = false;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') hasLeft = true;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    File('${documents.path}/tag.json').writeAsStringSync(savedBadge);
    await pumpMain(tester);

    await tapAndSettle(tester, destination('Settings'));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(selectedPage(tester), AppPage.create.index);

    await tapAndSettle(tester, destination('Library'));
    await tester.longPress(find.byType(SaveBadgeCard));
    await settle(tester);
    expect(find.text('1 selected'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('1 selected'), findsNothing);
    expect(selectedPage(tester), AppPage.library.index);
    await tapAndSettle(tester, find.text('My emojis'));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(selectedPage(tester), AppPage.create.index);

    expect(hasLeft, isFalse);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(hasLeft, isTrue);
    await close(tester);
  });

  testWidgets('The Library remembers its tab and ends a selection',
      (tester) async {
    File('${documents.path}/tag.json').writeAsStringSync(savedBadge);
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Library'));
    await tester.longPress(find.byType(SaveBadgeCard));
    await settle(tester);
    await tapAndSettle(tester, find.text('My emojis'));
    expect(find.byType(SavedClipartScreen), findsOneWidget);
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('No emojis of your own yet'), findsOneWidget);

    await tapAndSettle(tester, destination('Create'));
    await tapAndSettle(tester, destination('Library'));
    expect(find.byType(SavedClipartScreen), findsOneWidget);
    await tapAndSettle(tester, find.text('Badges'));
    expect(find.byType(SaveBadgeCard), findsOneWidget);
    expect(find.text('1 selected'), findsNothing);
    await close(tester);
  });

  testWidgets('An emoji from the Library goes into the draft', (tester) async {
    File('${documents.path}/data_star_1.json').writeAsStringSync(_clipart);
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Library'));
    await tapAndSettle(tester, find.text('My emojis'));
    await tapAndSettle(tester, find.text('Add to Badge'));
    expect(selectedPage(tester), AppPage.create.index);
    expect(images.getController().text, contains('<<'));
    await close(tester);
  });

  testWidgets('An emoji with few rows can be edited', (tester) async {
    File('${documents.path}/data_star_1.json').writeAsStringSync(_clipart);
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Library'));
    await tapAndSettle(tester, find.text('My emojis'));
    await tapAndSettle(tester, find.byTooltip('Edit emoji'));
    expect(find.byType(DrawBadge), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('Draw opens from the Library and new emojis show up',
      (tester) async {
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Library'));
    await tapAndSettle(tester, find.text('My emojis'));
    await tapAndSettle(tester, find.text('Draw'));
    expect(find.byType(DrawBadge), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    images.clipartsCache['data_new_1.json'] = [
      [1, 0, 1]
    ];
    images.notify();
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.byType(DrawBadge), findsNothing);
    expect(find.text('Add to Badge'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Overwriting a badge shows it in the Library', (tester) async {
    File('${documents.path}/Hello.json').writeAsStringSync(savedBadge);
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Library'));
    await tapAndSettle(tester, find.text('My emojis'));
    await tapAndSettle(tester, destination('Create'));
    images.getController().text = 'Hello';
    await settle(tester);
    await tapAndSettle(tester, find.text('Save'));
    await tester.enterText(
        find.descendant(
            of: find.byType(SaveBadgeDialog), matching: find.byType(TextField)),
        'Hello');
    await tapAndSettle(
        tester,
        find.descendant(
            of: find.byType(SaveBadgeDialog), matching: find.text('Save')));
    await tapAndSettle(tester, find.text('Overwrite'));
    for (var i = 0;
        i < 50 && find.byType(SaveBadgeDialog).evaluate().isNotEmpty;
        i++) {
      await settle(tester);
    }
    expect(find.byType(SaveBadgeDialog), findsNothing);
    expect(selectedPage(tester), AppPage.library.index);
    expect(find.byType(SaveBadgeCard), findsOneWidget);
    expect(images.getController().text, 'Hello');
    await close(tester);
  });

  testWidgets('About opens from the end of the settings', (tester) async {
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Settings'));
    await tester.scrollUntilVisible(find.text('Privacy Policy'), 300,
        scrollable: find.byType(Scrollable).first);
    await settle(tester);
    for (final link in ['Buy Badge', 'Share App', 'Rate Us']) {
      expect(find.text(link), findsOneWidget);
    }
    await tapAndSettle(tester, find.text('About Us'));
    expect(find.byType(AboutUsScreen), findsOneWidget);
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.byType(SettingsScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('The tabs keep their space while a badge is connected',
      (tester) async {
    await pumpMain(tester);
    for (final (height, canStream) in [
      for (final canStream in [false, true])
        for (final height in [600.0, 684.0, 720.0, 770.0, 850.0, 900.0])
          (height, canStream)
    ]) {
      GetIt.instance<BadgeScanProvider>().setStreamingEnabled(canStream);
      tester.view.physicalSize = Size(360, height);
      await settle(tester);
      final badge = tester
          .element(find.byType(AnimationBadge))
          .read<AnimationBadgeProvider>();
      badge.setNgConnected(true,
          device: BleDevice(deviceId: 'badge', name: 'Badge'));
      await settle(tester);
      expect(find.byTooltip('Disconnect'), findsOneWidget);
      expect(tester.getSize(find.byType(TabBarView)).height,
          greaterThanOrEqualTo(200),
          reason: 'at $height, mirroring $canStream');
      badge.setNgConnected(false);
      await settle(tester);
    }
    await close(tester);
  });

  testWidgets('A firmware update over Bluetooth opens the settings',
      (tester) async {
    await pumpMain(tester);

    Future<void> chooseBluetooth() async {
      showDialog<void>(
        context:
            tester.element(find.byType(NavigationBar, skipOffstage: false)),
        builder: (_) => FirmwareUpdateDialog(
          version: '1',
          date: '',
          releaseAssets: const [],
          service: FirmwareUpdateService(),
          downloadUrl: '',
        ),
      );
      await settle(tester);
      await tapAndSettle(tester, find.text('Flash via BLE'));
      expect(find.byType(FirmwareUpdateDialog), findsNothing);
      expect(find.byType(SettingsScreen), findsOneWidget);
    }

    SharedPreferences.setMockInitialValues({'developer_mode': true});
    GetIt.instance<FirmwareFlashState>().setAvailableUpdate(
        {'version': '9.9', 'date': '', 'hasOtaFirmware': true});
    await chooseBluetooth();
    expect(selectedPage(tester), AppPage.settings.index);
    expect(find.text('Flash via BLE').hitTestable(), findsOneWidget);
    await tapAndSettle(tester, destination('Create'));

    // With another screen on top, back leads to that screen again.
    Navigator.of(tester.element(find.byType(NavigationBar)))
        .pushNamed('/drawBadge');
    await settle(tester);
    await chooseBluetooth();
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.byType(DrawBadge), findsOneWidget);
    await close(tester);
  });

  testWidgets('An update found while the settings are open can be started',
      (tester) async {
    await pumpMain(tester);
    await tapAndSettle(tester, destination('Settings'));
    GetIt.instance<FirmwareFlashState>()
      ..setAvailableUpdate(
          {'version': '9.9', 'date': '', 'hasOtaFirmware': true})
      ..requestShowUpdate();
    await settle(tester);
    expect(find.text('Flash via BLE').hitTestable(), findsOneWidget);
    expect(GetIt.instance<FirmwareFlashState>().showUpdate, isFalse);
    await close(tester);
  });

  testWidgets('Firmware progress is still shown after a look at another page',
      (tester) async {
    final flash = GetIt.instance<FirmwareFlashState>()
      ..setAvailableUpdate({'version': '9.9', 'date': '', 'changelog': ''})
      ..report('Writing 10%', progress: 0.1);
    await pumpMain(tester);
    Future<void> expectStatus(String status) async {
      await tapAndSettle(tester, destination('Settings'));
      await tester.scrollUntilVisible(find.text(status), 300,
          scrollable: find.byType(Scrollable).first);
    }

    await expectStatus('Writing 10%');

    await tapAndSettle(tester, destination('Create'));
    flash.report('Writing 60%', progress: 0.6);
    await expectStatus('Writing 60%');

    flash.finish();
    await settle(tester);
    expect(find.text('Writing 60%'), findsNothing);
    await close(tester);
  });

  test('An unknown stored language is ignored', () async {
    final service = GetIt.instance<LocalizationService>();
    final file = File('${documents.path}/.locale');
    file.writeAsStringSync('xx');
    expect(await service.loadSavedLocale(), isNull);
    file.writeAsStringSync('it');
    expect(await service.loadSavedLocale(), const Locale('it'));
  });

  testWidgets('A new language reaches every page', (tester) async {
    await pumpMain(tester);
    Set<String> texts() => {
          for (final text in tester.widgetList<Text>(find.byType(Text)))
            text.data ?? text.textSpan!.toPlainText(),
        };
    final english = texts();
    await tapAndSettle(tester, destination('Settings'));
    appLocale.value = const Locale('ru');
    await settle(tester);
    expect(destination('Настройки'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);

    await tapAndSettle(tester, destination('Создать'));
    final stale = texts().intersection(english);
    printOnFailure('$stale');
    // Names stay as they are.
    final names = {
      'Badge Magic',
      ...GetIt.instance<FontProvider>().availableFonts
    };
    expect(
        stale.where((text) => RegExp('[a-z]{3}').hasMatch(text)).toSet()
          ..removeAll(names),
        isEmpty);
    await close(tester);
  });
}
