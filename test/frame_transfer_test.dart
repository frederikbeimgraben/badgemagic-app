import 'dart:typed_data';

import 'package:badgemagic/badge_animation/loop/ani_snake.dart';
import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/communication/transfer_cancellation.dart';
import 'package:badgemagic/communication/write_state.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/custom_transfers/badge_frames.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/others/custom_transfers/frame_transfer.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

class _FakeBle extends UniversalBlePlatform {
  final Set<String> nextGen = {};
  final Map<String, List<int>> written = {};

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
    written.putIfAbsent(deviceId, () => []).addAll(value);
  }

  @override
  Future<AvailabilityState> getBluetoothAvailabilityState() async =>
      AvailabilityState.poweredOn;

  @override
  Future<void> disconnect(String deviceId) async =>
      updateConnection(deviceId, false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CapturingBadgeData extends BadgeMessageProvider {
  DataTransferManager? manager;

  @override
  Future<CompletedState?> transferData(DataTransferManager manager,
      {BuildContext? context, TransferCancellation? cancellation}) async {
    this.manager = manager;
    return null;
  }
}

void main() {
  testWidgets('each badge gets frames as wide as its firmware expects',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final ble = _FakeBle()..nextGen.addAll(['open 1', 'open 2']);
    UniversalBle.setInstance(ble);
    UniversalBle.queueType = QueueType.none;
    setupLocator();
    addTearDown(GetIt.instance.reset);
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    GetIt.instance.registerLazySingleton<BleDialogController>(
        () => BleDialogController());

    final snake = SnakeAnimation();
    final manager = FrameTransferManager((frameWidth) => framesToMessage(
        badgeFrames(snake)!, Speed.eight,
        frameWidth: frameWidth));

    // One manager for all badges: nothing of the last badge may stick.
    for (final id in ['open 1', 'manufacturer', 'open 2']) {
      final badge = BleDevice(deviceId: id, name: 'Same name');
      manager.clearConnectedDevice();
      manager.connectedDevice = badge;
      Object? result;
      WriteState(
        manager: manager,
        device: badge,
        cancellation: TransferCancellation(),
      ).process().then((state) => result = state);
      for (int i = 0; i < 300 && result == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect((result! as CompletedState).isSuccess, isTrue, reason: id);
      final payload = ble.written[id]!;
      final int frameWidth = id == 'manufacturer' ? 48 : 44;
      expect(payload[16] << 8 | payload[17], snake.frameCount * frameWidth ~/ 8,
          reason: id);
    }
  });

  testWidgets('older animations and GIFs are sent with speed and effects',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    UniversalBle.setInstance(_FakeBle());
    UniversalBle.queueType = QueueType.none;
    setupLocator();
    addTearDown(GetIt.instance.reset);
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    GetIt.instance.registerLazySingleton<BleDialogController>(
        () => BleDialogController());
    await tester.pumpWidget(const SizedBox());

    final provider = AnimationBadgeProvider();
    final dial = SpeedDialProvider(provider)..setDialValue(3);
    final feet = animationMap[14]!;
    final gif = List.generate(4, (i) => blankFrame()..[i][i] = true);
    final starts = <void Function(), List<List<List<bool>>>>{
      () => provider.setAnimationMode(feet): badgeFrames(feet)!,
      () => provider.playGif(gif): gif,
    };
    for (final MapEntry(key: start, value: frames) in starts.entries) {
      start();
      final badgeData = _CapturingBadgeData();
      await provider.handleAnimationTransfer(
        badgeData: badgeData,
        inlineImageProvider: GetIt.instance<InlineImageProvider>(),
        speedDialProvider: dial,
        flash: true,
        marquee: false,
        invert: true,
        context: tester.element(find.byType(SizedBox)),
      );

      final sent = badgeData.manager!.data.messages.single;
      final expected = framesToMessage(frames, Speed.three,
          flash: true, marquee: false, invert: true);
      expect(sent.toJson(), expected.toJson());
    }
    provider.dispose();
  });
}
