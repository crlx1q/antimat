import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../services/audio_service.dart';
import '../services/notification_service.dart';
import 'auth_provider.dart';

class PenaltyProvider extends ChangeNotifier {
  final ApiService _api;
  final LocalStorageService _storage;
  final AudioService _audio = AudioService();

  AuthProvider? _auth;

  int _totalViolations = 0;
  int _totalAmount = 0;
  int _forgivenCount = 0;
  int _currentDebt = 0;
  int _pendingAmount = 0;
  List<Map<String, dynamic>> _topWords = [];
  List<Map<String, dynamic>> _dailyStats = [];
  List<Map<String, dynamic>> _history = [];
  String? _activeGroupId;
  bool _isLoading = false;

  PenaltyProvider(this._api, this._storage) {
    // Initialize from local storage immediately
    _currentDebt = _storage.getTotalDebt();
    _totalViolations = _storage.getTotalViolations();
    _updatePendingAmount();
  }

  int get totalViolations => _totalViolations;
  int get totalAmount => _totalAmount;
  int get forgivenCount => _forgivenCount;
  int get currentDebt => _currentDebt;
  int get pendingAmount => _pendingAmount;
  List<Map<String, dynamic>> get topWords => _topWords;
  List<Map<String, dynamic>> get dailyStats => _dailyStats;
  List<Map<String, dynamic>> get history => _history;
  String? get activeGroupId => _activeGroupId;
  bool get isLoading => _isLoading;

  void updateAuth(AuthProvider auth) {
    _auth = auth;
  }

  void setActiveGroup(String? groupId) {
    _activeGroupId = groupId;
  }

