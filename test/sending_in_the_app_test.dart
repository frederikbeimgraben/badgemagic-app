import 'dart:io';
import 'dart:typed_data';

import 'package:badgemagic/others/badge_firmware.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import 'utils/app_harness.dart';

/// One Next-Gen badge. Like a real one, it cannot be found while connected.
class _FakeBle extends UniversalBlePlatform {
  bool isConnected = false;
  bool isNextGen = true;

  /// The bytes of every transfer.
  final List<List<int>> transfers = [];

  @override
  Future<AvailabilityState> getBluetoothAvailabilityState() async =>
      AvailabilityState.poweredOn;

  @override
  Future<void> startScan(
      {ScanFilter? scanFilter, PlatformConfig? platformConfig}) async {
    if (isConnected) return;
    updateScanResult(BleDevice(
        deviceId: 'badge',
        name: 'LSLED',
        rssi: -50,
        services: [globals.serviceUuid]));
  }

  @override
  Future<void> stopScan() async {}

  @override
  Future<void> connect(String deviceId,
      {Duration? connectionTimeout,
      bool autoConnect = false,
      ConnectionPlatformConfig? platformConfig}) async {
    isConnected = true;
    transfers.add([]);
    updateConnection(deviceId, true);
  }

  @override
  Future<void> disconnect(String deviceId) async {
    isConnected = false;
    updateConnection(deviceId, false);
  }

  @override
  Future<BleConnectionState> getConnectionState(String deviceId) async =>
      isConnected
          ? BleConnectionState.connected
          : BleConnectionState.disconnected;

  @override
  Future<List<BleService>> discoverServices(
          String deviceId, bool withDescriptors,
          {DiscoverServicesPlatformConfig? platformConfig}) async =>
      [
        BleService(globals.serviceUuid, []),
        if (isNextGen) BleService(globals.ngServiceUuid, []),
      ];

