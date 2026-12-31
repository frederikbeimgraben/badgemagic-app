import 'dart:convert';
import 'dart:io';

import 'package:badgemagic/providers/draw_badge_provider.dart';
import 'package:badgemagic/view/draw_badge_screen.dart';
import 'package:badgemagic/view/widgets/draw_badge.dart';
import 'package:badgemagic/view/widgets/draw_grid_paint.dart';
import 'package:badgemagic/view/widgets/draw_tool_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'utils/app_harness.dart';

void main() {
  group('The grid', () {
    int litCells(DrawBadgeProvider provider) => provider
        .getDrawViewGrid()
        .expand((row) => row)
        .where((cell) => cell)
        .length;

    test('is square for a new drawing', () {
      final grid = DrawBadgeProvider().getDrawViewGrid();
      expect(grid, hasLength(11));
      expect(grid, everyElement(hasLength(11)));
    });

    test('is square for a small drawing saved at the full badge width', () {
      final provider = DrawBadgeProvider.forDrawing([
        for (int row = 0; row < 11; row++)
          [for (int col = 0; col < 44; col++) col == 20 || col == 22 ? 1 : 0],
      ]);
      expect(provider.isSquare, isTrue);
      expect(litCells(provider), 22);
      expect(provider.getDrawViewGrid()[0].indexOf(true), 4);
      expect(provider.canUndo, isFalse);
    });

    test('shows every column of a wide drawing', () {
      for (final (width, cols) in [(12, 44), (44, 44), (60, 60)]) {
        final provider = DrawBadgeProvider.forDrawing(
            List.generate(11, (_) => List.filled(width, 1)));
        expect(provider.cols, cols);
        expect(litCells(provider), width * 11);
      }
    });

    test('is empty and square for an empty drawing', () {
      final provider = DrawBadgeProvider.forDrawing(
          List.generate(11, (_) => List.filled(44, 0)));
      expect(provider.isSquare, isTrue);
      expect(litCells(provider), 0);
    });

    test('finds the cell at every painted cell', () {
      for (final (size, cols) in [
        (const Size(344, 344), 11),
        (const Size(780, 195), 44),
      ]) {
        final layout = DrawGridLayout(size, 11, cols);
        for (int row = 0; row < 11; row++) {
          for (int col = 0; col < cols; col++) {
            final rect = layout.cellRect(row, col);
            expect(rect.width, closeTo(rect.height, 1e-9));
            expect(layout.cellAt(rect.center), (row: row, col: col));
          }
        }
      }
    });
  });

  group('The drawing screen', () {
    setUpApp();

    late List<Object?> orientations;

    setUp(() {
      orientations = [];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientations.add(call.arguments);
        }
        return null;
      });
      addTearDown(() =>
          messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    });

    Future<void> pumpScreen(WidgetTester tester, Widget screen,
        {Size size = const Size(360, 780)}) async {
      await pumpApp(tester, screen);
      tester.view.physicalSize = size;
      await settle(tester);
    }

    Offset cellCenter(WidgetTester tester, int row, int col, {int cols = 11}) {
      final rect = tester.getRect(find.byType(BMBadge));
      return rect.topLeft +
          DrawGridLayout(rect.size, 11, cols).cellRect(row, col).center;
    }

    List<List<bool>> grid(WidgetTester tester) =>
        tester.widget<BMBadge>(find.byType(BMBadge)).provider.getDrawViewGrid();

    Finder tool(String label) => find.widgetWithText(DrawToolButton, label);

    testWidgets('draws on a square grid and can undo it', (tester) async {
      await pumpScreen(tester, const DrawBadge());
      final size = tester.getSize(find.byType(BMBadge));
      expect(size.width, size.height);
      expect(size.width, greaterThan(300));
      expect(orientations, isEmpty);

      await tester.tapAt(cellCenter(tester, 0, 0));
      final stroke = await tester.startGesture(cellCenter(tester, 10, 3));
      await stroke.moveTo(cellCenter(tester, 10, 10));
      await stroke.up();
      await tester.pump();
      expect(grid(tester)[0], [true, ...List.filled(10, false)]);
      expect(grid(tester)[10],
          [...List.filled(3, false), ...List.filled(8, true)]);

      await tester.tap(tool('Undo'));
      await tester.pump();
      expect(grid(tester)[10], everyElement(isFalse));
      expect(grid(tester)[0][0], isTrue);
      await tester.tap(tool('Redo'));
      await tester.pump();
      expect(grid(tester)[10][10], isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps a wide drawing whole when it is saved', (tester) async {
      final drawing = List.generate(11, (row) => List.generate(30, (col) => 1));
      File('${documents.path}/wide.json')
          .writeAsStringSync(jsonEncode(drawing));
      await pumpScreen(
          tester,
          DrawBadge(
              filename: 'wide.json', isSavedClipart: true, badgeGrid: drawing),
          size: const Size(780, 360));
      expect(orientations.last, [
        'DeviceOrientation.landscapeRight',
        'DeviceOrientation.landscapeLeft'
      ]);
      final size = tester.getSize(find.byType(BMBadge));
      expect(size.width / size.height, closeTo(4, 0.01));

      await tester.tapAt(cellCenter(tester, 5, 43, cols: 44));
      await tester.tap(tool('Save'));
      await settle(tester);
      final saved =
          jsonDecode(File('${documents.path}/wide.json').readAsStringSync())
              as List;
      expect(saved[0], [...List.filled(30, 1), ...List.filled(7, 0)]);
      expect(saved[5], [...List.filled(30, 1), ...List.filled(6, 0), 1]);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('keeps the tools of a wide drawing in one row on small phones',
        (tester) async {
      await pumpScreen(tester,
          DrawBadge(badgeGrid: List.generate(11, (_) => List.filled(30, 1))),
          size: const Size(568, 320));
      await tester.tap(tool('Shapes'));
      await tester.pump();
      expect(
          tester.getCenter(tool('Redo')).dy, tester.getCenter(tool('Draw')).dy);
      expect(tester.getSize(find.byType(BMBadge)).width, greaterThan(400));
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits phones and wide windows with all shapes shown',
        (tester) async {
      for (final size in const [
        Size(320, 568),
        Size(360, 780),
        Size(780, 360),
        Size(1280, 800),
      ]) {
        await pumpScreen(tester, const DrawBadge(), size: size);
        if (find.text('Triangle').evaluate().isEmpty) {
          await tester.tap(tool('Shapes'));
          await tester.pump();
        }
        expect(tester.takeException(), isNull, reason: '$size');
        final badge = tester.getSize(find.byType(BMBadge));
        expect(badge.width, closeTo(badge.height, 0.01), reason: '$size');
      }
    });
  });
}
