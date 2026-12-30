import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/view/save_badge_screen.dart';
import 'package:badgemagic/view/widgets/animated_badge.dart';
import 'package:badgemagic/view/widgets/save_badge_card.dart';
import 'package:badgemagic/view/widgets/saved_badge_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'utils/app_harness.dart';

void main() {
  setUpApp();

  Map<String, dynamic> badge({bool flash = false}) => {
        'messages': [
          {
            'text': ['00386CC6C6FEC6C6C6C600'],
            'flash': flash,
            'marquee': false,
            'speed': '0x30',
            'mode': '0x00',
            'invert': false,
          }
        ],
      };

  Future<void> pumpScreen(WidgetTester tester, {int count = 2}) async {
    await pumpApp(tester, const SaveBadgeScreen());
    images.savedBadgeCache = [
      MapEntry('Name tag.json', badge(flash: true)),
      for (var i = 1; i < count; i++) MapEntry('badge$i.json', badge()),
    ];
    images.notify();
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  final cards = find.byType(SaveBadgeCard);
  final previews = find.byType(SavedBadgePreview);

  testWidgets('Cards show the name and how the badge plays', (tester) async {
    await pumpScreen(tester);
    expect(find.text('Name tag'), findsOneWidget);
    expect(find.text('Left, speed 4, flash'), findsOneWidget);
    expect(find.text('Left, speed 4'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Only one preview plays at a time', (tester) async {
    await pumpScreen(tester);
    expect(find.byType(AnimationBadge), findsNothing);
    await tester.tap(previews.at(0));
    await settle(tester);
    expect(
        find.descendant(of: cards.at(0), matching: find.byType(AnimationBadge)),
        findsOneWidget);
    final playing = tester
        .element(find.byType(AnimationBadge))
        .read<AnimationBadgeProvider>();
    bool isLit() => playing.getPaintGrid().any((row) => row.contains(true));
    for (var i = 0; i < 20 && !isLit(); i++) {
      await settle(tester);
    }
    expect(isLit(), isTrue);

    await tester.tap(previews.at(1));
    await settle(tester);
    expect(find.byType(AnimationBadge), findsOneWidget);
    expect(
        find.descendant(of: cards.at(1), matching: find.byType(AnimationBadge)),
        findsOneWidget);
    await tester.tap(previews.at(1));
    await settle(tester);
    expect(find.byType(AnimationBadge), findsNothing);
    await close(tester);
  });

  testWidgets('A long press starts selecting, back ends it', (tester) async {
    await pumpScreen(tester);
    await tester.longPress(cards.at(0));
    await settle(tester);
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Send'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(previews.at(1));
    await settle(tester);
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Send 2 to badge'), findsOneWidget);
    expect(find.byType(AnimationBadge), findsNothing);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Saved Badges'), findsOneWidget);
    expect(find.text('Send'), findsNWidgets(2));
    await close(tester);
  });

  testWidgets('Selecting stops a playing preview', (tester) async {
    await pumpScreen(tester);
    await tester.tap(previews.at(0));
    await settle(tester);
    expect(find.byType(AnimationBadge), findsOneWidget);
    await tester.longPress(cards.at(1));
    await settle(tester);
    expect(find.byType(AnimationBadge), findsNothing);
    await close(tester);
  });

  testWidgets('A ninth badge is refused with a message', (tester) async {
    await pumpScreen(tester, count: 9);
    tester.view.physicalSize = const Size(400, 3000);
    await settle(tester);
    await tester.longPress(cards.at(0));
    await settle(tester);
    for (var i = 1; i < 9; i++) {
      await tester.tap(cards.at(i));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await settle(tester);
    expect(find.text('8 selected'), findsOneWidget);
    expect(find.text('A badge can hold up to 8 messages.'), findsOneWidget);
    await close(tester);
  });

  group('stillBadgeGrid', () {
    Map<String, dynamic> withText(Object? text) => {
          'messages': [
            {'text': text}
          ]
        };
    int lit(List<List<bool>> grid) =>
        grid.expand((row) => row).where((led) => led).length;

    test('puts short content in the middle', () {
      final grid = stillBadgeGrid(withText(['8000000000000000000000']));
      expect(grid, hasLength(11));
      expect(grid.every((row) => row.length == 44), isTrue);
      expect(grid[0].indexOf(true), 21);
      expect(lit(grid), 1);
    });

    test('shows the start of long content', () {
      final grid =
          stillBadgeGrid(withText(List.filled(8, '80000000000000000000FF')));
      expect(grid[0].indexOf(true), 0);
      expect(grid[0].where((led) => led), hasLength(6));
    });

    test('is dark for content it cannot read', () {
      expect(lit(stillBadgeGrid(withText(['xy']))), 0);
      expect(lit(stillBadgeGrid(withText(null))), 0);
      expect(lit(stillBadgeGrid(withText(<String>[]))), 0);
    });
  });
}
