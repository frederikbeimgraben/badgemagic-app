import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/others/data_to_bytearray_converter.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:universal_ble/universal_ble.dart';
import 'package:get_it/get_it.dart';

class DataTransferManager {
  final Data data;

  BleDevice? connectedDevice;

  /// Whether the connected badge has the next-gen service, which only the open
  /// firmware offers. It is null while that is unknown.
  bool? isNextGenBadge;

  final BadgeMessageProvider badgeData = BadgeMessageProvider();
  final DataToByteArrayConverter converter = DataToByteArrayConverter();
  final FileHelper fileHelper = FileHelper();
  final InlineImageProvider controllerData =
      GetIt.instance<InlineImageProvider>();

  DataTransferManager(this.data);

  Future<List<List<int>>> generateDataChunk() async {
    return converter.convert(data);
  }

  /// Helper to clear the currently connected device.
  void clearConnectedDevice() {
    connectedDevice = null;
    isNextGenBadge = null;
  }
}

class RawDataTransferManager extends DataTransferManager {
  String pin;
  bool cancelledByUser = false;
  final Data textData;

  RawDataTransferManager({required this.pin, required this.textData})
      : super(textData);

  @override
  Future<List<List<int>>> generateDataChunk() async {
    List<List<int>> textChunks = await converter.convert(textData);

    List<String> pinHex = pin.codeUnits
        .map((char) => char.toRadixString(16).padLeft(2, '0'))
        .toList();

    while (pinHex.length < 16) {
      pinHex.add("00");
    }
    List<int> parsedPinBytes =
        pinHex.map((h) => int.parse(h, radix: 16)).toList();
    return [parsedPinBytes, ...textChunks];
  }
}
