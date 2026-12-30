import 'dart:io';

import 'package:badgemagic/main.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/firmware_flash_state.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import 'utils/app_harness.dart';

/// Replaces the test font, whose letters are all as wide as they are high.
Future<void> _loadRoboto() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      final bytes = File('$fonts/Roboto-$weight.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

class _NoBle extends UniversalBlePlatform {
  @override
  Future<void> disconnect(String deviceId) async =>
      updateConnection(deviceId, false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpApp();
  setUpAll(_loadRoboto);

  for (final (size, isConnected) in [
    for (final size in const [Size(360, 740), Size(412, 915), Size(480, 1000)])
      for (final isConnected in [false, true]) (size, isConnected)
  ]) {
    testWidgets(
        'all pages fit in Russian at double size ($size, connected: $isConnected)',
        (tester) async {
      File('${documents.path}/Name tag.json').writeAsStringSync(savedBadge);
      File('${documents.path}/data_star_1.json')
          .writeAsStringSync('[[1,0,1],[0,1,0],[1,0,1]]');
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      UniversalBle.setInstance(_NoBle());
      SharedPreferences.setMockInitialValues({'developer_mode': true});
      GetIt.instance<FirmwareFlashState>().setAvailableUpdate({
        'version': '9.9',
        'date': '2026-01-01',
        'hasUsbFirmware': true,
        'hasOtaFirmware': true
      });
      await pumpMain(tester);
      tester.view.physicalSize = size;
      await GetIt.instance<LocalizationService>().init(const Locale('ru'));
      appLocale.value = const Locale('ru');
      if (isConnected) {
        tester
            .element(find.byType(BadgeTextInputField))
            .read<AnimationBadgeProvider>()
            .setNgConnected(true,
                device: BleDevice(deviceId: 'badge', name: 'Badge'));
      }
      await settle(tester);
      expect(find.text('Библиотека'), findsOneWidget);
      expect(tester.getSize(find.byType(TabBarView)).height,
          greaterThanOrEqualTo(200));

      // Anything that does not fit fails the test.
      final pages = GetIt.instance<MainNavigation>();
      for (final tab in LibraryTab.values) {
        pages.open(AppPage.library, libraryTab: tab);
        await settle(tester);
      }
      pages.open(AppPage.settings);
      await settle(tester);
      await tester.scrollUntilVisible(
          find.text('Политика конфиденциальности'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
