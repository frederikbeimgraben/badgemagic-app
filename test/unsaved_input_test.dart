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
import 'package:badgemagic/view/widgets/save_badge_dialog.dart';
import 'package:badgemagic/view/widgets/speed_dial.dart';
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
  const savedBadge =
      '{"messages":[{"text":["00386CC6C6FEC6C6C6C600"],"flash":false,'
      '"marquee":false,"speed":"0x70","mode":"0x04","invert":false}]}';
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

  group('Editing a saved badge', () {
    Future<void> openEditor(WidgetTester tester) async {
      File('${documents.path}/tag.json').writeAsStringSync(savedBadge);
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
      expect(File('${documents.path}/tag.json').readAsStringSync(),
          isNot(contains('00386CC6C6FEC6C6C6C600')));
      await close(tester);
    });

    testWidgets('stays open if saving fails', (tester) async {
      await openEditor(tester);
      setText(tester, 'B');
      await settle(tester);
      // A folder in place of the file makes writing fail.
      File('${documents.path}/tag.json').deleteSync();
      Directory('${documents.path}/tag.json').createSync();
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Save')));
      final failed = find.text('Could not save the badge. Please try again.');
      for (var i = 0; i < 20 && failed.evaluate().isEmpty; i++) {
        await settle(tester);
      }
      expect(failed, findsOneWidget);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(
          File('${documents.path}/badge_original_texts.json')
              .readAsStringSync(),
          '{"tag.json":"A"}');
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
      'animation': (context) => context
          .read<AnimationBadgeProvider>()
          .setAnimationMode(animationMap[2]),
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

    provider.setBadgeNames(['twofold', 'four']);
    expect(provider.selectedIndices, {0}, reason: 'edited in place');
  });

  test('An empty list of badge names survives a restart', () async {
    final provider = BadgeScanProvider();
    await Future<void>.delayed(Duration.zero);
    provider.setBadgeNames(['']);
    await Future<void>.delayed(Duration.zero);
    final restarted = BadgeScanProvider();
    await Future<void>.delayed(Duration.zero);
    expect(restarted.isLoaded, isTrue);
    expect(restarted.badgeNames, isEmpty);
  });

  testWidgets('Blank and repeated badge names cannot be selected',
      (tester) async {
    await pumpApp(tester, const SettingsScreen());
    await tester.tap(find.text('Connect to badges with the following names'));
    await settle(tester);
    for (final name in ['', 'LSLED', 'mine']) {
      await tester.tap(find.text('Add More'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, name);
      await settle(tester);
    }

    Checkbox checkbox(int row) =>
        tester.widget<Checkbox>(find.byType(Checkbox).at(row));
    expect([for (var row = 0; row < 5; row++) checkbox(row).onChanged != null],
        [true, true, false, false, true]);

    await tester.tap(find.byType(Checkbox).at(4));
    await settle(tester);
    expect(checkbox(4).value, isTrue);
    await tester.tap(find.byIcon(Icons.delete));
    await settle(tester);
    expect(GetIt.instance<BadgeScanProvider>().badgeNames, ['lsled', 'vblab']);
  });

  testWidgets('The save dialog suggests an unused name from the text',
      (tester) async {
    File('${documents.path}/Hello.json').writeAsStringSync(savedBadge);
    final animation = AnimationBadgeProvider();
    addTearDown(animation.dispose);
    final text = TextEditingController(text: 'Hello');
    await pumpApp(
      tester,
      Scaffold(
        body: SaveBadgeDialog(
          textController: text,
          isInverse: false,
          animationProvider: animation,
          speed: SpeedDialProvider(animation),
        ),
      ),
    );
    expect(find.text('Hello 2'), findsOneWidget);
  });

  testWidgets('Screen readers can change the speed', (tester) async {
    final semantics = tester.ensureSemantics();
    final animation = AnimationBadgeProvider();
    final speed = SpeedDialProvider(animation)..setDialValue(7);
    await pumpApp(
      tester,
      ChangeNotifierProvider.value(
          value: speed, child: const Scaffold(body: RadialDial())),
    );
    final dial = find.bySemanticsLabel('Speed');
    tester.semantics.increase(find.semantics.byLabel('Speed'));
    await settle(tester);
    expect(speed.getOuterValue(), 8);
    expect(tester.getSemantics(dial),
        isSemantics(label: 'Speed', value: '8', hasIncreaseAction: false));
    semantics.dispose();
    animation.dispose();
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
