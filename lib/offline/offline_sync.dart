import 'dart:async';

import 'package:flutter/widgets.dart';

abstract interface class OfflineSynchronizer {
  Future<bool> synchronize({bool refresh = false});

  Future<bool> hasPending();
}

class OfflineSyncService with WidgetsBindingObserver {
  OfflineSyncService(this.synchronizers);

  final List<OfflineSynchronizer> synchronizers;
  Timer? _timer;
  bool _running = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(
      const Duration(seconds: 15),
      (_) => _syncPending(),
    );
    unawaited(_syncPending());
  }

  Future<void> _syncPending() async {
    if (_running) return;
    _running = true;
    try {
      for (final synchronizer in synchronizers) {
        if (await synchronizer.hasPending()) {
          await synchronizer.synchronize();
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _syncAll({bool refresh = false}) async {
    if (_running) return;
    _running = true;
    try {
      for (final synchronizer in synchronizers) {
        await synchronizer.synchronize(refresh: refresh);
      }
    } finally {
      _running = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncAll(refresh: true));
    }
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}

String newOfflineOperationId(String scope) =>
    '$scope-${DateTime.now().microsecondsSinceEpoch}';
