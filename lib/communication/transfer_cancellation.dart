import 'dart:async';

class TransferCancellation {
  static TransferCancellation? _active;

  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  static TransferCancellation startNew() {
    final token = TransferCancellation();
    _active = token;
    return token;
  }

  static void cancelActive() {
    _active?.cancel();
  }
}
