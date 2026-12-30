import 'dart:io';

import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/main.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

const savedBadge =
    '{"messages":[{"text":["00386CC6C6FEC6C6C6C600"],"flash":false,'
    '"marquee":false,"speed":"0x70","mode":"0x04","invert":false}]}';

late InlineImageProvider images;
late Directory documents;

/// Gives every test its own services, preferences and documents folder.
void setUpApp() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('badge_app');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (_) async => documents.path);
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    images = GetIt.instance<InlineImageProvider>();
  });

  tearDown(() async {
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });
}

/// Lets real file access and the fake clock move on together.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpApp(WidgetTester tester, Widget home) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 1600);
  addTearDown(tester.view.reset);
  await tester.runAsync(images.generateImageCache);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<InlineImageProvider>.value(value: images),
        ChangeNotifierProvider<FontProvider>.value(
            value: GetIt.instance<FontProvider>()),
        ChangeNotifierProvider<BadgeScanProvider>.value(
            value: GetIt.instance<BadgeScanProvider>()),
        ChangeNotifierProvider(create: (_) => AnimationBadgeProvider()),
        ChangeNotifierProvider(create: (_) => UsbTransferProvider()),
      ],
      child: ScreenUtilInit(
        designSize: const Size(360, 690),
        builder: (_, __) => MaterialApp(
          scaffoldMessengerKey: globals.scaffoldMessengerKey,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
            ...flutter_localizations.GlobalMaterialLocalizations.delegates,
          ],
          home: home,
        ),
      ),
    ),
  );
  await settle(tester);
}

/// Shows the whole app with its bottom bar.
Future<void> pumpMain(WidgetTester tester) async {
  appLocale.value = const Locale('en');
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 1000);
  addTearDown(tester.view.reset);
  await tester.runAsync(images.generateImageCache);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<InlineImageProvider>.value(value: images),
        ChangeNotifierProvider<FontProvider>.value(
            value: GetIt.instance<FontProvider>()),
        ChangeNotifierProvider<BadgeScanProvider>.value(
            value: GetIt.instance<BadgeScanProvider>()),
        ChangeNotifierProvider(create: (_) => AnimationBadgeProvider()),
        ChangeNotifierProvider(
            create: (context) =>
                SpeedDialProvider(context.read<AnimationBadgeProvider>())),
        ChangeNotifierProvider(create: (_) => UsbTransferProvider()),
      ],
      child: const MyApp(),
    ),
  );
  await settle(tester);
}
