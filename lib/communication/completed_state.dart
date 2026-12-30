import 'package:badgemagic/communication/base_ble_state.dart';
import 'package:get_it/get_it.dart';
import 'package:universal_ble/universal_ble.dart';

import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';

class CompletedState extends NormalBleState {
  final bool isSuccess;
  final String message;

  /// The Next-Gen badge that stays connected for more commands.
  final BleDevice? connectedBadge;
  final bleDialogController = GetIt.instance<BleDialogController>();

  CompletedState(
      {required this.isSuccess, required this.message, this.connectedBadge});

  @override
  Future<BleState?> processState() async {
    if (isSuccess) {
      bleDialogController.update(BleDialogStatus.success, message);
    } else {
      bleDialogController.update(BleDialogStatus.error, message);
    }
    return null;
  }
}
