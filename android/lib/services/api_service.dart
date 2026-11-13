import 'package:dio/dio.dart';
import '../providers/sync_provider.dart';

class ApiService {
  static const String baseUrl = 'https://antimat.crlx1q.com/api'; // Prod API

  late Dio _dio;
  String? _token;
  SyncProvider? _syncProvider;

  void setSyncProvider(SyncProvider provider) {
    _syncProvider = provider;
  }

  ApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          _syncProvider?.startSync();
          if (_token != null) {
            options.headers['Authorization'] = 'Bearer $_token';
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          _syncProvider?.endSync();
          return handler.next(response);
        },
        onError: (error, handler) {
          _syncProvider?.endSync();
          // Handle connection errors
          if (error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            // Connection error - could show offline screen
            return handler.reject(
              DioException(
                requestOptions: error.requestOptions,
                error: 'Нет подключения к серверу',
                type: DioExceptionType.connectionError,
              ),
            );
          }
          return handler.next(error);
        },
      ),
    );
  }

  bool isConnectionError(dynamic error) {
    if (error is DioException) {
      return error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout;
    }
    return false;
  }

  void setToken(String? token) {
    _token = token;
  }

  // ============================================
  // Auth
  // ============================================

  Future<Map<String, dynamic>> register(
    String email,
    String password,
    String name,
  ) async {
    final response = await _dio.post(
      '/auth/register',
      data: {'email': email, 'password': password, 'name': name},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _dio.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _dio.get('/auth/me');
    return response.data;
  }

  // ============================================
  // User
  // ============================================

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/user/profile');
    return response.data;
  }

  Future<Map<String, dynamic>> setPushToken(String fcmToken) async {
    final response = await _dio.put(
      '/user/push-token',
      data: {'fcmToken': fcmToken},
    );
    return response.data;
  }

  Future<void> ping({bool? recording}) async {
    try {
      await _dio.put(
        '/user/ping',
        data: recording == null ? null : {'recording': recording},
      );
    } catch (_) {
      // Ignore ping errors
    }
  }

  Future<Map<String, dynamic>> setPresence({required bool recording}) async {
    final response = await _dio.put(
      '/user/presence',
      data: {'recording': recording},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> updateSettings(
    Map<String, dynamic> settings,
  ) async {
    final response = await _dio.put('/user/settings', data: settings);
    return response.data;
  }

  // ============================================
  // Words
  // ============================================

  Future<Map<String, dynamic>> getWords() async {
    final response = await _dio.get('/words');
    return response.data;
  }

  Future<Map<String, dynamic>> addWord(String word) async {
    final response = await _dio.post('/words', data: {'word': word});
    return response.data;
  }

  Future<Map<String, dynamic>> deleteWord(String word) async {
    final response = await _dio.delete('/words/$word');
    return response.data;
  }

  // ============================================
  // Penalties
  // ============================================

  Future<Map<String, dynamic>> addPenalty(
    String word, {
    String? groupId,
    String? context,
  }) async {
    final response = await _dio.post(
      '/penalties/add',
      data: {'word': word, 'groupId': groupId, 'context': context},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> getStats({String period = 'all'}) async {
    final response = await _dio.get(
      '/penalties/stats',
      queryParameters: {'period': period},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> getHistory({
    int page = 1,
    int limit = 20,
    String? groupId,
  }) async {
    final response = await _dio.get(
      '/penalties/history',
      queryParameters: {
        'page': page,
        'limit': limit,
        if (groupId != null) 'groupId': groupId,
      },
    );
    return response.data;
  }

  Future<Map<String, dynamic>> forgivePenalty(String penaltyId) async {
    final response = await _dio.post('/penalties/$penaltyId/forgive');
    return response.data;
  }

  // ============================================
  // Groups
  // ============================================

  Future<Map<String, dynamic>> getGroups() async {
    final response = await _dio.get('/groups');
    return response.data;
  }

  Future<Map<String, dynamic>> createGroup(
    String name, {
    String? description,
  }) async {
    final response = await _dio.post(
      '/groups/create',
      data: {'name': name, 'description': description ?? ''},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> joinGroup(String code) async {
    final response = await _dio.post('/groups/join', data: {'code': code});
    return response.data;
  }

  Future<Map<String, dynamic>> getGroup(String groupId) async {
    final response = await _dio.get('/groups/$groupId');
    return response.data;
  }

  Future<Map<String, dynamic>> getGroupStats(String groupId) async {
    final response = await _dio.get('/groups/$groupId/stats');
    return response.data;
  }

  Future<Map<String, dynamic>> getGroupChat(
    String groupId, {
    int page = 1,
  }) async {
    final response = await _dio.get(
      '/groups/$groupId/chat',
      queryParameters: {'page': page},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> pollChatMessages(
    String groupId, {
    String? lastMessageId,
  }) async {
    final queryParams = <String, dynamic>{};
    if (lastMessageId != null) {
      queryParams['lastMessageId'] = lastMessageId;
    }
    final response = await _dio.get(
      '/groups/$groupId/chat/poll',
      queryParameters: queryParams,
    );
    return response.data;
  }

  Future<Map<String, dynamic>> sendMessage(String groupId, String text) async {
    final response = await _dio.post(
      '/groups/$groupId/chat',
      data: {'text': text},
    );
    return response.data;
  }

  Future<Map<String, dynamic>> leaveGroup(String groupId) async {
    final response = await _dio.delete('/groups/$groupId/leave');
    return response.data;
  }

  Future<Map<String, dynamic>> deleteGroup(String groupId) async {
    final response = await _dio.delete('/groups/$groupId');
    return response.data;
  }

  // ============================================
  // Updates
  // ============================================

  Future<Map<String, dynamic>> checkUpdate(String currentVersion) async {
    final response = await _dio.get(
      '/updates/check',
      queryParameters: {'currentVersion': currentVersion},
    );
    return response.data;
  }
}
