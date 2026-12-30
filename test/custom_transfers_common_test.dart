import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('boolToIntBitmap', () {
    test('maps true to 1 and false to 0', () {
      final image = [
        [true, false],
        [false, true],
      ];

      expect(boolToIntBitmap(image), [
        [1, 0],
        [0, 1],
      ]);
    });
  });

  group('blankFrame', () {
    test('uses the badge dimensions by default', () {
      final frame = blankFrame();

      expect(frame.length, animationBadgeHeight);
      expect(frame.first.length, animationBadgeWidth);
      expect(frame.every((row) => row.every((cell) => cell == false)), isTrue);
    });

    test('honours custom dimensions', () {
      final frame = blankFrame(2, 3);

      expect(frame.length, 2);
      expect(frame.first.length, 3);
    });
  });
}
