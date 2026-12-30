import 'dart:convert';
import 'dart:io';

import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'utils/app_harness.dart';

void main() {
  setUpApp();

  Future<void> openEditor(WidgetTester tester,
      {String badge = savedBadge}) async {
    File('${documents.path}/tag.json').writeAsStringSync(badge);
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
    String text() => tester.widget<BadgeTextInputField>(field).controller.text;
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
        File('${documents.path}/badge_original_texts.json').readAsStringSync(),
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
        File('${documents.path}/badge_original_texts.json').readAsStringSync(),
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

  testWidgets('does not offer to save a special animation', (tester) async {
    await openEditor(tester);
    tester
        .element(find.byType(BadgeTextInputField))
        .read<AnimationBadgeProvider>()
        .setAnimationMode(animationMap[15]);
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(
        find.text('This animation cannot be saved with a badge. '
            'Do you want to discard your changes?'),
        findsOneWidget);
    expect(find.text('Save'), findsNothing);
    await close(tester);
  });

  testWidgets('ignores a second save while one runs', (tester) async {
    await openEditor(tester);
    final save = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Save'))
        .onPressed!;
    save();
    save();
    for (var i = 0;
        i < 20 && find.byType(HomeScreen).evaluate().isNotEmpty;
        i++) {
      await settle(tester);
    }
    await settle(tester);
    expect(find.text('open'), findsOneWidget);
    await close(tester);
  });

  testWidgets('stays open while it saves', (tester) async {
    await openEditor(tester);
    // A message covers the button, so press it without a tap.
    tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Save'))
        .onPressed!();
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomeScreen), findsOneWidget);
    for (var i = 0;
        i < 20 && find.byType(HomeScreen).evaluate().isNotEmpty;
        i++) {
      await settle(tester);
    }
    expect(find.text('open'), findsOneWidget);
    await close(tester);
  });

  testWidgets('discarding also restores the font', (tester) async {
    await openEditor(tester);
    final fonts = GetIt.instance<FontProvider>()..changeFont('Roboto');
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    expect(fonts.selectedFont, isNull);
    await close(tester);
  });

  testWidgets('uses the font and size of the badge while it is open',
      (tester) async {
    final fonts = GetIt.instance<FontProvider>()
      ..changeTextSize(BadgeTextSize.large);
    final badge = savedBadge.replaceFirst(
        '"invert"', '"font":"Lato","textSize":"small","invert"');
    await openEditor(tester, badge: badge);
    expect(fonts.selectedFont, 'Lato');
    expect(fonts.textSize, BadgeTextSize.small);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(HomeScreen), findsNothing);
    expect(fonts.selectedFont, isNull);
    expect(fonts.textSize, BadgeTextSize.large);
    await close(tester);
  });

  testWidgets('saves the font and size with the badge', (tester) async {
    await openEditor(tester);
    final fonts = GetIt.instance<FontProvider>();
    await tester.tap(find.text('Small'));
    await settle(tester);
    expect(fonts.textSize, BadgeTextSize.small);
    tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Save'))
        .onPressed!();
    for (var i = 0;
        i < 20 && find.byType(HomeScreen).evaluate().isNotEmpty;
        i++) {
      await settle(tester);
    }
    final saved =
        jsonDecode(File('${documents.path}/tag.json').readAsStringSync());
    expect(saved['messages'][0], containsPair('textSize', 'small'));
    expect(saved['messages'][0], containsPair('font', null));
    expect(fonts.textSize, BadgeTextSize.medium);
    await close(tester);
  });

  testWidgets('keeps the selection for badges without a font', (tester) async {
    final fonts = GetIt.instance<FontProvider>()
      ..changeTextSize(BadgeTextSize.large);
    await openEditor(tester);
    expect(fonts.textSize, BadgeTextSize.large);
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
    'text size': (context) =>
        context.read<FontProvider>().changeTextSize(BadgeTextSize.large),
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
}
