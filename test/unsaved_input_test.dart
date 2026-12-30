import 'dart:io';

import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late InlineImageProvider images;
  late Directory documents;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('unsaved_input');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (_) async => documents.path);
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    images = GetIt.instance<InlineImageProvider>();
  });

  tearDown(() async {
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });

  /// Lets real file access and the fake clock move on together.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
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

  group('Editing a saved badge', () {
    Future<void> openEditor(WidgetTester tester) async {
      File('${documents.path}/tag.json').writeAsStringSync(
          '{"messages":[{"text":["00386CC6C6FEC6C6C6C600"],"flash":false,'
          '"marquee":false,"speed":"0x70","mode":"0x04","invert":false}]}');
      File('${documents.path}/badge_original_texts.json')
          .writeAsStringSync('{"tag.json":"A"}');
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    const HomeScreen(savedBadgeFilename: 'tag.json'))),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      final field = find.byType(BadgeTextInputField);
      String text() =>
          tester.widget<BadgeTextInputField>(field).controller.text;
      for (var i = 0; i < 20 && text() != 'A'; i++) {
        await settle(tester);
      }
      expect(text(), 'A');
      await settle(tester);
    }

    void setText(WidgetTester tester, String text) => tester
        .widget<BadgeTextInputField>(find.byType(BadgeTextInputField))
        .controller
        .text = text;

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    }

    testWidgets('goes back without a question if nothing changed',
        (tester) async {
      await openEditor(tester);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.byType(HomeScreen), findsNothing);
      await close(tester);
    });

    testWidgets('asks before it discards changes', (tester) async {
      await openEditor(tester);
      setText(tester, 'B');
      await settle(tester);

      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.text('Unsaved changes'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await settle(tester);
      await tester.tap(find.text('Discard'));
      await settle(tester);
      expect(find.byType(HomeScreen), findsNothing);
      await close(tester);
    });

    testWidgets('saves changes from the question', (tester) async {
      await openEditor(tester);
      setText(tester, 'B');
      await settle(tester);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Save')));
      await settle(tester);
      for (var i = 0;
          i < 20 && find.byType(HomeScreen).evaluate().isNotEmpty;
          i++) {
        await settle(tester);
      }

      expect(find.byType(HomeScreen), findsNothing);
      expect(
          File('${documents.path}/badge_original_texts.json')
              .readAsStringSync(),
          '{"tag.json":"B"}');
      await close(tester);
    });

    testWidgets('does not offer to save a badge without text', (tester) async {
      await openEditor(tester);
      setText(tester, '');
      await settle(tester);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.text('Save')),
          findsNothing);
      await close(tester);
    });

    final otherChanges = <String, void Function(BuildContext)>{
      'speed': (context) => context.read<SpeedDialProvider>().setDialValue(2),
      'effect': (context) =>
          context.read<AnimationBadgeProvider>().addEffect(effectMap[1]),
      'font': (context) => context.read<FontProvider>().changeFont('Roboto'),
    };
    for (final MapEntry(key: name, value: change) in otherChanges.entries) {
      testWidgets('asks after a change of the $name', (tester) async {
        await openEditor(tester);
        change(tester.element(find.byType(BadgeTextInputField)));
        await settle(tester);
        await tester.tap(find.byType(BackButton));
        await settle(tester);
        expect(find.text('Unsaved changes'), findsOneWidget);
        await close(tester);
      });
    }
  });

  test('Editing one badge name keeps the others selected', () async {
    final provider = BadgeScanProvider();
    await Future<void>.delayed(Duration.zero);
    provider.setBadgeNames(['one', 'two', 'three']);
    provider.toggleSelection(1);
    provider.setBadgeNames(['', 'two', 'four']);
    expect(provider.badgeNames, ['two', 'four']);
    expect(provider.selectedIndices, {0});
  });

  testWidgets('Settings are stored as soon as they change', (tester) async {
    await pumpApp(tester, const SettingsScreen());
    final prefs = await SharedPreferences.getInstance();

    await tester.tap(find.text('Request PIN before sending'));
    await tester.tap(find.text('Enable Badge Streaming'));
    await tester.tap(find.text('Connect to badges with the following names'));
    await settle(tester);
    expect(prefs.getBool('secure_connection_pin'), isTrue);
    expect(prefs.getBool('badge_streaming_mode'), isTrue);
    expect(prefs.getInt('badge_scan_mode'), BadgeScanMode.specific.index);

    await tester.ensureVisible(find.text('Add More'));
    await tester.tap(find.text('Add More'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'My badge');
    await settle(tester);
    expect(prefs.getStringList('badge_names'), ['lsled', 'vblab', 'My badge']);
  });
}
