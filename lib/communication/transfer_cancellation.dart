import 'dart:async';

class TransferCancellation {
  static TransferCancellation? _active;

  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  /// The token of the transfer that was started last.
  static TransferCancellation get current => _active ?? startNew();

  /// Starts a transfer and cancels the previous one, if it is still running.
  static TransferCancellation startNew() {
    _active?.cancel();
    final token = TransferCancellation();
    _active = token;
    return token;
  }

  static void cancelActive() {
    _active?.cancel();
  }
}
