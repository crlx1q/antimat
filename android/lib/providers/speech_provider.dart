import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/local_storage_service.dart';
import '../services/vosk_service.dart';
import '../services/recording_service_bridge.dart';
import '../services/api_service.dart';
import 'penalty_provider.dart';

enum RecordingState { idle, listening, paused }

class SpeechProvider extends ChangeNotifier {
  final LocalStorageService _storage;
  final ApiService _api;
  final VoskService _vosk = VoskService();
  PenaltyProvider? _penaltyProvider;

  Timer? _downtimeTimer;
  int? _downtimeMinutes;

  RecordingState _state = RecordingState.idle;
  String _lastRecognizedText = '';
  List<String> _detectedWords = [];
  bool _isInitialized = false;
  String? _error;
  
  StreamSubscription? _resultSubscription;
  StreamSubscription? _partialSubscription;

  SpeechProvider(this._storage, this._api);
  // Initialize downtime from storage on creation
  void initDowntime() {
    _downtimeMinutes = _storage.getDowntimeMinutes();
    _scheduleDowntimeTimer();
  }

  void setPenaltyProvider(PenaltyProvider provider) {
    _penaltyProvider = provider;
  }

  RecordingState get state => _state;
  String get lastRecognizedText => _lastRecognizedText;
  List<String> get detectedWords => _detectedWords;
  bool get isInitialized => _isInitialized;
  bool get isListening => _state == RecordingState.listening;
  String? get error => _error;

  List<String> get bannedWords => _storage.getWords();

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final available = await _vosk.initialize();

      if (available) {
        _isInitialized = true;
        _error = null;
        
        // Listen to Vosk results
        _resultSubscription = _vosk.onResult.listen((text) {
          _handleRecognitionResult(text, isFinal: true);
        });
        
        _partialSubscription = _vosk.onPartialResult.listen((text) {
          _handleRecognitionResult(text, isFinal: false);
        });
      } else {
        _error = 'Не удалось загрузить модель распознавания речи';
      }
      notifyListeners();
    } catch (e) {
      _error = 'Не удалось инициализировать распознавание речи: $e';
      notifyListeners();
    }
  }

  void _handleRecognitionResult(String text, {required bool isFinal}) {
    if (text.isEmpty) return;
    
    if (isFinal) {
      _lastRecognizedText = text;
      final detected = processText(text);
      
      if (detected.isNotEmpty) {
        print('[SpeechProvider] Detected: ${detected.join(", ")} in "$text"');
        // Add violations to penalty system
        for (final word in detected) {
          _penaltyProvider?.addPenalty(word);
        }
        notifyListeners();
      }
    } else {
      // Check partial results for real-time detection
      final detected = processText(text);
      if (detected.isNotEmpty) {
        _lastRecognizedText = text;
        print('[SpeechProvider] Partial detected: ${detected.join(", ")}');
        notifyListeners();
      }
    }
  }

  Future<void> startListening({bool isPremium = false}) async {
    print('[SpeechProvider] startListening called, isInitialized: $_isInitialized, isPremium: $isPremium');
    
    if (!_isInitialized) {
      print('[SpeechProvider] Not initialized, initializing now...');
      await initialize();
    }

    if (!_isInitialized) {
      _error = 'Распознавание речи не инициализировано';
      print('[SpeechProvider] ERROR: Failed to initialize: $_error');
      notifyListeners();
      return;
    }

    if (_state == RecordingState.listening) {
      print('[SpeechProvider] Already listening, skipping');
      return;
    }

    print('[SpeechProvider] Setting state to listening...');
    _state = RecordingState.listening;
    _error = null;
    notifyListeners();

    print('[SpeechProvider] Starting Vosk listener...');
    print('[SpeechProvider] Banned words: ${bannedWords.join(", ")}');

    try {
      // Update presence status to recording
      _updatePresence(true);
      
      // Start native foreground service
      final serviceStarted = await RecordingServiceBridge.startService(
        isPremium: isPremium,
        bannedWords: bannedWords,
      );
      
      if (!serviceStarted) {
        print('[SpeechProvider] WARNING: Native service failed to start');
      }
      
      // Start Vosk recognition
      await _vosk.startListening();
      print('[SpeechProvider] Vosk listener started successfully');
      _scheduleDowntimeTimer();
    } catch (e) {
      print('[SpeechProvider] ERROR starting Vosk: $e');
      _error = 'Ошибка запуска распознавания: $e';
      _state = RecordingState.idle;
      _updatePresence(false);
      notifyListeners();
    }
  }

  Future<void> stopListening() async {
    await _vosk.stopListening();
    await RecordingServiceBridge.stopService();
    _state = RecordingState.idle;
    _updatePresence(false);
    notifyListeners();
  }

  Future<void> pauseListening() async {
    await _vosk.stopListening();
    _state = RecordingState.paused;
    _updatePresence(false);
    notifyListeners();
  }

  void resumeListening() {
    startListening();
  }

  void updateDowntime(int? minutes) {
    _downtimeMinutes = minutes;
    _storage.setDowntimeMinutes(minutes);
    _scheduleDowntimeTimer();
  }

  bool get hasDowntime => _downtimeMinutes != null;

  void _scheduleDowntimeTimer() {
    _downtimeTimer?.cancel();
    if (_downtimeMinutes == null) return;

    final now = DateTime.now();
    final targetToday = DateTime(
      now.year,
      now.month,
      now.day,
      _downtimeMinutes! ~/ 60,
      _downtimeMinutes! % 60,
    );

    DateTime nextTrigger;
    if (now.isBefore(targetToday)) {
      nextTrigger = targetToday;
    } else {
      nextTrigger = targetToday.add(const Duration(days: 1));
    }

    final duration = nextTrigger.difference(now);
    _downtimeTimer = Timer(duration, _handleDowntimeReached);
    print('[SpeechProvider] Downtime scheduled at $nextTrigger (in ${duration.inMinutes}m)');
  }

  Future<void> _handleDowntimeReached() async {
    print('[SpeechProvider] Downtime reached, stopping listening if active');
    if (_state == RecordingState.listening || _state == RecordingState.paused) {
      await stopListening();
      _error = 'Работа остановлена по расписанию простоя';
      notifyListeners();
    }
    // Schedule next occurrence
    _scheduleDowntimeTimer();
  }

  void _updatePresence(bool recording) {
    _api.ping(recording: recording).catchError((error) {
      print('[SpeechProvider] Failed to update presence: $error');
    });
  }

  // Process recognized text and check for banned words
  List<String> processText(String text) {
    final words = bannedWords;
    final detected = <String>[];

    final lowerText = text.toLowerCase();

    for (final word in words) {
      if (lowerText.contains(word.toLowerCase())) {
        detected.add(word);
      }
    }

    if (detected.isNotEmpty) {
      _detectedWords.addAll(detected);
      notifyListeners();
    }

    return detected;
  }

  void clearDetectedWords() {
    _detectedWords.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _downtimeTimer?.cancel();
    _resultSubscription?.cancel();
    _partialSubscription?.cancel();
    _vosk.dispose();
    _updatePresence(false);
    super.dispose();
  }
}
