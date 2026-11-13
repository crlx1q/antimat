import 'package:audioplayers/audioplayers.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final AudioPlayer _player = AudioPlayer();
  bool _isEnabled = true;

  void setEnabled(bool enabled) {
    _isEnabled = enabled;
  }

  Future<void> playPenaltySound() async {
    if (!_isEnabled) return;

    try {
      // Проигрываем локальный ассет для минимальной задержки
      await _player.play(AssetSource('sounds/penalty.mp3'));
    } catch (e) {
      print('Error playing penalty sound: $e');
    }
  }

  Future<void> playSuccessSound() async {
    if (!_isEnabled) return;

    try {
      await _player.play(AssetSource('sounds/success.mp3'));
    } catch (e) {
      // Ignore
    }
  }

  void dispose() {
    _player.dispose();
  }
}
