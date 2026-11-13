import 'package:flutter/material.dart';
import '../services/local_storage_service.dart';

class SettingsProvider extends ChangeNotifier {
  final LocalStorageService _storage;

  late ThemeMode _themeMode;
  late bool _soundEnabled;
  late bool _notificationsEnabled;
  late int _penaltyAmount;
  int? _downtimeMinutes;

  SettingsProvider(this._storage) {
    _loadSettings();
  }

  ThemeMode get themeMode => _themeMode;
  bool get soundEnabled => _soundEnabled;
  bool get notificationsEnabled => _notificationsEnabled;
  int get penaltyAmount => _penaltyAmount;
  int? get downtimeMinutes => _downtimeMinutes;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  void _loadSettings() {
    final theme = _storage.getTheme();
    _themeMode = theme == 'light' ? ThemeMode.light : ThemeMode.dark;
    _soundEnabled = _storage.getSoundEnabled();
    _notificationsEnabled = _storage.getNotificationsEnabled();
    _penaltyAmount = _storage.getPenaltyAmount();
    _downtimeMinutes = _storage.getDowntimeMinutes();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _storage.setTheme(mode == ThemeMode.light ? 'light' : 'dark');
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    final newMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    await setThemeMode(newMode);
  }

  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    await _storage.setSoundEnabled(enabled);
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    _notificationsEnabled = enabled;
    await _storage.setNotificationsEnabled(enabled);
    notifyListeners();
  }

  Future<void> setPenaltyAmount(int amount) async {
    _penaltyAmount = amount;
    await _storage.setPenaltyAmount(amount);
    notifyListeners();
  }

  Future<void> setDowntimeMinutes(int? minutes) async {
    _downtimeMinutes = minutes;
    await _storage.setDowntimeMinutes(minutes);
    notifyListeners();
  }
}