  @override
  Future<void> writeValue(
      String deviceId,
      String service,
      String characteristic,
      Uint8List value,
      BleOutputProperty bleOutputProperty) async {
    transfers.last.addAll(value);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpApp();
  late _FakeBle ble;

  setUp(() {
    ble = _FakeBle();
    UniversalBle.setInstance(ble);
    UniversalBle.queueType = QueueType.none;
    GetIt.instance.registerLazySingleton<BleDialogController>(
        () => BleDialogController());
    File('${documents.path}/Name tag.json').writeAsStringSync(savedBadge);
  });

  Future<void> open(WidgetTester tester) async {
    await pumpMain(tester);
    GetIt.instance<BadgeScanProvider>().setSendTarget(SendTarget.first);
    images.getController().text = 'Hello';
    await settle(tester);
  }

  Future<void> tapAndWait(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    // Many frames take a while to write.
    for (var i = 0; i < 40; i++) {
      await settle(tester);
      if (find.byType(AlertDialog).evaluate().isEmpty ||
          find.byType(TextFormField).evaluate().isNotEmpty) {
        break;
      }
    }
    // The message about the result covers the buttons for 3 seconds.
    for (var i = 0; i < 10; i++) {
      await settle(tester);
      if (find.byType(SnackBar).evaluate().isEmpty) break;
    }
  }

  AnimationBadgeProvider editor(WidgetTester tester) => tester
      .element(find.byType(BadgeTextInputField, skipOffstage: false))
      .read<AnimationBadgeProvider>();

  Future<void> openPage(WidgetTester tester, AppPage page) async {
    GetIt.instance<MainNavigation>().open(page);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('controls open for text, scenes and saved badges alike',
      (tester) async {
    await open(tester);
    final starts = <String, Future<void> Function()>{
      'text': () => tapAndWait(tester, find.text('Send to badge')),
      'scene': () {
        editor(tester).setAnimationMode(animationMap[26]);
        return tapAndWait(tester, find.text('Send to badge'));
      },
      'saved badge': () async {
        await openPage(tester, AppPage.library);
        await tapAndWait(tester, find.text('Send'));
        await openPage(tester, AppPage.create);
      },
    };
    var sent = 0;
    for (final MapEntry(key: name, value: send) in starts.entries) {
      // The badge of the last transfer is still connected here.
      await send();
      expect(ble.transfers, hasLength(++sent), reason: name);
      expect(ble.transfers.last, isNotEmpty, reason: name);
      expect(find.byTooltip('Disconnect'), findsOneWidget, reason: name);
      expect(ble.isConnected, isTrue, reason: name);
      // The next badge can be saved and sent without disconnecting first.
      if (name == 'text') {
        expect(find.text('Save').hitTestable(), findsOneWidget);
      }
      expect(find.text('Send to badge').hitTestable(), findsOneWidget,
          reason: name);
    }

    await tapAndWait(tester, find.byTooltip('Disconnect'));
    expect(find.byTooltip('Disconnect'), findsNothing);
    expect(ble.isConnected, isFalse);
    await close(tester);
  });

  testWidgets('the preview takes on the speed of the badge that was sent to',
      (tester) async {
    addTearDown(() => lastBadgeFirmware.value = BadgeFirmware.manufacturer);
    await open(tester);
    expect(lastBadgeFirmware.value, BadgeFirmware.manufacturer);
    await tapAndWait(tester, find.text('Send to badge'));
    expect(ble.transfers, hasLength(1));
    expect(lastBadgeFirmware.value, BadgeFirmware.open);
    await tapAndWait(tester, find.byTooltip('Disconnect'));

    ble.isNextGen = false;
    await tapAndWait(tester, find.text('Send to badge'));
    expect(ble.transfers, hasLength(2));
    expect(lastBadgeFirmware.value, BadgeFirmware.manufacturer);
    await close(tester);
  });

  testWidgets('a scene asks for the PIN like text does', (tester) async {
    await open(tester);
    (await SharedPreferences.getInstance())
        .setBool('secure_connection_pin', true);
    editor(tester).setAnimationMode(animationMap[26]);
    await tapAndWait(tester, find.text('Send to badge'));
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await settle(tester);
    await close(tester);
  });

  testWidgets('text goes straight to the connected badge', (tester) async {
    await open(tester);
    await tapAndWait(tester, find.text('Send to badge'));
    final before = ble.transfers.single.length;
    await tester.runAsync(() => editor(tester).sendDirectLegacyUpdate(
          text: 'New',
          badgeData: BadgeMessageProvider(),
          flash: false,
          marquee: false,
          invert: false,
          speed: 1,
        ));
    expect(ble.transfers.single.length, greaterThan(before));
    await close(tester);
  });

  testWidgets('quick changes of the text do not mix on the badge',
      (tester) async {
    await open(tester);
    await tapAndWait(tester, find.text('Send to badge'));
    final before = ble.transfers.single.length;
    Future<void> update(String text) => editor(tester).sendDirectLegacyUpdate(
          text: text,
          badgeData: BadgeMessageProvider(),
          flash: false,
          marquee: false,
          invert: false,
          speed: 1,
        );
    await tester.runAsync(() => Future.wait([
          for (final text in ['First', 'Skipped', 'Last']) update(text),
        ]));
    final written = String.fromCharCodes(ble.transfers.single.skip(before));
    // Each update starts with "wang". The second one was already outdated.
    final starts = 'wang'.allMatches(written).map((m) => m.start).toList();
    expect(starts, hasLength(2));
    expect(starts.last, greaterThan(64));
    expect(starts.last % 16, 0);
    await close(tester);
  });

  testWidgets('a send without a message keeps the badge connected',
      (tester) async {
    await open(tester);
    await tapAndWait(tester, find.text('Send to badge'));
    images.getController().text = '';
    await settle(tester);
    await tester.tap(find.text('Send to badge'));
    await settle(tester);
    expect(ble.isConnected, isTrue);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.byTooltip('Disconnect'), findsOneWidget);
    await close(tester);
  });

  testWidgets('an emoji from the library does not lose text behind a scene',
      (tester) async {
    await open(tester);
    images.hideText(motion: 0);
    expect(images.getController().text, isEmpty);
    images.insertText('!');
    expect(images.getController().text, contains('Hello'));
    expect(images.getController().text, contains('!'));
    await close(tester);
  });

  test('a renamed badge keeps being the target, with its new name', () {
    final settings = GetIt.instance<BadgeScanProvider>()
      ..setSendTarget(SendTarget.badge, badge: (id: 'badge', name: 'Old'))
      ..renameTargetBadge('other', 'Wrong')
      ..renameTargetBadge('badge', 'New');
    expect(settings.targetBadge?.name, 'New');
  });
}
