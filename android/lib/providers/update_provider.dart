import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path_provider_android/path_provider_android.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:open_file/open_file.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import '../services/api_service.dart';

class UpdateProvider extends ChangeNotifier {
  final ApiService _apiService;
  
  bool _isChecking = false;
  bool _hasUpdate = false;
  String? _currentVersion;
  String? _latestVersion;
  String? _updateTitle;
  String? _updateDescription;
  String? _downloadUrl;
  int? _fileSize;
  
  // Download state
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String? _downloadedFilePath;
  
  UpdateProvider(this._apiService) {
    // Инициализация версии асинхронно, не блокирует конструктор
    _init();
  }
  
  bool get isChecking => _isChecking;
  bool get hasUpdate => _hasUpdate;
  String? get currentVersion => _currentVersion;
  String? get latestVersion => _latestVersion;
  String? get updateTitle => _updateTitle;
  String? get updateDescription => _updateDescription;
  int? get fileSize => _fileSize;
  
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  String? get downloadedFilePath => _downloadedFilePath;
  
  Future<void> _init() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      _currentVersion = packageInfo.version;
      // Не вызываем notifyListeners() здесь, чтобы не влиять на другие провайдеры
    } catch (e) {
      print('Error getting package info: $e');
      // Устанавливаем версию по умолчанию, если не удалось получить
      _currentVersion = '1.0.0';
    }
    
    // Сбрасываем состояние загрузки при запуске приложения
    // Это исправляет баг с черным экраном после установки обновления
    _isDownloading = false;
    _downloadProgress = 0.0;
    _downloadedFilePath = null;
  }
  
  Future<void> checkForUpdate() async {
    // Не проверяем обновления, если версия еще не загружена или уже идет проверка
    if (_isChecking || _currentVersion == null || _currentVersion!.isEmpty) {
      return;
    }
    
    _isChecking = true;
    notifyListeners();
    
    try {
      final response = await _apiService.checkUpdate(_currentVersion!);
      
      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        _hasUpdate = data['hasUpdate'] == true;
        
        if (_hasUpdate) {
          _latestVersion = data['latestVersion'];
          final serverTitle = (data['title'] as String?)?.trim();
          final serverDescription = (data['description'] as String?)?.trim();
          _updateTitle = (serverTitle == null || serverTitle.isEmpty)
              ? 'Доступно обновление'
              : serverTitle;
          _updateDescription =
              (serverDescription == null || serverDescription.isEmpty)
                  ? 'Новая версия приложения доступна для скачивания'
                  : serverDescription;
          _downloadUrl = data['downloadUrl'];
          _fileSize = data['fileSize'];
        } else {
          _hasUpdate = false;
          _latestVersion = null;
          _updateTitle = null;
          _updateDescription = null;
          _downloadUrl = null;
          _fileSize = null;
        }
      } else {
        _hasUpdate = false;
      }
    } catch (e) {
      // Тихо игнорируем ошибки проверки обновлений, чтобы не влиять на работу приложения
      print('Error checking for update: $e');
      _hasUpdate = false;
    } finally {
      _isChecking = false;
      notifyListeners();
    }
  }
  
  Future<bool> downloadUpdate() async {
    if (_downloadUrl == null || _isDownloading) return false;
    
    _isDownloading = true;
    _downloadProgress = 0.0;
    notifyListeners();
    
    try {
      // Получаем директорию для сохранения файла
      // Для Android используем внешнюю директорию Downloads для лучшей совместимости
      Directory directory;
      if (Platform.isAndroid) {
        try {
          Directory? downloadsDir;
          if (PathProviderPlatform.instance is PathProviderAndroid) {
            final dirs = await getExternalStorageDirectories(
              type: StorageDirectory.downloads,
            );
            if (dirs != null && dirs.isNotEmpty) {
              downloadsDir = dirs.first;
            }
          }
          downloadsDir ??= await getExternalStorageDirectory();
          directory = downloadsDir ?? await getApplicationDocumentsDirectory();
          if (!await directory.exists()) {
            await directory.create(recursive: true);
          }
        } catch (e) {
          print('Error getting external directory: $e');
          directory = await getApplicationDocumentsDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }
      
      final filePath = '${directory.path}/antimat-update.apk';
      
      // Удаляем старый файл, если существует
      final oldFile = File(filePath);
      if (await oldFile.exists()) {
        try {
          await oldFile.delete();
        } catch (e) {
          // Игнорируем отсутствие файла
        }
      }
      
      // Скачиваем файл с отслеживанием прогресса
      final dio = Dio();
      await dio.download(
        _downloadUrl!,
        filePath,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            _downloadProgress = received / total;
            notifyListeners();
          }
        },
      );
      
      _downloadedFilePath = filePath;
      _isDownloading = false;
      notifyListeners();
      
      // Автоматически запускаем установку после успешного скачивания
      await Future.delayed(const Duration(milliseconds: 500));
      final installSuccess = await installUpdate();
      
      return installSuccess;
    } catch (e) {
      print('Error downloading update: $e');
      _isDownloading = false;
      _downloadProgress = 0.0;
      notifyListeners();
      return false;
    }
  }
  
  Future<bool> installUpdate() async {
    if (_downloadedFilePath == null) return false;
    
    try {
      final file = File(_downloadedFilePath!);
      if (!await file.exists()) {
        print('File does not exist: $_downloadedFilePath');
        return false;
      }
      
      // Для Android 8.0+ нужно запросить разрешение REQUEST_INSTALL_PACKAGES
      if (Platform.isAndroid) {
        try {
          // Проверяем и запрашиваем разрешение на установку пакетов
          var status = await Permission.requestInstallPackages.status;
          if (!status.isGranted) {
            print('Requesting install packages permission...');
            status = await Permission.requestInstallPackages.request();
            if (!status.isGranted) {
              print('Install packages permission denied');
              // Все равно пытаемся открыть - система может показать диалог
            } else {
              print('Install packages permission granted');
            }
          }
        } catch (e) {
          print('Error requesting install permission: $e');
          // Продолжаем попытку открыть файл
        }
      }
      
      // Открываем файл для установки
      final result = await OpenFile.open(_downloadedFilePath!);
      
      print('Open file result: type=${result.type}, message=${result.message}');
      
      return result.type == ResultType.done;
    } catch (e) {
      print('Error installing update: $e');
      return false;
    }
  }
  
  void resetDownloadState() {
    _isDownloading = false;
    _downloadProgress = 0.0;
    _downloadedFilePath = null;
    notifyListeners();
  }
}