  Future<void> loadStats({String period = 'week'}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getStats(period: period);

      if (response['success'] == true) {
        final data = response['data'];
        _totalViolations = data['totalCount'] ?? 0;
        _totalAmount = data['totalAmount'] ?? 0;
        _forgivenCount = data['forgivenCount'] ?? 0;
        _currentDebt = data['currentDebt'] ?? 0;
        _topWords = List<Map<String, dynamic>>.from(data['topWords'] ?? []);
        _dailyStats = List<Map<String, dynamic>>.from(data['dailyStats'] ?? []);

        // Update local storage
        await _storage.setTotalDebt(_currentDebt);
        await _storage.setTotalViolations(_totalViolations);
        
        // Clear pending amount after successful sync (очередь уже синхронизирована)
        _pendingAmount = 0;
      }
    } catch (e) {
      // Load from local storage
      _currentDebt = _storage.getTotalDebt();
      _totalViolations = _storage.getTotalViolations();
      // Calculate pending amount from queue только при ошибке
      _updatePendingAmount();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadHistory({int page = 1}) async {
    try {
      final response = await _api.getHistory(page: page);

      if (response['success'] == true) {
        _history = List<Map<String, dynamic>>.from(
          response['data']['penalties'] ?? [],
        );
        notifyListeners();
      }
    } catch (e) {
      // Ignore
    }
  }

  Future<bool> addPenalty(
    String word, {
    String? groupId,
    String? context,
    bool playSound = true,
    bool localNotify = true,
  }) async {
    final penaltyAmount = _storage.getPenaltyAmount();

    final soundEnabled = _storage.getSoundEnabled();
    final notificationsEnabled = _storage.getNotificationsEnabled();

    // Play sound
    if (playSound && soundEnabled) {
      await _audio.playPenaltySound();
    }

    bool synced = false;

    // Try to sync with server
    try {
      final response = await _api.addPenalty(
        word,
        groupId: groupId ?? _activeGroupId,
        context: context,
      );

      if (response['success'] == true) {
        synced = true;
        // Используем totalDebt из ответа сервера - это точное значение
        final serverDebt = response['data']?['totalDebt'];
        if (serverDebt != null) {
          _currentDebt = serverDebt as int;
        } else {
          _currentDebt += penaltyAmount;
        }
        _totalViolations++;
        _totalAmount += penaltyAmount;
        _updateTopWords(word, penaltyAmount);
        await _storage.setTotalViolations(_totalViolations);
        await _storage.setTotalDebt(_currentDebt);
        // История загрузится в фоне
        loadHistory();

        if (localNotify && notificationsEnabled) {
          await NotificationService().showPenalty(
            title: 'Вы получили штраф',
            body:
                '$penaltyAmount₸ за слово "${word.length > 2 ? word[0] + '*' * (word.length - 2) + word[word.length - 1] : word}"',
          );
        }
      }
    } catch (e) {
      // Server unavailable - save to pending queue for later sync
      print('[PenaltyProvider] Server unavailable, saving offline: $e');
      await _storage.addPendingPenalty({
        'word': word,
        'groupId': groupId ?? _activeGroupId,
        'context': context,
        'amount': penaltyAmount,
        'timestamp': DateTime.now().toIso8601String(),
      });
      // Только pendingAmount - это серое число в UI
      // currentDebt и totalViolations не трогаем, чтобы отображалось как 10 + 4
      _pendingAmount += penaltyAmount;
    }
    
    notifyListeners();
    return synced;
  }

  Future<bool> forgivePenalty(String penaltyId, int amount) async {
    try {
      final response = await _api.forgivePenalty(penaltyId);

      if (response['success'] == true) {
        _forgivenCount++;
        _currentDebt -= amount;
        await _storage.setTotalDebt(_currentDebt);
        notifyListeners();
        return true;
      }
    } catch (e) {
      // Ignore
    }
    return false;
  }

  Future<void> syncPendingPenalties() async {
    final pending = _storage.getPendingPenalties();

    if (pending.isEmpty) {
      _pendingAmount = 0;
      return;
    }

    print('[PenaltyProvider] Syncing ${pending.length} pending penalties...');
    
    bool allSynced = true;
    for (final penalty in pending) {
      try {
        final response = await _api.addPenalty(
          penalty['word'],
          groupId: penalty['groupId'],
          context: penalty['context'],
        );
        if (response['success'] != true) {
          allSynced = false;
          break;
        }
      } catch (e) {
        print('[PenaltyProvider] Failed to sync penalty: $e');
        allSynced = false;
        break;
      }
    }

    if (allSynced) {
      // Clear queue after successful sync
      await _storage.clearPendingPenalties();
      _pendingAmount = 0;
      print('[PenaltyProvider] All pending penalties synced successfully');
      
      // Reload stats from server to get updated totals
      await loadStats();
      await loadHistory();
    } else {
      print('[PenaltyProvider] Some penalties failed to sync, keeping in queue');
    }
    
    notifyListeners();
  }
  
  void _updatePendingAmount() {
    final pending = _storage.getPendingPenalties();
    _pendingAmount = pending.fold<int>(
      0,
      (sum, penalty) => sum + (penalty['amount'] as int? ?? 0),
    );
  }

  void _updateTopWords(String word, int amount) {
    final normalized = word.toLowerCase();
    final index = _topWords.indexWhere(
      (item) => (item['_id'] as String?)?.toLowerCase() == normalized,
    );

    if (index >= 0) {
      final current = Map<String, dynamic>.from(_topWords[index]);
      current['count'] = (current['count'] as int? ?? 0) + 1;
      current['totalAmount'] = (current['totalAmount'] as int? ?? 0) + amount;
      _topWords[index] = current;
    } else {
      _topWords.add({
        '_id': normalized,
        'count': 1,
        'totalAmount': amount,
      });
    }

    _topWords.sort((a, b) {
      final countA = a['count'] as int? ?? 0;
      final countB = b['count'] as int? ?? 0;
      return countB.compareTo(countA);
    });

    if (_topWords.length > 5) {
      _topWords = _topWords.take(5).toList();
    }
  }
}
