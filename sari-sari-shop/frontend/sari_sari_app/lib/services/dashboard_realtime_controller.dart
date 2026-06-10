import 'dart:async';

import 'package:flutter/foundation.dart';



/// Central controller to listen to SSE events and trigger lightweight refresh.
class DashboardRealtimeController extends ChangeNotifier {
  DashboardRealtimeController({
    required RealtimeSseService sseService,
  }) : _sseService = sseService;

  final RealtimeSseService _sseService;

  StreamSubscription<RealtimeSseEvent>? _sub;
  String? _storeId;

  bool get isConnected => _sub != null;

  /// Call when the dashboard screen mounts.
  Future<void> connect(
      {required String storeId, VoidCallback? onAnyEvent}) async {
    if (_storeId == storeId && _sub != null) return;

    await disconnect();

    _storeId = storeId;

    _sub = _sseService.connect(storeId: storeId).listen((event) {
      // Notify listeners for any event. Screens can decide what to re-fetch.
      if (onAnyEvent != null) onAnyEvent();
      notifyListeners();
    }, onError: (e) {
      debugPrint('SSE error: $e');
    });
  }

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    _storeId = null;
  }
}

class RealtimeSseEvent {
}

class RealtimeSseService {
  connect({required String storeId}) {}
}
