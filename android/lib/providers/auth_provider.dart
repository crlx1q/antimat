import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _api;
  final LocalStorageService _storage;

  bool _isLoading = true;
  bool _isAuthenticated = false;
  bool _isOffline = false;
  bool _isOfflineMode = false; // User chose to continue offline
  Map<String, dynamic>? _user;
  String? _error;
  Timer? _heartbeatTimer;

  AuthProvider(this._api, this._storage) {
    _init();
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    if (!_isAuthenticated || _isOffline) return;
    
    // Immediate ping to mark user online right after init/login
    _api.ping(recording: false);

    _heartbeatTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_isAuthenticated && !_isOffline) {
        // Heartbeat only updates lastSeen on server, doesn't send recording flag
        _api.ping();
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  bool get isOffline => _isOffline;
  bool get isOfflineMode => _isOfflineMode;
  Map<String, dynamic>? get user => _user;
  String? get error => _error;

  String get userName => _user?['name'] ?? 'Пользователь';
  String get userEmail => _user?['email'] ?? '';
  String? get userId {
    if (_user == null) return null;
    return _user!['_id']?.toString() ?? _user!['id']?.toString();
  }

  int get penaltyAmount => _user?['penaltyAmount'] ?? 100;
  int get totalDebt => _user?['totalDebt'] ?? 0;
  bool get isPremium => _user?['isPremium'] ?? false;
  DateTime? get premiumExpiresAt {
    final raw = _user?['premiumExpiresAt'];
    if (raw == null) return null;
    try {
      return DateTime.parse(raw.toString());
    } catch (_) {
      return null;
    }
  }

  int? get premiumDaysLeft {
    final expiry = premiumExpiresAt;
    if (expiry == null) return null;
    final diff = expiry.difference(DateTime.now()).inDays;
    return diff >= 0 ? diff : 0;
  }
  int get wordLimit => _user?['wordLimit'] ?? 10;
  List<dynamic> get bannedWords => _user?['bannedWords'] ?? [];

  Future<void> _init() async {
    try {
      final token = _storage.getToken();
      debugPrint('[AuthProvider] _init start, token=${token != null}');

      if (token != null) {
        _api.setToken(token);
        try {
          // Добавляем timeout чтобы не зависнуть на запросе
          final response = await _api.getMe().timeout(
            const Duration(seconds: 10),
            onTimeout: () => {'success': false, 'timeout': true},
          );
          debugPrint('[AuthProvider] getMe response: $response');
          
          if (response['success'] == true && response['data'] != null) {
            final user = response['data']['user'];
            // Normalize user ID
            if (user['id'] != null && user['_id'] == null) {
              user['_id'] = user['id'];
            }
          _user = user;
          _isAuthenticated = true;
          _isOffline = false;
          // Кэшируем пользователя для offline режима
          await _storage.cacheUser(user);
          _startHeartbeat();
        } else if (response['timeout'] == true) {
            // Timeout - используем кэшированные данные
            _isOffline = true;
            _user = _storage.getCachedUser();
            if (_user != null) {
              _isAuthenticated = true;
            }
          } else {
            await _storage.clearAuth();
          }
        } catch (e) {
          print('[AuthProvider] Init error: $e');
          // Check if it's a connection error
          if (_api.isConnectionError(e)) {
            _isOffline = true;
            // Load cached user data for offline mode
            _user = _storage.getCachedUser();
            if (_user != null) {
              _isAuthenticated = true;
            }
          } else {
            // Token might be expired, clear auth
            await _storage.clearAuth();
          }
        }
      }
    } catch (e) {
      print('[AuthProvider] Critical init error: $e');
      // В случае критической ошибки - очищаем все
      await _storage.clearAuth();
    }

    _isLoading = false;
    notifyListeners();
  }

  void continueOffline() {
    _isOfflineMode = true;
    notifyListeners();
  }

  Future<void> syncOnReconnect(Function? onSyncPenalties) async {
    if (!_isOffline) return;
    
    try {
      final response = await _api.getMe();
      if (response['success'] == true) {
        final user = response['data']['user'];
        if (user['id'] != null && user['_id'] == null) {
          user['_id'] = user['id'];
        }
        _user = user;
        _isAuthenticated = true;
        _isOffline = false;
        _isOfflineMode = false;
        await _storage.cacheUser(user);
        _startHeartbeat();
        notifyListeners();
        
        // Trigger penalty sync
        if (onSyncPenalties != null) {
          await onSyncPenalties();
        }
      }
    } catch (e) {
      // Still offline
    }
  }

  Future<bool> register(String email, String password, String name) async {
    _error = null;
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.register(email, password, name);

      if (response['success'] == true) {
        final token = response['data']['token'];
        final user = response['data']['user'];

        // Normalize user ID (server returns 'id', but we need '_id' for consistency)
        if (user['id'] != null && user['_id'] == null) {
          user['_id'] = user['id'];
        }

        _api.setToken(token);
        await _storage.setToken(token);

        _user = user;
        _isAuthenticated = true;
        _isOffline = false;
        _isLoading = false;
        _startHeartbeat();
        notifyListeners();

        // Send FCM token if present
        await _sendPushTokenIfAvailable();
        return true;
      } else {
        _error = response['message'] ?? 'Ошибка регистрации';
      }
    } catch (e) {
      _error = _parseError(e);
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> login(String email, String password) async {
    _error = null;
    _isLoading = true;
    _isOffline = false;
    notifyListeners();

    try {
      final response = await _api.login(email, password);

      if (response['success'] == true) {
        final token = response['data']['token'];
        final user = response['data']['user'];

        // Normalize user ID (server returns 'id', but we need '_id' for consistency)
        if (user['id'] != null && user['_id'] == null) {
          user['_id'] = user['id'];
        }

        _api.setToken(token);
        await _storage.setToken(token);

        _user = user;
        _isAuthenticated = true;
        _isOffline = false;
        _isLoading = false;

        // Sync words to local storage
        final words =
            (user['bannedWords'] as List?)
                ?.map((w) => w['word'] as String)
                .toList() ??
            [];
        await _storage.setWords(words);
        await _storage.setPenaltyAmount(user['penaltyAmount'] ?? 100);
        
        // Cache user for offline mode
        await _storage.cacheUser(user);

        // Send FCM token if present
        await _sendPushTokenIfAvailable();

        // Start heartbeat to keep online status
        _startHeartbeat();

        // Notify listeners immediately after setting authenticated
        notifyListeners();
        return true;
      } else {
        _error = response['message'] ?? 'Ошибка входа';
      }
    } catch (e) {
      if (_api.isConnectionError(e)) {
        _isOffline = true;
        _error = 'Сервер недоступен. Проверьте подключение к интернету.';
      } else {
        _error = _parseError(e);
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> checkConnection() async {
    try {
      final response = await _api.getMe();
      if (response['success'] == true) {
        _isOffline = false;
        notifyListeners();
      }
    } catch (e) {
      if (_api.isConnectionError(e)) {
        _isOffline = true;
        notifyListeners();
      }
    }
  }

  Future<void> logout() async {
    _stopHeartbeat();
    _api.setToken(null);
    await _storage.clearAuth();
    await _storage.setFcmToken(null);

    _user = null;
    _isAuthenticated = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopHeartbeat();
    super.dispose();
  }

  Future<void> refreshUser() async {
    try {
      final response = await _api.getMe();
      if (response['success'] == true) {
        _user = response['data']['user'];
        notifyListeners();
      }
    } catch (e) {
      // Ignore refresh errors
    }
  }

  Future<bool> updateSettings({
    int? penaltyAmount,
    String? theme,
    bool? soundEnabled,
    bool? notificationsEnabled,
  }) async {
    try {
      final settings = <String, dynamic>{};
      if (penaltyAmount != null) settings['penaltyAmount'] = penaltyAmount;
      if (theme != null) settings['theme'] = theme;
      if (soundEnabled != null) settings['soundEnabled'] = soundEnabled;
      if (notificationsEnabled != null)
        settings['notificationsEnabled'] = notificationsEnabled;

      final response = await _api.updateSettings(settings);

      if (response['success'] == true) {
        if (penaltyAmount != null) {
          _user?['penaltyAmount'] = response['data']['penaltyAmount'];
          await _storage.setPenaltyAmount(response['data']['penaltyAmount']);
        }
        notifyListeners();
        return true;
      }
    } catch (e) {
      _error = _parseError(e);
    }
    return false;
  }

  void updateDebt(int amount) {
    if (_user != null) {
      _user!['totalDebt'] = (_user!['totalDebt'] ?? 0) + amount;
      _storage.setTotalDebt(_user!['totalDebt']);
      notifyListeners();
    }
  }

  Future<void> _sendPushTokenIfAvailable() async {
    try {
      final fcmToken = _storage.getFcmToken();
      if (fcmToken != null && fcmToken.isNotEmpty) {
        await _api.setPushToken(fcmToken);
      }
    } catch (e) {
      debugPrint('[AuthProvider] Failed to send push token: $e');
    }
  }

  String _parseError(dynamic e) {
    if (e is DioException) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError) {
        return 'Не удалось подключиться к серверу';
      }

      // Try to get error message from response
      if (e.response != null && e.response!.data != null) {
        final data = e.response!.data;
        if (data is Map && data['message'] != null) {
          return data['message'] as String;
        }
      }

      // Try to extract from error message
      final match = RegExp(r'"message":"([^"]+)"').firstMatch(e.toString());
      if (match != null) {
        return match.group(1) ?? 'Произошла ошибка';
      }
    }
    return 'Произошла ошибка';
  }
}
