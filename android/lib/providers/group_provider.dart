import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../services/api_service.dart';
import 'auth_provider.dart';

class GroupProvider extends ChangeNotifier {
  final ApiService _api;

  AuthProvider? _auth;

  List<Map<String, dynamic>> _groups = [];
  Map<String, dynamic>? _currentGroup;
  String? _activeGroupId; // Group to send penalties to
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _groupStats = [];
  bool _isStatsLoading = false;
  bool _isLoading = false;
  bool _isSendingMessage = false;
  String? _error;
  String? _lastMessageId;
  Timer? _statusRefreshTimer;

  GroupProvider(this._api);

  void _startStatusRefresh() {
    _statusRefreshTimer?.cancel();
    if (_currentGroup == null) return;
    
    _statusRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      if (_currentGroup != null) {
        await _refreshMemberStatuses();
      }
    });
  }

  void _stopStatusRefresh() {
    _statusRefreshTimer?.cancel();
    _statusRefreshTimer = null;
  }

  Future<void> _refreshMemberStatuses() async {
    if (_currentGroup == null) return;
    try {
      final response = await _api.getGroup(_currentGroup!['_id']);
      if (response['success'] == true) {
        final freshGroup = response['data']['group'];
        _members = List<Map<String, dynamic>>.from(
          freshGroup['members'] ?? [],
        );
        notifyListeners();
      }
    } catch (_) {
      // Ignore refresh errors
    }
  }

  List<Map<String, dynamic>> get groups => _groups;
  Map<String, dynamic>? get currentGroup => _currentGroup;
  String? get activeGroupId => _activeGroupId;
  String? get activeGroupName {
    if (_activeGroupId == null) return null;
    final group = _groups.firstWhere(
      (g) => g['_id'] == _activeGroupId || g['id'] == _activeGroupId,
      orElse: () => {},
    );
    return group['name'] as String?;
  }
  List<Map<String, dynamic>> get messages => _messages;
  List<Map<String, dynamic>> get members => _members;
  List<Map<String, dynamic>> get groupStats => _groupStats;
  bool get isStatsLoading => _isStatsLoading;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void setActiveGroup(String? groupId) {
    _activeGroupId = groupId;
    notifyListeners();
  }

  void updateMemberStatus(String userId, String status) {
    if (_currentGroup == null) return;
    
    // Update status in members list
    final memberIndex = _members.indexWhere(
      (m) => m['user']?['_id'] == userId,
    );
    
    if (memberIndex != -1) {
      _members[memberIndex]['user']['status'] = status;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _stopStatusRefresh();
    super.dispose();
  }

  void updateAuth(AuthProvider auth) {
    _auth = auth;
  }

  Future<void> loadGroups() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _api.getGroups();

      if (response['success'] == true) {
        _groups = List<Map<String, dynamic>>.from(
          response['data']['groups'] ?? [],
        );
      }
    } catch (e) {
      _error = 'Не удалось загрузить группы';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> createGroup(String name, {String? description}) async {
    _error = null;

    try {
      final response = await _api.createGroup(name, description: description);

      if (response['success'] == true) {
        await loadGroups();
        return true;
      }

      _error = response['message'] ?? 'Ошибка создания группы';
    } catch (e) {
      // Parse error message from DioException
      if (e is DioException && e.response != null) {
        final data = e.response!.data;
        if (data is Map && data['message'] != null) {
          _error = data['message'] as String;
        } else {
          _error = 'Ошибка создания группы';
        }
      } else {
        _error = 'Не удалось создать группу';
      }
    }

    notifyListeners();
    return false;
  }

  Future<void> _fetchNewMessagesOnce() async {
    if (_currentGroup == null) return;
    try {
      final response = await _api.pollChatMessages(
        _currentGroup!['_id'],
        lastMessageId: _lastMessageId,
      );
      if (response['success'] == true &&
          response['data']['hasNewMessages'] == true) {
        _appendNewMessages(
          List<Map<String, dynamic>>.from(
            response['data']['messages'] ?? [],
          ),
        );
      }
    } catch (_) {
      // Ignore
    }
  }

  void _appendNewMessages(List<Map<String, dynamic>> newMessages) {
    if (newMessages.isEmpty) return;
    final existingIds = _messages.map((m) => m['_id']).toSet();
    final uniqueNewMessages =
        newMessages.where((m) => !existingIds.contains(m['_id'])).toList();
    if (uniqueNewMessages.isNotEmpty) {
      _messages.addAll(uniqueNewMessages);
      _lastMessageId = _messages.last['_id'];
      notifyListeners();
    }
  }

  Future<String?> joinGroup(String code) async {
    _error = null;

    try {
      final response = await _api.joinGroup(code);

      if (response['success'] == true) {
        final groupId = response['data']?['group']?['id']?.toString();
        await loadGroups();
        return groupId ?? '';
      }

      _error = response['message'] ?? 'Ошибка присоединения';
    } catch (e) {
      _error = 'Группа не найдена';
    }

    notifyListeners();
    return null;
  }

  Future<void> openGroup(String groupId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.getGroup(groupId);

      if (response['success'] == true) {
        _currentGroup = response['data']['group'];
        _members = List<Map<String, dynamic>>.from(
          _currentGroup?['members'] ?? [],
        );

        // Load chat and stats
        await loadChat();
        await loadGroupStats();
        
        // Start periodic status refresh
        _startStatusRefresh();
      }
    } catch (e) {
      _error = 'Не удалось загрузить группу';
    }

    _isLoading = false;
    notifyListeners();
  }

  void closeGroup() {
    _stopStatusRefresh();
    _currentGroup = null;
    _members = [];
    _messages = [];
    _groupStats = [];
    _lastMessageId = null;
    notifyListeners();
  }

  Future<void> loadChat() async {
    if (_currentGroup == null) return;

    try {
      final response = await _api.getGroupChat(_currentGroup!['_id']);

      if (response['success'] == true) {
        final newMessages = List<Map<String, dynamic>>.from(
          response['data']['messages'] ?? [],
        );
        _messages = newMessages;

        // Update last message ID
        if (_messages.isNotEmpty) {
          _lastMessageId = _messages.last['_id'];
        }

        notifyListeners();
      }
    } catch (e) {
      // Ignore
    }
  }

  Future<void> refreshFromPush(String groupId) async {
    if (_currentGroup == null) return;
    final currentId = _currentGroup!['_id']?.toString();
    if (currentId != groupId.toString()) return;
    await _fetchNewMessagesOnce();
  }

  Future<bool> sendMessage(String text) async {
    if (_currentGroup == null || _isSendingMessage || text.trim().isEmpty)
      return false;

    _isSendingMessage = true;
    notifyListeners();

    try {
      final response = await _api.sendMessage(
        _currentGroup!['_id'],
        text.trim(),
      );

      if (response['success'] == true) {
        final newMessage = response['data']['message'];

        // Add message immediately to UI
        if (newMessage != null) {
          _messages.add(newMessage);
          _lastMessageId = newMessage['_id'];
          notifyListeners();
        }

        _isSendingMessage = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      // Ignore
    }

    _isSendingMessage = false;
    notifyListeners();
    return false;
  }

  Future<void> loadGroupStats() async {
    if (_currentGroup == null) return;

    _isStatsLoading = true;
    notifyListeners();

    try {
      final response = await _api.getGroupStats(_currentGroup!['_id']);

      if (response['success'] == true) {
        _groupStats = List<Map<String, dynamic>>.from(
          response['data']['memberStats'] ?? [],
        );
      }
    } catch (e) {
      // Ignore
    }

    _isStatsLoading = false;
    notifyListeners();
  }

  Future<bool> leaveGroup() async {
    if (_currentGroup == null) return false;

    try {
      final response = await _api.leaveGroup(_currentGroup!['_id']);

      if (response['success'] == true) {
        _currentGroup = null;
        await loadGroups();
        return true;
      }

      _error = response['message'] ?? 'Не удалось покинуть группу';
    } catch (e) {
      _error = 'Ошибка';
    }

    notifyListeners();
    return false;
  }

  Future<bool> deleteGroup() async {
    if (_currentGroup == null) return false;

    try {
      final response = await _api.deleteGroup(_currentGroup!['_id']);

      if (response['success'] == true) {
        _currentGroup = null;
        await loadGroups();
        return true;
      }

      _error = response['message'] ?? 'Не удалось удалить группу';
    } catch (e) {
      if (e is DioException && e.response != null) {
        final data = e.response!.data;
        if (data is Map && data['message'] != null) {
          _error = data['message'] as String;
        } else {
          _error = 'Не удалось удалить группу';
        }
      } else {
        _error = 'Ошибка';
      }
    }

    notifyListeners();
    return false;
  }

  bool get isSendingMessage => _isSendingMessage;
}
