import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:vosk_flutter/vosk_flutter.dart';
import 'package:path_provider/path_provider.dart';

class VoskService {
  static final VoskService _instance = VoskService._internal();
  factory VoskService() => _instance;
  VoskService._internal();

  VoskFlutterPlugin? _vosk;
  Model? _model;
  Recognizer? _recognizer;
  SpeechService? _speechService;
  bool _isInitialized = false;
  bool _isListening = false;

  final StreamController<String> _textController = StreamController<String>.broadcast();
  final StreamController<String> _partialController = StreamController<String>.broadcast();

  Stream<String> get onResult => _textController.stream;
  Stream<String> get onPartialResult => _partialController.stream;
  bool get isInitialized => _isInitialized;
  bool get isListening => _isListening;

  static const String _modelName = 'vosk-model-small-ru-0.22';

  Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      print('[VoskService] Starting initialization...');
      _vosk = VoskFlutterPlugin.instance();
      print('[VoskService] Plugin instance created');
      
      // Get or copy the model
      final modelPath = await _ensureModelExists();
      if (modelPath == null) {
        print('[VoskService] ERROR: Model path not found');
        return false;
      }

      print('[VoskService] Loading model from: $modelPath');
      _model = await _vosk!.createModel(modelPath);
      print('[VoskService] Model created: ${_model != null}');
      
      if (_model == null) {
        print('[VoskService] ERROR: Failed to create model');
        return false;
      }

      print('[VoskService] Creating recognizer...');
      _recognizer = await _vosk!.createRecognizer(
        model: _model!,
        sampleRate: 16000,
      );
      print('[VoskService] Recognizer created: ${_recognizer != null}');

      if (_recognizer == null) {
        print('[VoskService] ERROR: Failed to create recognizer');
        return false;
      }

      print('[VoskService] Initializing speech service...');
      _speechService = await _vosk!.initSpeechService(_recognizer!);
      print('[VoskService] Speech service initialized: ${_speechService != null}');
      
      if (_speechService == null) {
        print('[VoskService] ERROR: Failed to init speech service');
        return false;
      }
      
      _speechService!.onPartial().listen((partial) {
        print('[VoskService] Partial: $partial');
        final text = _extractText(partial);
        if (text.isNotEmpty) {
          _partialController.add(text);
        }
      });

      _speechService!.onResult().listen((result) {
        print('[VoskService] Result: $result');
        final text = _extractText(result);
        if (text.isNotEmpty) {
          _textController.add(text);
        }
      });

      _isInitialized = true;
      print('[VoskService] ✓ Initialized successfully');
      return true;
    } catch (e, stackTrace) {
      print('[VoskService] ERROR initializing: $e');
      print('[VoskService] Stack trace: $stackTrace');
      return false;
    }
  }

  Future<String?> _ensureModelExists() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final modelDir = Directory('${appDir.path}/$_modelName');
      
      // Check if model already exists
      if (await modelDir.exists()) {
        final confFile = File('${modelDir.path}/conf/mfcc.conf');
        if (await confFile.exists()) {
          print('[VoskService] Model found at: ${modelDir.path}');
          return modelDir.path;
        }
      }

      // Need to copy model from assets
      print('[VoskService] Copying model from assets...');
      await _copyModelFromAssets(modelDir);
      
      if (await modelDir.exists()) {
        return modelDir.path;
      }
      
      return null;
    } catch (e) {
      print('[VoskService] Error ensuring model exists: $e');
      return null;
    }
  }

  Future<void> _copyModelFromAssets(Directory targetDir) async {
    try {
      // Create target directory
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      // List of model files to copy (Vosk model structure)
      final modelFiles = [
        'README',
        'am/final.mdl',
        'conf/mfcc.conf',
        'conf/model.conf',
        'graph/disambig_tid.int',
        'graph/Gr.fst',
        'graph/HCLr.fst',
        'graph/phones/word_boundary.int',
        'ivector/final.dubm',
        'ivector/final.ie',
        'ivector/final.mat',
        'ivector/global_cmvn.stats',
        'ivector/online_cmvn.conf',
        'ivector/splice.conf',
      ];

      for (final file in modelFiles) {
        try {
          final assetPath = 'assets/models/$_modelName/$file';
          final targetFile = File('${targetDir.path}/$file');
          
          // Create parent directories
          await targetFile.parent.create(recursive: true);
          
          // Copy from assets
          final data = await rootBundle.load(assetPath);
          await targetFile.writeAsBytes(data.buffer.asUint8List());
          
          print('[VoskService] Copied: $file');
        } catch (e) {
          print('[VoskService] Failed to copy $file: $e');
        }
      }

      print('[VoskService] Model copy complete');
    } catch (e) {
      print('[VoskService] Error copying model: $e');
    }
  }

  Future<void> startListening() async {
    if (!_isInitialized) {
      final success = await initialize();
      if (!success) {
        print('[VoskService] Cannot start listening - not initialized');
        return;
      }
    }

    if (_isListening) return;

    try {
      await _speechService?.start();
      _isListening = true;
      print('[VoskService] Started listening');
    } catch (e) {
      print('[VoskService] Error starting: $e');
    }
  }

  Future<void> stopListening() async {
    if (!_isListening) return;

    try {
      await _speechService?.stop();
      _isListening = false;
      print('[VoskService] Stopped listening');
    } catch (e) {
      print('[VoskService] Error stopping: $e');
    }
  }

  String _extractText(String json) {
    try {
      final decoded = jsonDecode(json);
      return decoded['text']?.toString().trim() ?? 
             decoded['partial']?.toString().trim() ?? '';
    } catch (e) {
      return '';
    }
  }

  void dispose() {
    _speechService?.stop();
    _speechService?.dispose();
    _recognizer?.dispose();
    _model?.dispose();
    _textController.close();
    _partialController.close();
    _isInitialized = false;
    _isListening = false;
  }
}
