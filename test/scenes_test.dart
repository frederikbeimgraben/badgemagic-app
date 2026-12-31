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
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/app_harness.dart';

void main() {
  setUpApp();

  late AnimationBadgeProvider animation;
  String text() => images.getController().text;

  Future<void> openCreate(WidgetTester tester, {String text = 'Hello'}) async {
    await pumpApp(
      tester,
      ChangeNotifierProvider(
        create: (context) =>
            SpeedDialProvider(context.read<AnimationBadgeProvider>()),
        child: const HomeScreen(),
      ),
    );
    await settle(tester);
    animation = tester
        .element(find.byType(BadgeTextInputField))
        .read<AnimationBadgeProvider>();
    if (text.isNotEmpty) images.getController().text = text;
    await settle(tester);
  }

  Future<void> openTab(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(ValueKey('tab_$name')));
    await settle(tester);
  }

  Future<void> tapScene(WidgetTester tester, String key) async {
    final tile = find.byKey(ValueKey(key));
    tester
        .state<ScrollableState>(find.descendant(
            of: find.byType(GridView), matching: find.byType(Scrollable)))
        .position
        .jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(tile, 100,
        scrollable: find.descendant(
            of: find.byType(GridView), matching: find.byType(Scrollable)));
    await tester.tap(tile);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  for (final (name, first, second) in [
    ('animation', 'ani_10', 'ani_11'),
    ('GIF', 'gif_assets/gifs/bounce.gif', 'gif_assets/gifs/coffee.gif'),
    ('animation after a GIF', 'gif_assets/gifs/bounce.gif', 'ani_10'),
    ('GIF after an animation', 'ani_10', 'gif_assets/gifs/bounce.gif'),
  ]) {
    testWidgets('switching off the $name brings text and motion back',
        (tester) async {
      await openCreate(tester);
      await openTab(tester, 'motion');
      await tester.tap(find.text('Up'));
      await settle(tester);
      await openTab(tester, 'scenes');
      expect(find.text('Switch off'), findsNothing);

      await tapScene(tester, first);
      expect(text(), isEmpty);
      expect(animation.isSceneActive, isTrue);
      await tapScene(tester, second);
      expect(text(), isEmpty);
      expect(find.text('Your text comes back when you switch the scene off.'),
          findsOneWidget);

      await tester.tap(find.text('Switch off'));
      await settle(tester);
      expect(text(), 'Hello');
      expect(animation.isSceneActive, isFalse);
      expect(animation.getAnimationIndex(), 2);
      expect(images.hiddenText, isNull);
      expect(find.text('Switch off'), findsNothing);
      await close(tester);
    });
  }

  for (final scene in ['ani_10', 'gif_assets/gifs/bounce.gif']) {
    testWidgets('a second tap on $scene switches it off', (tester) async {
      await openCreate(tester);
      await openTab(tester, 'scenes');
      await tapScene(tester, scene);
      await tapScene(tester, scene);
      expect(text(), 'Hello');
      expect(animation.isSceneActive, isFalse);
      await close(tester);
    });

    testWidgets('new text replaces $scene and the old text', (tester) async {
      await openCreate(tester);
      await openTab(tester, 'scenes');
      await tapScene(tester, scene);
      images.getController().text = 'New';
      await settle(tester);
      expect(animation.isSceneActive, isFalse);
      expect(text(), 'New');
      expect(images.hiddenText, isNull);
      await close(tester);
    });

    testWidgets('a motion ends $scene with the text back', (tester) async {
      await openCreate(tester);
      await openTab(tester, 'scenes');
      await tapScene(tester, scene);
      await openTab(tester, 'motion');
      await tester.tap(find.text('Down'));
      await settle(tester);
      expect(text(), 'Hello');
      expect(animation.getAnimationIndex(), 3);
      expect(animation.isSceneActive, isFalse);
      await close(tester);
    });

    testWidgets('$scene without text just stops', (tester) async {
      await openCreate(tester, text: '');
      await openTab(tester, 'scenes');
      await tapScene(tester, scene);
      expect(
          find.text('Full-screen animations that play instead of your text.'),
          findsOneWidget);
      await tester.tap(find.text('Switch off'));
      await settle(tester);
      expect(animation.isSceneActive, isFalse);
      expect(text(), isEmpty);
      await close(tester);
    });

    testWidgets('the text survives a restart with $scene', (tester) async {
      await openCreate(tester);
      await openTab(tester, 'motion');
      await tester.tap(find.text('Up'));
      await settle(tester);
      await openTab(tester, 'scenes');
      await tapScene(tester, scene);
      await close(tester);
      // Forget what the app keeps in memory.
      images.hiddenText = null;
      images.message = TextEditingController();

      await openCreate(tester, text: '');
      await openTab(tester, 'scenes');
      // GIFs are not stored.
      expect(animation.isSceneActive, scene == 'ani_10');
      if (animation.isSceneActive) {
        expect(text(), isEmpty);
        await tester.tap(find.text('Switch off'));
        await settle(tester);
      }
      expect(text(), 'Hello');
      expect(animation.getAnimationIndex(), 2);
      final prefs = await SharedPreferences.getInstance();
      await tester.pump(const Duration(seconds: 1));
      expect(prefs.getString('badge_hidden_text'), isNull);
      await close(tester);
    });
  }

  for (final scene in ['ani_10', 'gif_assets/gifs/bounce.gif']) {
    testWidgets('$scene goes on after a look at another app', (tester) async {
      final binding = tester.binding;
      await openCreate(tester);
      // Leaving the app once remembers the text.
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      await openTab(tester, 'scenes');
      await tapScene(tester, scene);

      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(animation.isSceneActive, isTrue);
      expect(images.hiddenText?.text, 'Hello');
      final frames = <String>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        frames.add('${animation.getPaintGrid()}');
      }
      expect(frames.length, greaterThan(1));
      await close(tester);
    });
  }

  testWidgets('the small previews play at the speed of the badge',
      (tester) async {
    await openCreate(tester);
    await openTab(tester, 'scenes');
    final tile = find.descendant(
        of: find.byKey(const ValueKey('ani_18')),
        matching: find.byType(CustomPaint));
    // The painter is new for every frame.
    Future<int> interval() async {
      Future<int> untilChange() async {
        final before = tester.widget<CustomPaint>(tile.last).painter;
        for (int ms = 1; ms <= 2000; ms++) {
          await tester.pump(const Duration(milliseconds: 1));
          final painter = tester.widget<CustomPaint>(tile.last).painter;
          if (painter!.shouldRepaint(before!)) return ms;
        }
        fail('The small preview does not move.');
      }

      await untilChange();
      return untilChange();
    }

    expect(await interval(), 1000);
    tester
        .element(find.byType(BadgeTextInputField, skipOffstage: false))
        .read<SpeedDialProvider>()
        .setDialValue(8);
    await tester.pump();
    expect(await interval(), 125);
    await close(tester);
  });

  testWidgets('scenes have a name for screen readers', (tester) async {
    await openCreate(tester);
    await openTab(tester, 'scenes');
    await tapScene(tester, 'ani_10');
    expect(
        tester.getSemantics(find.bySemanticsLabel('Chevron')),
        isSemantics(
            label: 'Chevron',
            isButton: true,
            isSelected: true,
            hasTapAction: true));
    await close(tester);
  });

  testWidgets('frames of a splitting text come back too', (tester) async {
    await openCreate(tester, text: 'A');
    await openTab(tester, 'motion');
    await tester.tap(find.text('Splitting'));
    await settle(tester);
    images.getController().text = 'A|B';
    await settle(tester);
    await openTab(tester, 'scenes');
    await tapScene(tester, 'ani_10');
    await tester.tap(find.text('Switch off'));
    await settle(tester);
    expect(text(), 'A|B');
    expect(animation.getAnimationIndex(), 5);
    await close(tester);
  });

  testWidgets('a scene that was not stored completely gives the text back',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'badge_text': '',
      'badge_transition': 0,
      'badge_hidden_text': 'Hello',
      'badge_hidden_motion': 2,
    });
    await openCreate(tester, text: '');
    expect(text(), 'Hello');
    expect(animation.getAnimationIndex(), 2);
    expect(images.hiddenText, isNull);
    await close(tester);
  });

  testWidgets('leaving at once keeps the draft', (tester) async {
    await openCreate(tester);
    images.getController().text = 'Newest';
    await tester.pump();
    await close(tester);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('badge_text'), 'Newest');
  });

  testWidgets('the draft is stored while the preview plays', (tester) async {
    await openCreate(tester, text: '');
    tester
        .element(find.byType(BadgeTextInputField))
        .read<SpeedDialProvider>()
        .setDialValue(8);
    images.getController().text = 'Newest';
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('badge_text'), 'Newest');
    await close(tester);
  });

  testWidgets('text tab changes font and size', (tester) async {
    await openCreate(tester);
    final fonts = GetIt.instance<FontProvider>();
    final before = animation.getNewGrid();
    await tester.tap(find.text('Large'));
    await settle(tester);
    expect(fonts.textSize, BadgeTextSize.large);
    expect(animation.getNewGrid(), isNot(before));
    await close(tester);
  });

  testWidgets('the slider sets the speed', (tester) async {
    await openCreate(tester);
    await openTab(tester, 'motion');
    final speed = tester
        .element(find.byType(BadgeTextInputField))
        .read<SpeedDialProvider>();
    final slider = tester.getRect(find.byType(Slider));
    await tester.tapAt(Offset(slider.right - 24, slider.center.dy));
    await settle(tester);
    expect(speed.getOuterValue(), 8);
    expect(find.text('8'), findsOneWidget);
    await close(tester);
  });
}
