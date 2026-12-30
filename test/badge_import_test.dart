import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'utils/app_harness.dart';

base class _File extends PlatformFile {
  final File file;
  _File(this.file);

  @override
  String get name => file.uri.pathSegments.last;

  @override
  Uri get uri => file.uri;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Picker extends FilePickerPlatform {
  final List<PlatformFile> files;
  _Picker(this.files);

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async =>
      files;
}

void main() {
  setUpApp();
  late Directory downloads;
  setUp(() => downloads = Directory.systemTemp.createTempSync('downloads'));
  tearDown(() => downloads.deleteSync(recursive: true));

  Future<bool> import(String name, List<int> bytes) {
    final file = File('${downloads.path}/$name')..writeAsBytesSync(bytes);
    FilePickerPlatform.instance = _Picker([_File(file)]);
    return FileHelper().importBadgeData();
  }

  Map<String, dynamic> stored(String name) =>
      jsonDecode(File('${documents.path}/$name.json').readAsStringSync());

  test('an imported badge keeps its font, size and inversion', () async {
    final badge = jsonDecode(savedBadge) as Map<String, dynamic>;
    badge['messages'][0]['invert'] = true;
    badge.addAll({'font': 'Orbitron', 'textSize': 'large'});
    expect(await import('Talk.json', utf8.encode(jsonEncode(badge))), isTrue);
    expect(stored('Talk'), containsPair('font', 'Orbitron'));
    expect(stored('Talk'), containsPair('textSize', 'large'));
    expect(stored('Talk')['messages'][0]['invert'], isTrue);
  });

  test('an import does not replace a badge of the same name', () async {
    final mine = File('${documents.path}/Talk.json')..writeAsStringSync('mine');
    expect(await import('Talk.json', utf8.encode(savedBadge)), isTrue);
    expect(mine.readAsStringSync(), 'mine');
    expect(documents.listSync().whereType<File>(), hasLength(2));
  });

  testWidgets('a file that is no badge is refused', (tester) async {
    await pumpApp(tester, const Scaffold());
    final result =
        await tester.runAsync(() => import('Talk.json', utf8.encode('{}')));
    await settle(tester);
    expect(result, isFalse);
    expect(documents.listSync().whereType<File>(), isEmpty);
    expect(
        find.text(
            'Could not import this file. Please choose a badge file or a GIF.'),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  test('a GIF becomes one message with a frame per picture', () async {
    final gif = img.Image(width: 44, height: 11);
    gif.setPixelRgb(0, 2, 255, 255, 255);
    final second = img.Image(width: 44, height: 11)
      ..setPixelRgb(43, 5, 255, 255, 255);
    gif.addFrame(second);
    final bytes = Uint8List.fromList(img.encodeGif(gif));
    expect(await import('Dots.GIF', bytes), isTrue);

    final message = Data.fromJson(stored('Dots')).messages.single;
    expect(message.mode, Mode.animation);
    final strip = hexStringToBool(message.text.join());
    expect(strip.first.length, 2 * 48);
    expect(strip[2][0], isTrue);
    expect(strip[5][48 + 43], isTrue);
  });
}
