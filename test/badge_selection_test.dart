import 'dart:async';
import 'dart:typed_data';

import 'package:badgemagic/communication/badge_scanner.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/view/widgets/badge_picker.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:badgemagic/view/widgets/send_target.dart';
import 'package:badgemagic/view/widgets/transfer_dialog.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

class _FakeBle extends UniversalBlePlatform {
  bool scanning = false;
  int scanStarts = 0;
  final Set<String> unreachable = {};
  final Set<String> nextGen = {};
  final Set<String> failingWrites = {};
  final Set<String> hanging = {};
  final List<String> disconnects = [];
  Duration stopScanTime = Duration.zero;
  Duration availabilityTime = Duration.zero;
  bool poweredOn = true;
  bool canTurnOn = true;
  Duration turnOnTime = Duration.zero;
  final Set<String> connected = {};

  /// The badges that were written to, in order and without repeats.
  final List<String> written = [];

  void advertise(String id, {String? name = 'LSLED', int rssi = -50}) {
    if (!scanning) return;
    updateScanResult(BleDevice(
        deviceId: id, name: name, rssi: rssi, services: [globals.serviceUuid]));
  }

  @override
  Future<AvailabilityState> getBluetoothAvailabilityState() async {
    if (availabilityTime > Duration.zero) {
      await Future<void>.delayed(availabilityTime);
    }
    return poweredOn
        ? AvailabilityState.poweredOn
        : AvailabilityState.poweredOff;
  }

  @override
  Future<bool> enableBluetooth() async {
    if (canTurnOn) {
      unawaited(Future<void>.delayed(turnOnTime, () {
        poweredOn = true;
        updateAvailability(AvailabilityState.poweredOn);
      }));
    }
    return canTurnOn;
  }

  @override
  Future<void> startScan(
      {ScanFilter? scanFilter, PlatformConfig? platformConfig}) async {
    scanStarts++;
    scanning = true;
  }

  @override
  Future<void> stopScan() async {
    if (scanning && stopScanTime > Duration.zero) {
      await Future<void>.delayed(stopScanTime);
    }
    scanning = false;
  }

  @override
  Future<void> connect(String deviceId,
      {Duration? connectionTimeout,
      bool autoConnect = false,
      ConnectionPlatformConfig? platformConfig}) async {
    if (hanging.contains(deviceId)) return;
    final reachable = !unreachable.contains(deviceId);
    if (reachable) connected.add(deviceId);
    updateConnection(deviceId, reachable);
  }

  @override
  Future<void> disconnect(String deviceId) async {
    disconnects.add(deviceId);
    connected.remove(deviceId);
    updateConnection(deviceId, false);
  }

  @override
  Future<BleConnectionState> getConnectionState(String deviceId) async =>
      connected.contains(deviceId)
          ? BleConnectionState.connected
          : BleConnectionState.disconnected;

  @override
  Future<List<BleService>> discoverServices(
          String deviceId, bool withDescriptors,
          {DiscoverServicesPlatformConfig? platformConfig}) async =>
      [
        BleService(globals.serviceUuid, []),
        if (nextGen.contains(deviceId)) BleService(globals.ngServiceUuid, []),
      ];

