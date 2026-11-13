import 'package:flutter/services.dart';

class RecordingServiceBridge {
  static const MethodChannel _channel = MethodChannel('com.antimat.app/recording');

  static Future<bool> startService({
    required bool isPremium,
    required List<String> bannedWords,
  }) async {
    try {
      final result = await _channel.invokeMethod('startService', {
        'isPremium': isPremium,
        'bannedWords': bannedWords,
      });
      return result == true;
    } catch (e) {
      print('[RecordingServiceBridge] Error starting service: $e');
      return false;
    }
  }

  static Future<bool> stopService() async {
    try {
      final result = await _channel.invokeMethod('stopService');
      return result == true;
    } catch (e) {
      print('[RecordingServiceBridge] Error stopping service: $e');
      return false;
    }
  }

  static Future<bool> isServiceRunning() async {
    try {
      final result = await _channel.invokeMethod('isServiceRunning');
      return result == true;
    } catch (e) {
      print('[RecordingServiceBridge] Error checking service status: $e');
      return false;
    }
  }
}
