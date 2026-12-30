import 'dart:convert';
import 'dart:io';

import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/view/widgets/save_badge_card.dart';

import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/others/globals.dart' show scaffoldMessengerKey;
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/save_badge_screen.dart';
import 'package:badgemagic/view/widgets/badge_clipart_picker.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:badgemagic/view/widgets/speed_dial.dart';
import 'package:badgemagic/view/widgets/vector_view.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double _navigationBar = 48;

class _FakePathProvider extends PathProviderPlatform {
  final String path;

  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  late Directory documents;
  late InlineImageProvider images;

  setUp(() async {
    documents = Directory.systemTemp.createTempSync('clipart_picker_test');
    PathProviderPlatform.instance = _FakePathProvider(documents.path);
    SharedPreferences.setMockInitialValues({});
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    images = GetIt.instance<InlineImageProvider>();
  });

  tearDown(() async {
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });

  Future<void> pumpHome(WidgetTester tester,
      {Size screen = const Size(360, 780)}) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = screen * 3;
    tester.view.padding =
        const FakeViewPadding(top: 24 * 3, bottom: _navigationBar * 3);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final loading = images.generateImageCache();
      expect(images.generateImageCache(), same(loading));
      await loading;
      expect(images.isCacheInitialized, isTrue);
      expect(images.vectors.toSet(), hasLength(images.vectors.length));
    });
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
        child: ScreenUtilInit(
          designSize: const Size(360, 690),
          builder: (_, __) => MaterialApp(
            scaffoldMessengerKey: scaffoldMessengerKey,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              flutter_localizations.GlobalMaterialLocalizations.delegate,
            ],
            home: const HomeScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.tag_faces_outlined));
    await settle(tester);
    expect(find.byType(BadgeClipartPicker), findsOneWidget);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('Editing a saved badge keeps the home draft and its settings',
      (tester) async {
    final file = File('${documents.path}/Card.json');
    const original =
        '{"messages":[{"text":["aa"],"mode":"0x01","speed":"0x60","flash":true}]}';
    file.writeAsStringSync(original);
    final texts = File('${documents.path}/badge_original_texts.json');
    texts.writeAsStringSync('{"Card.json":"Saved"}');
    await pumpHome(tester);
    final field = find.byType(BadgeTextInputField);
    final home = tester.element(field);
    final draft = images.getController();
    draft.value = const TextEditingValue(
        text: 'My draft', selection: TextSelection.collapsed(offset: 2));
    home.read<SpeedDialProvider>().setDialValue(3);
    await tester.pump();
    home.read<AnimationBadgeProvider>().stopAnimation();
    await settle(tester);

    // Let file I/O complete while the animated preview continues to run.
    Future<void> waitFor(bool Function() ready) async {
      for (var i = 0; i < 100 && !ready(); i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(ready(), isTrue);
    }

    Navigator.of(home)
        .push(MaterialPageRoute(builder: (_) => const SaveBadgeScreen()));
    await settle(tester);
    for (final save in [false, true]) {
      await tester.tap(find.byIcon(Icons.more_vert));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.edit));
      await settle(tester);
      final editor = tester.widget<BadgeTextInputField>(field).controller;
      await waitFor(() => editor.text == 'Saved');
      expect(draft.text, 'My draft');
      final editing = tester.element(field);
      expect(editing.read<SpeedDialProvider>().getOuterValue(), 7);
      expect(
          editing.read<AnimationBadgeProvider>().isEffectActive(FlashEffect()),
          isTrue);

      final local = editing.read<InlineImageProvider>();
      expect(local.imageCache, same(images.imageCache));
      expect(local.vectors, same(images.vectors));
      expect(local.getController(), isNot(same(draft)));
      editor.text = 'Changed';
      if (save) {
        await tester.tap(find.text('Save'));
        await waitFor(() =>
            find.byType(HomeScreen, skipOffstage: false).evaluate().length ==
            1);
        expect(texts.readAsStringSync(), '{"Card.json":"Changed"}');
        final expected = await Converters().messageTohex('Changed', false);
        final saved = jsonDecode(file.readAsStringSync());
        expect(saved['messages'][0]['text'], expected);
        final card = tester.widget<SaveBadgeCard>(find.byType(SaveBadgeCard));
        expect(card.badgeData.value['messages'][0]['text'], expected);
      } else {
        await openPicker(tester);
        await tester.tap(find
            .descendant(
                of: find.byType(BadgeClipartPicker),
                matching: find.byType(LedImage))
            .first);
        await settle(tester);
        expect(editor.text, contains('<<'));
        await tester.tap(find.byIcon(Icons.close));
        await settle(tester);
        await tester.binding.handlePopRoute();
        await settle(tester);
        await tester.tap(find.text('Discard'));
        await settle(tester);
        expect(file.readAsStringSync(), original);
      }
      await settle(tester);
      expect(find.byType(SaveBadgeScreen), findsOneWidget);
    }

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(tester.widget<BadgeTextInputField>(field).controller, same(draft));
    expect(draft.text, 'My draft');
    expect(draft.selection.baseOffset, 2);
    expect(home.read<SpeedDialProvider>().getOuterValue(), 3);
    expect(home.read<AnimationBadgeProvider>().isEffectActive(FlashEffect()),
        isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('badge_text'), 'My draft');
    expect(prefs.getInt('badge_speed'), 3);
    await closeApp(tester);
  });

  testWidgets('Picker leaves the dial and the text field untouched',
      (tester) async {
    await pumpHome(tester);
    final dial = tester.getRect(find.byType(RadialDial));
    await openPicker(tester);

    expect(tester.getRect(find.byType(RadialDial)), dial);
    final picker = tester.getRect(find.byType(BadgeClipartPicker));
    expect(
        picker.top,
        moreOrLessEquals(
            tester.getRect(find.byType(BadgeTextInputField)).bottom,
            epsilon: 0.01));
    expect(picker.bottom, lessThanOrEqualTo(780 - _navigationBar));
    await closeApp(tester);
  });

  testWidgets('Picker closes with X, smiley, tap outside and back button',
      (tester) async {
    await pumpHome(tester);
    final closers = <Future<void> Function()>[
      () => tester.tap(find.byIcon(Icons.close)),
      () => tester.tap(find.byIcon(Icons.tag_faces_outlined),
          warnIfMissed: false),
      () => tester.tapAt(const Offset(180, 130)),
      () => tester.binding.handlePopRoute(),
    ];
    for (final close in closers) {
      await openPicker(tester);
      await close();
      await settle(tester);
      expect(find.byType(BadgeClipartPicker), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    }
    await closeApp(tester);
  });

  testWidgets('Picker stays open while several cliparts are added',
      (tester) async {
    await pumpHome(tester);
    await openPicker(tester);
    final tiles = find.descendant(
        of: find.byType(BadgeClipartPicker), matching: find.byType(LedImage));
    await tester.tap(tiles.at(0));
    await tester.tap(tiles.at(1));
    await settle(tester);

    expect(RegExp(r'<<\d+>>').allMatches(images.getController().text),
        hasLength(2));
    expect(find.byType(BadgeClipartPicker), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('Emojis can be picked and typed', (tester) async {
    await pumpHome(tester);
    await openPicker(tester);
    final emoji = find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == '😀');
    await tester.tap(emoji);
    await tester.tap(emoji);
    await settle(tester);
    expect(images.getController().text, '😀😀');
    final field = find.byType(BadgeTextInputField);
    expect(find.descendant(of: field, matching: find.byType(LedImage)),
        findsNWidgets(2));
    expect(find.byType(BadgeClipartPicker), findsOneWidget);

    // A typed emoji sends the same LEDs as the clipart it stands for.
    final index = images.vectors.indexOf('assets/vectors/clip_thumb_up.SVG');
    await tester.runAsync(() async {
      expect(await Converters().messageTohex('A👍B', false),
          await Converters().messageTohex('A<<$index>>B', false));
    });
    await closeApp(tester);
  });

  testWidgets('Typed emojis can be deleted one by one', (tester) async {
    await pumpHome(tester);
    final field = find.byType(BadgeTextInputField);
    final drawings =
        find.descendant(of: field, matching: find.byType(LedImage));
    await tester.tap(field);
    await settle(tester);

    void type(String text) =>
        tester.testTextInput.updateEditingValue(TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ));

    type('A😀❤️');
    await settle(tester);
    expect(images.getController().text, 'A😀❤️');
    expect(drawings, findsNWidgets(2));

    // Keyboards remove a whole emoji with each backspace.
    for (final (text, count) in [('A😀', 1), ('A', 0)]) {
      type(text);
      await settle(tester);
      final controller = images.getController();
      expect(controller.text, text);
      expect(controller.selection.baseOffset, text.length);
      expect(drawings, findsNWidgets(count));
      expect(tester.takeException(), isNull);
    }
    await closeApp(tester);
  });

  testWidgets('Tall drawings stay inside their tile', (tester) async {
    await tester.pumpWidget(Center(
      child: SizedBox(
        width: 40,
        height: 40,
        child: LedImage([
          for (int i = 0; i < 20; i++) [1, 1, 1],
        ]),
      ),
    ));
    final box = tester.renderObject(find.descendant(
        of: find.byType(LedImage), matching: find.byType(CustomPaint)));
    expect(
        box,
        paints
          ..path(
              includes: const [Offset(20, 20)],
              excludes: const [Offset(20, -1), Offset(20, 41)]));
  });

  testWidgets('Saved cliparts appear in the open picker', (tester) async {
    await pumpHome(tester);
    await openPicker(tester);
    final tiles = find.descendant(
        of: find.byType(BadgeClipartPicker), matching: find.byType(LedImage));
    final leds = [
      for (int i = 0; i < 11; i++) [1, 0, 1],
    ];
    await tester.runAsync(() => FileHelper().saveImageWithName([
          for (final row in leds) [for (final led in row) led == 1]
        ], 'mine'));
    await settle(tester);
    expect(tester.widget<LedImage>(tiles.first).leds, leds);
    await closeApp(tester);
  });

  testWidgets('Picker fits on a small screen', (tester) async {
    await pumpHome(tester, screen: const Size(320, 480));
    await openPicker(tester);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('Text size menu changes the size of the badge text',
      (tester) async {
    await pumpHome(tester, screen: const Size(320, 480));
    final fonts = GetIt.instance<FontProvider>();
    await tester.tap(find.byIcon(Icons.format_size));
    await settle(tester);
    expect(tester.getSemantics(find.text('Medium')),
        isSemantics(label: 'Medium', isSelected: true, hasTapAction: true));
    expect(tester.getSemantics(find.text('Large')),
        isSemantics(label: 'Large', isSelected: false, hasTapAction: true));
    await tester.tap(find.text('Large'));
    await settle(tester);
    expect(fonts.textSize, BadgeTextSize.large);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('Automatic screen breaks follow the text size', (tester) async {
    // The letters of the test font are about twice as wide as real ones.
    tester.platformDispatcher.textScaleFactorTestValue = 0.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpHome(tester);
    final field = find.byType(BadgeTextInputField);
    final animations = tester.element(field).read<AnimationBadgeProvider>();
    await tester.tap(field);
    await settle(tester);
    final fonts = GetIt.instance<FontProvider>();
    const lettersPerScreen = {
      BadgeTextSize.small: 7,
      BadgeTextSize.medium: 5,
      BadgeTextSize.large: 5,
    };
    for (final MapEntry(key: size, value: letters)
        in lettersPerScreen.entries) {
      fonts.changeTextSize(size);
      // Clearing the text also resets the animation.
      tester.testTextInput.enterText('');
      await settle(tester);
      animations.setAnimationMode(animationMap[5]);
      await settle(tester);
      tester.testTextInput.enterText('H' * (letters + 1));
      await settle(tester);
      expect(images.getController().text, '${'H' * letters}|H',
          reason: size.name);
    }
    await closeApp(tester);
  });
}
