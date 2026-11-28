import 'package:flutter_riverpod/flutter_riverpod.dart';

class SessionExpirationBus {
  Future<void> Function()? _handler;

  void register(Future<void> Function() handler) {
    _handler = handler;
  }

  void unregister() {
    _handler = null;
  }

  Future<void> expire() async {
    final handler = _handler;
    if (handler != null) {
      await handler();
    }
  }
}

final sessionExpirationBusProvider = Provider<SessionExpirationBus>(
  (ref) => SessionExpirationBus(),
);
