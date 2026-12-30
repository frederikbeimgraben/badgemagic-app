import 'dart:io';

import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:badgemagic/view/widgets/save_badge_dialog.dart';
import 'package:badgemagic/view/widgets/speed_dial.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/app_harness.dart';

void main() {
  setUpApp();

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

  testWidgets('A ticked badge name stays ticked while it is edited',
      (tester) async {
    await pumpApp(tester, const SettingsScreen());
    await tester.tap(find.text('Connect to badges with the following names'));
    await settle(tester);
    await tester.tap(find.text('Add More'));
    await settle(tester);
    await tester.tap(find.byType(Checkbox).at(2));
    await settle(tester);
    for (final name in ['LSLED', '', 'mine']) {
      await tester.enterText(find.byType(TextField).at(2), name);
      await settle(tester);
      expect([
        for (var row = 0; row < 3; row++)
          tester.widget<Checkbox>(find.byType(Checkbox).at(row)).value
      ], [
        false,
        false,
        true
      ], reason: 'after typing "$name"');
    }
    final provider = GetIt.instance<BadgeScanProvider>();
    expect(provider.badgeNames, ['lsled', 'vblab', 'mine']);

    await tester.tap(find.byIcon(Icons.delete));
    await settle(tester);
    expect(provider.badgeNames, ['lsled', 'vblab']);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('A running save keeps its dialog and the screen below open',
      (tester) async {
    final animation = AnimationBadgeProvider();
    addTearDown(animation.dispose);
    final text = TextEditingController(text: 'Hello');
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
            body: TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => SaveBadgeDialog(
              textController: text,
              isInverse: false,
              animationProvider: animation,
              speed: SpeedDialProvider(animation),
            ),
          ),
          child: const Text('home'),
        )),
      ),
    );
    await tester.tap(find.text('home'));
    await settle(tester);
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SaveBadgeDialog), findsOneWidget);

    for (var i = 0;
        i < 20 && find.byType(SaveBadgeDialog).evaluate().isNotEmpty;
        i++) {
      await settle(tester);
    }
    expect(find.byType(SaveBadgeDialog), findsNothing);
    expect(find.text('home'), findsOneWidget);
    expect(File('${documents.path}/Hello.json').existsSync(), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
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
