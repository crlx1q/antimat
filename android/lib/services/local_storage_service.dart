import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  static const String _themeKey = 'theme_mode';
  static const String _wordsKey = 'banned_words';
  static const String _penaltiesKey = 'penalties';
  static const String _settingsKey = 'settings';
  static const String _fcmTokenKey = 'fcm_token';

  late SharedPreferences _prefs;
  late Box _wordsBox;
  late Box _penaltiesBox;
  late Box _settingsBox;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _wordsBox = await Hive.openBox(_wordsKey);
    _penaltiesBox = await Hive.openBox(_penaltiesKey);
    _settingsBox = await Hive.openBox(_settingsKey);
  }

  // ============================================
  // Auth
  // ============================================

  String? getToken() => _prefs.getString(_tokenKey);

  Future<void> setToken(String? token) async {
    if (token != null) {
      await _prefs.setString(_tokenKey, token);
    } else {
      await _prefs.remove(_tokenKey);
    }
  }

  Map<String, dynamic>? getUser() {
    final userJson = _prefs.getString(_userKey);
    if (userJson == null) return null;
    try {
      return jsonDecode(userJson) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  Future<void> setUser(Map<String, dynamic>? user) async {
    if (user != null) {
      await _prefs.setString(_userKey, jsonEncode(user));
    } else {
      await _prefs.remove(_userKey);
    }
  }

  Future<void> clearAuth() async {
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userKey);
  }
  
  // ============================================
  // Cached User for Offline Mode
  // ============================================
  
  static const String _cachedUserKey = 'cached_user';
  
  Map<String, dynamic>? getCachedUser() {
    final userJson = _prefs.getString(_cachedUserKey);
    if (userJson == null) return null;
    try {
      return jsonDecode(userJson) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }
  
  Future<void> cacheUser(Map<String, dynamic> user) async {
    await _prefs.setString(_cachedUserKey, jsonEncode(user));
  }
  
  Future<void> clearCachedUser() async {
    await _prefs.remove(_cachedUserKey);
  }

  // ============================================
  // Theme
  // ============================================

  String getTheme() => _prefs.getString(_themeKey) ?? 'dark';

  Future<void> setTheme(String theme) async {
    await _prefs.setString(_themeKey, theme);
  }

  // ============================================
  // Words (Offline)
  // ============================================

  List<String> getWords() {
    return List<String>.from(_wordsBox.get('list', defaultValue: []));
  }

  Future<void> setWords(List<String> words) async {
    await _wordsBox.put('list', words);
  }

  Future<void> addWord(String word) async {
    final words = getWords();
    if (!words.contains(word.toLowerCase())) {
      words.add(word.toLowerCase());
      await setWords(words);
    }
  }

  Future<void> removeWord(String word) async {
    final words = getWords();
    words.remove(word.toLowerCase());
    await setWords(words);
  }

  // ============================================
  // Penalties (Offline Queue)
  // ============================================

  List<Map<String, dynamic>> getPendingPenalties() {
    final list = _penaltiesBox.get('pending', defaultValue: []);
    if (list == null || list is! List) return [];
    return list.map<Map<String, dynamic>>((item) {
      if (item is Map) {
        return Map<String, dynamic>.from(item);
      }
      return <String, dynamic>{};
    }).toList();
  }

  Future<void> addPendingPenalty(Map<String, dynamic> penalty) async {
    final list = getPendingPenalties();
    list.add(penalty);
    await _penaltiesBox.put('pending', list);
  }

  Future<void> clearPendingPenalties() async {
    await _penaltiesBox.put('pending', []);
  }

  // ============================================
  // Settings
  // ============================================

  int getPenaltyAmount() =>
      _settingsBox.get('penaltyAmount', defaultValue: 100);

  Future<void> setPenaltyAmount(int amount) async {
    await _settingsBox.put('penaltyAmount', amount);
  }

  String? getFcmToken() => _prefs.getString(_fcmTokenKey);

  Future<void> setFcmToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _prefs.remove(_fcmTokenKey);
    } else {
      await _prefs.setString(_fcmTokenKey, token);
    }
  }

  int? getDowntimeMinutes() {
    final value = _settingsBox.get('downtimeMinutes');
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  Future<void> setDowntimeMinutes(int? minutes) async {
    if (minutes == null) {
      await _settingsBox.delete('downtimeMinutes');
    } else {
      await _settingsBox.put('downtimeMinutes', minutes);
    }
  }

  bool getSoundEnabled() =>
      _settingsBox.get('soundEnabled', defaultValue: true);

  Future<void> setSoundEnabled(bool enabled) async {
    await _settingsBox.put('soundEnabled', enabled);
  }

  bool getNotificationsEnabled() =>
      _settingsBox.get('notificationsEnabled', defaultValue: true);

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _settingsBox.put('notificationsEnabled', enabled);
  }

  // ============================================
  // Stats Cache
  // ============================================

  int getTotalDebt() => _settingsBox.get('totalDebt', defaultValue: 0);

  Future<void> setTotalDebt(int debt) async {
    await _settingsBox.put('totalDebt', debt);
  }

  int getTotalViolations() =>
      _settingsBox.get('totalViolations', defaultValue: 0);

  Future<void> setTotalViolations(int count) async {
    await _settingsBox.put('totalViolations', count);
  }

  // ============================================
  // Onboarding
  // ============================================

  bool get hasSeenOnboarding => _prefs.getBool('has_seen_onboarding') ?? false;

  Future<void> setOnboardingComplete() async {
    await _prefs.setBool('has_seen_onboarding', true);
  }
}