  @override
  Future<void> writeValue(
      String deviceId,
      String service,
      String characteristic,
      Uint8List value,
      BleOutputProperty bleOutputProperty) async {
    if (failingWrites.contains(deviceId)) throw Exception('write failed');
    if (!written.contains(deviceId)) written.add(deviceId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const badgeA = 'aa:aa:aa:aa:aa:aa';
  const badgeB = 'bb:bb:bb:bb:bb:bb';
  const badgeC = 'cc:cc:cc:cc:cc:cc';
  late _FakeBle ble;
  BleDevice? picked;

  final badge = {
    'messages': [
      {
        'text': ['00386CC6C6FEC6C6C6C600'],
        'flash': false,
        'marquee': false,
        'speed': '0x70',
        'mode': '0x04',
        'invert': false,
      }
    ],
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ble = _FakeBle();
    picked = null;
    TestWidgetsFlutterBinding.ensureInitialized();
    UniversalBle.setInstance(ble);
    UniversalBle.queueType = QueueType.none;
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    GetIt.instance.registerLazySingleton<BleDialogController>(
        () => BleDialogController());
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> settle(WidgetTester tester, {int seconds = 1}) async {
    for (var i = 0; i < seconds * 10; i++) {
      // Futures of cancelled streams only complete outside the fake clock.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpApp(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(width, 780) * 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<BadgeScanProvider>.value(
        value: GetIt.instance<BadgeScanProvider>(),
        child: ScreenUtilInit(
          designSize: const Size(360, 690),
          builder: (_, __) => MaterialApp(
            scaffoldMessengerKey: globals.scaffoldMessengerKey,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(children: [
                  TextButton(
                    onPressed: () => runWithTransferDialog(
                        context,
                        () => BadgeMessageProvider().checkAndTransfer(
                            null,
                            null,
                            null,
                            null,
                            null,
                            null,
                            badge,
                            true,
                            context)),
                    child: const Text('Send'),
                  ),
                  TextButton(
                    onPressed: () async => picked = await showBadgePickerDialog(
                        context,
                        mode: BadgeScanMode.any,
                        allowedNames: []),
                    child: const Text('Pick one'),
                  ),
                  const SendTargetLine(),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  final dialog = find.byType(AlertDialog);
  final transfer = find.descendant(
      of: dialog, matching: find.widgetWithText(TextButton, 'Send'));

  Future<void> search(WidgetTester tester,
      {String button = 'Send', double width = 360}) async {
    await pumpApp(tester, width);
    await tester.tap(find.text(button));
    await settle(tester);
    ble.advertise(badgeA);
    await settle(tester);
  }

  testWidgets('A single badge is not used without being chosen',
      (tester) async {
    await search(tester);
    await settle(tester, seconds: 20);

    expect(find.text(badgeA), findsOneWidget);
    expect(tester.widget<TextButton>(transfer).onPressed, isNull);
    expect(ble.written, isEmpty);
    expect(ble.scanning, isTrue);
  });

  testWidgets('Only the chosen badge is written to', (tester) async {
    await search(tester);
    ble.advertise(badgeB);
    await settle(tester);

    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 10);

    expect(ble.written, [badgeB]);
    expect(ble.scanning, isFalse);
    expect(dialog, findsNothing);
  });

  testWidgets('Several badges are written to one after the other',
      (tester) async {
    ble.nextGen.add(badgeA);
    await search(tester);
    ble.advertise(badgeB);
    ble.advertise(badgeC);
    await settle(tester);

    await tester.tap(find.text(badgeA));
    await tester.tap(find.text(badgeC));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester);
    expect(find.text('Badge 1 of 2'), findsOneWidget);
    await settle(tester, seconds: 15);

    expect(ble.written, [badgeA, badgeC]);
    expect(ble.connected, isEmpty);
    expect(dialog, findsNothing);
  });

  testWidgets('A badge that fails is named and does not stop the others',
      (tester) async {
    ble.unreachable.add(badgeA);
    await search(tester);
    ble.advertise(badgeB);
    await settle(tester);

    await tester.tap(find.text(badgeA));
    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 25);

    expect(ble.written, [badgeB]);
    expect(
        find.text('Could not transfer to:\nLSLED ($badgeA)'), findsOneWidget);
  });

  testWidgets('One PIN is asked once and used for all chosen badges',
      (tester) async {
    SharedPreferences.setMockInitialValues({'secure_connection_pin': true});
    // The title of the PIN dialog needs more room in the wide test font.
    await search(tester, width: 800);
    ble.advertise(badgeB);
    await settle(tester);
    await tester.tap(find.text(badgeA));
    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 3);

    await tester.enterText(find.byType(TextFormField), '1234');
    await tester.tap(find.widgetWithText(TextButton, 'Send').last);
    await settle(tester, seconds: 15);

    expect(ble.written, [badgeA, badgeB]);
    expect(dialog, findsNothing);
  });

  testWidgets('Closing the PIN dialog skips all chosen badges', (tester) async {
    SharedPreferences.setMockInitialValues({'secure_connection_pin': true});
    // The title of the PIN dialog needs more room in the wide test font.
    await search(tester, width: 800);
    ble.advertise(badgeB);
    await settle(tester);
    await tester.tap(find.text(badgeA));
    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 3);

    await tester.tap(find.text('Cancel').last);
    await settle(tester, seconds: 10);

    expect(find.byType(TextFormField), findsNothing);
    expect(ble.written, isEmpty);
    expect(ble.connected, isEmpty);
    expect(dialog, findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('A cancelled transfer does not disturb the next one',
      (tester) async {
    ble.unreachable.add(badgeA);
    await search(tester);
    await tester.tap(find.text(badgeA));
    await tester.pump();
    await tester.tap(transfer);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Cancel'));
    await settle(tester);

    await tester.tap(find.text('Send'));
    await settle(tester);
    ble.advertise(badgeB);
    await settle(tester, seconds: 10);
    expect(find.text(badgeB), findsOneWidget);

    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 10);
    expect(ble.written, [badgeB]);
    expect(dialog, findsNothing);
  });

  testWidgets('Cancel does not wait for a badge that does not answer',
      (tester) async {
    SharedPreferences.setMockInitialValues({'secure_connection_pin': true});
    ble.hanging.add(badgeA);
    await search(tester);
    await tester.tap(find.text(badgeA));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 3);
    ble.disconnects.clear();
    await tester.tap(find.text('Cancel'));
    await settle(tester, seconds: 3);
    expect(ble.disconnects, [badgeA]);
    // The badge answers after all.
    ble.connected.add(badgeA);
    ble.updateConnection(badgeA, true);
    await settle(tester, seconds: 3);

    expect(dialog, findsNothing);
    expect(ble.written, isEmpty);
  });

  testWidgets('A Next-Gen badge that fails is disconnected', (tester) async {
    ble.nextGen.add(badgeA);
    ble.failingWrites.add(badgeA);
    await search(tester);
    ble.advertise(badgeB);
    await settle(tester);
    await tester.tap(find.text(badgeA));
    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(transfer);
    await settle(tester, seconds: 20);

    expect(ble.written, [badgeB]);
    expect(ble.connected, isEmpty);
  });

  testWidgets('A long list of failed badges fits on the screen',
      (tester) async {
    await search(tester);
    await tester.tap(find.text(badgeA));
    await tester.pump();
    GetIt.instance<BleDialogController>().update(
        BleDialogStatus.error, List.filled(40, 'LSLED ($badgeA)').join('\n'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(dialog, findsNothing);
    expect(ble.scanning, isFalse);
  });

  testWidgets('A second transfer is refused while the dialog is open',
      (tester) async {
    await pumpApp(tester, 360);
    final context = tester.element(find.text('Send'));
    final running = Completer<String>();
    final first = runWithTransferDialog(context, () => running.future);
    var secondStarted = false;
    final second = await runWithTransferDialog(context, () async {
      secondStarted = true;
      return 'second';
    });
    await settle(tester);

    expect(second, isNull);
    expect(secondStarted, isFalse);
    expect(dialog, findsOneWidget);
    running.complete('first');
    expect(await first, 'first');

    await tester.tap(find.text('Cancel'));
    await settle(tester);
    await tester.tap(find.text('Send'));
    await settle(tester);
    expect(dialog, findsOneWidget);
    expect(ble.scanning, isTrue);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
  });

  testWidgets('Cancel before the scan has started prevents it', (tester) async {
    ble.availabilityTime = const Duration(seconds: 2);
    await pumpApp(tester, 360);
    await tester.tap(find.text('Send'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ble.scanning, isFalse);
    await tester.tap(find.text('Cancel'));
    await settle(tester, seconds: 4);

    expect(dialog, findsNothing);
    expect(ble.scanStarts, 0);
  });

  testWidgets('Cancel in the list stops the search and sends nothing',
      (tester) async {
    await search(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester, seconds: 5);

    expect(dialog, findsNothing);
    expect(ble.scanning, isFalse);
    expect(ble.written, isEmpty);
  });

  testWidgets('Repeated advertisements do not repeat or rename a badge',
      (tester) async {
    await search(tester);
    ble.advertise(badgeA, name: null, rssi: -90);
    await settle(tester);

    expect(find.text(badgeA), findsOneWidget);
    expect(find.text('LSLED'), findsOneWidget);
    expect(find.byIcon(Icons.signal_cellular_alt_1_bar), findsOneWidget);
  });

  testWidgets('The list only shows badges with the names from the settings',
      (tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    GetIt.instance<BadgeScanProvider>()
      ..setBadgeNames(['Mine'])
      ..setMode(BadgeScanMode.specific);
    await search(tester);
    ble.advertise(badgeB, name: 'mine');
    await settle(tester);

    expect(find.text(badgeA), findsNothing);
    expect(find.text(badgeB), findsOneWidget);
  });

  testWidgets('The firmware picker returns exactly one badge', (tester) async {
    await search(tester, button: 'Pick one');
    ble.advertise(badgeB);
    await settle(tester);

    await tester.tap(find.text(badgeA));
    await tester.pump();
    await tester.tap(find.text(badgeB));
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Continue'));
    await settle(tester);

    expect(picked?.deviceId, badgeB);
    expect(ble.scanning, isFalse);
  });

  testWidgets('Tapping twice in the firmware picker closes only the picker',
      (tester) async {
    ble.stopScanTime = const Duration(milliseconds: 300);
    await search(tester, button: 'Pick one');
    await tester.tap(find.text(badgeA));
    await tester.pump();
    final confirm = find.widgetWithText(TextButton, 'Continue');
    await tester.tap(confirm);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(confirm);
    await tester.tap(find.text('Cancel'));
    await tester.binding.handlePopRoute();
    await settle(tester, seconds: 2);

    expect(picked?.deviceId, badgeA);
    expect(find.text('Pick one'), findsOneWidget);
  });

  testWidgets('The firmware picker says when no badge is found',
      (tester) async {
    await pumpApp(tester, 360);
    await tester.tap(find.text('Pick one'));
    await settle(tester, seconds: 17);

    expect(find.textContaining('Badge not found'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(dialog, findsNothing);
    expect(picked, isNull);
  });

  group('Send to', () {
    final settings = GetIt.instance.get<BadgeScanProvider>;

    Future<void> openTargets(WidgetTester tester) async {
      await pumpApp(tester, 360);
      await tester.tap(find.text('Change'));
      await settle(tester);
    }

    Finder line(String name) => find.descendant(
        of: find.byType(SendTargetLine),
        matching: find.textContaining(name, findRichText: true));

    testWidgets('a chosen badge gets every transfer', (tester) async {
      await openTargets(tester);
      expect(line('Ask every time'), findsOneWidget);
      ble.advertise(badgeA);
      ble.advertise(badgeB, name: 'Mine');
      await settle(tester);
      await tester.tap(find.text('Mine'));
      await settle(tester);
      expect(line('Mine'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(ble.scanning, isFalse);

      await tester.tap(find.text('Send'));
      await settle(tester);
      ble.advertise(badgeA);
      await settle(tester);
      expect(ble.written, isEmpty);
      ble.advertise(badgeB, name: 'Mine');
      await settle(tester, seconds: 10);
      expect(ble.written, [badgeB]);
      expect(dialog, findsNothing);
    });

    testWidgets('a chosen badge is found whatever names are allowed',
        (tester) async {
      await pumpApp(tester, 360);
      settings()
        ..setMode(BadgeScanMode.specific)
        ..setSendTarget(SendTarget.badge, badge: (id: badgeB, name: 'Mine'));
      await tester.tap(find.text('Send'));
      await settle(tester);
      ble.advertise(badgeB, name: 'Renamed');
      await settle(tester, seconds: 10);
      expect(ble.written, [badgeB]);
    });

    testWidgets('a missing badge is named', (tester) async {
      await pumpApp(tester, 360);
      settings()
          .setSendTarget(SendTarget.badge, badge: (id: badgeB, name: 'Mine'));
      await tester.tap(find.text('Send'));
      await settle(tester);
      ble.advertise(badgeA);
      await settle(tester, seconds: 17);
      expect(find.textContaining('Mine was not found'), findsOneWidget);
      expect(ble.written, isEmpty);
    });

    testWidgets('the first badge found is used if wanted', (tester) async {
      await openTargets(tester);
      await tester.tap(find.text('First badge found'));
      await settle(tester);
      await tester.tap(find.text('Send'));
      await settle(tester);
      ble.advertise(badgeB);
      ble.advertise(badgeA);
      await settle(tester, seconds: 10);
      expect(ble.written, [badgeB]);
    });

    testWidgets('the choice is kept for the next start', (tester) async {
      await pumpApp(tester, 360);
      await settings()
          .setSendTarget(SendTarget.badge, badge: (id: badgeB, name: 'Mine'));
      final next = BadgeScanProvider();
      await settle(tester);
      expect(next.sendTarget, SendTarget.badge);
      expect(next.targetBadge, (id: badgeB, name: 'Mine'));

      await settings().setSendTarget(SendTarget.ask);
      final last = BadgeScanProvider();
      await settle(tester);
      expect(last.sendTarget, SendTarget.ask);
      expect(last.targetBadge, isNull);
    });

    testWidgets('a badge out of reach stays listed and can be left',
        (tester) async {
      await pumpApp(tester, 360);
      settings()
          .setSendTarget(SendTarget.badge, badge: (id: badgeB, name: 'Mine'));
      await settle(tester);
      await tester.tap(find.text('Change'));
      await settle(tester, seconds: 16);
      expect(find.text(badgeB), findsOneWidget);
      expect(ble.scanning, isFalse);

      await tester.tap(find.text('Scan again'));
      await settle(tester);
      expect(ble.scanning, isTrue);
      ble.advertise(badgeB, name: 'Mine');
      await settle(tester);
      expect(find.text(badgeB), findsOneWidget);

      await tester.tap(find.text('Ask every time'));
      await settle(tester);
      expect(settings().targetBadge, isNull);
      expect(line('Ask every time'), findsOneWidget);
    });

    testWidgets('closing the list ends the search', (tester) async {
      await openTargets(tester);
      expect(ble.scanning, isTrue);
      await tester.tapAt(const Offset(180, 10));
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(ble.scanning, isFalse);
      expect(settings().sendTarget, SendTarget.ask);
    });

    for (final (name, chooses) in [
      ('choosing a badge', true),
      ('closing the list', false),
    ]) {
      testWidgets('a transfer right after $name keeps its search',
          (tester) async {
        await openTargets(tester);
        ble.advertise(badgeA);
        await settle(tester);
        chooses
            ? await tester.tap(find.text(badgeA))
            : await tester.tapAt(const Offset(180, 10));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        // The sheet still slides out over the button.
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Send'))
            .onPressed!();
        await settle(tester, seconds: 2);
        expect(find.byType(BottomSheet), findsNothing);
        expect(ble.scanning, isTrue);
        await settle(tester, seconds: 16);
      });
    }

    testWidgets('a search that was stopped at once does not start',
        (tester) async {
      final scanner =
          BadgeScanner(mode: BadgeScanMode.any, allowedNames: const []);
      final started = scanner.start();
      await scanner.stop();
      await started;
      expect(ble.scanStarts, 0);
      expect(ble.scanning, isFalse);
    });

    testWidgets('fits next to long names and big letters', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openTargets(tester);
      ble.advertise(badgeA, name: 'A badge with a very long name');
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(badgeA));
      await tester.pump();
      await tester.tap(find.text(badgeA));
      await settle(tester);
      expect(line('A badge with'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says that Bluetooth is off', (tester) async {
      ble
        ..poweredOn = false
        ..canTurnOn = false;
      await openTargets(tester);
      expect(find.text('Please turn on Bluetooth'), findsOneWidget);
      expect(ble.scanning, isFalse);
      ble.canTurnOn = true;
      await tester.tap(find.text('Scan again'));
      await settle(tester);
      expect(ble.scanning, isTrue);
    });

    testWidgets('a transfer goes on after Bluetooth was turned on',
        (tester) async {
      ble
        ..poweredOn = false
        ..turnOnTime = const Duration(milliseconds: 500);
      await pumpApp(tester, 360);
      await tester.tap(find.text('Send'));
      await settle(tester, seconds: 2);
      ble.advertise(badgeA);
      await settle(tester);
      expect(find.text(badgeA), findsOneWidget);
    });
  });
}
