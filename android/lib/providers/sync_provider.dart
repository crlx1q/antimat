import 'package:flutter/foundation.dart';

class SyncProvider extends ChangeNotifier {
  int _activeRequests = 0;

  bool get isSyncing => _activeRequests > 0;

  void startSync() {
    _activeRequests++;
    if (_activeRequests == 1) {
      notifyListeners();
    }
  }

  void endSync() {
    if (_activeRequests > 0) {
      _activeRequests--;
      if (_activeRequests == 0) {
        notifyListeners();
      }
    }
  }
}
