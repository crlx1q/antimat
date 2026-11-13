import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/penalty_provider.dart';
import 'providers/group_provider.dart';
import 'providers/speech_provider.dart';
import 'providers/update_provider.dart';
import 'providers/sync_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/loading_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/offline_screen.dart';
import 'services/api_service.dart';
import 'services/local_storage_service.dart';
import 'widgets/sync_indicator.dart';
import 'providers/group_provider.dart';
import 'screens/groups_screen.dart';
import 'screens/home_screen.dart';
import 'utils/app_globals.dart';
import 'package:flutter/scheduler.dart';
import 'services/notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  // No UI work here; notifications delivered by system when app в фоне/закрыто.
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive
  try {
    await Hive.initFlutter();
  } catch (e) {
    debugPrint('[Main] Hive init error: $e');
  }

  // Initialize Firebase (for FCM)
  try {
    await Firebase.initializeApp().timeout(
      const Duration(seconds: 10),
      onTimeout: () => throw TimeoutException('Firebase init timeout'),
    );
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('[Main] Firebase init error: $e');
  }

  // Initialize services
  final localStorage = LocalStorageService();
  try {
    await localStorage.init().timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TimeoutException('LocalStorage init timeout'),
    );
  } catch (e) {
    debugPrint('[Main] LocalStorage init error: $e');
  }

  try {
    await NotificationService().init();
  } catch (e) {
    debugPrint('[Main] NotificationService init error: $e');
  }

  final apiService = ApiService();
  // Pre-set token from storage (for early authenticated calls)
  final storedAuthToken = localStorage.getToken();
  if (storedAuthToken != null) {
    apiService.setToken(storedAuthToken);
  }

  // Start FCM initialization in background to avoid blocking app startup
  _initFcm(localStorage, apiService).catchError((e) {
    debugPrint('[Main] _initFcm error: $e');
  });

  // Set preferred orientations
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(
    MultiProvider(
      providers: [
        Provider<LocalStorageService>.value(value: localStorage),
        Provider<ApiService>.value(value: apiService),
        ChangeNotifierProvider(
          create: (context) => SyncProvider(),
        ),
        ProxyProvider<SyncProvider, ApiService>(
          update: (context, sync, api) => apiService..setSyncProvider(sync),
        ),
        ChangeNotifierProvider(
          create: (context) => SettingsProvider(localStorage),
        ),
        ChangeNotifierProvider(
          create: (context) => AuthProvider(apiService, localStorage),
        ),
        ChangeNotifierProxyProvider<AuthProvider, PenaltyProvider>(
          create: (context) => PenaltyProvider(apiService, localStorage),
          update: (context, auth, penalty) => penalty!..updateAuth(auth),
        ),
        ChangeNotifierProxyProvider<AuthProvider, GroupProvider>(
          create: (context) => GroupProvider(apiService),
          update: (context, auth, group) => group!..updateAuth(auth),
        ),
        ChangeNotifierProvider(
          create: (context) {
            final speech = SpeechProvider(localStorage, apiService);
            speech.initDowntime();
            return speech;
          },
        ),
        ChangeNotifierProvider(
          create: (context) => UpdateProvider(apiService),
        ),
      ],
      child: const AntimatApp(),
    ),
  );
}

Future<void> _initFcm(
  LocalStorageService localStorage,
  ApiService apiService,
) async {
  try {
    final messaging = FirebaseMessaging.instance;

    // Request permission (Android 13+/iOS) with timeout
    await messaging.requestPermission().timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TimeoutException('FCM requestPermission timeout'),
    );

    // Get current token with timeout
    final token = await messaging.getToken().timeout(
      const Duration(seconds: 10),
      onTimeout: () => throw TimeoutException('FCM getToken timeout'),
    );
    
    if (token != null && token.isNotEmpty) {
      await localStorage.setFcmToken(token);
      // If auth token already set, try send to backend
      if (localStorage.getToken() != null) {
        try {
          await apiService.setPushToken(token).timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
    }

    // Listen for token refresh
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      await localStorage.setFcmToken(newToken);
      if (localStorage.getToken() != null) {
        try {
          await apiService.setPushToken(newToken).timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
    });

    // Foreground messages: refresh chat silently, no notification banner
    FirebaseMessaging.onMessage.listen((message) async {
      await _handleIncomingMessage(message, isFromTap: false);
    });

    // Notification tap opens app
    FirebaseMessaging.onMessageOpenedApp.listen((message) async {
      await _handleIncomingMessage(message, isFromTap: true);
    });

    // Cold start: message that opened the app
    final initialMessage = await messaging.getInitialMessage().timeout(
      const Duration(seconds: 5),
      onTimeout: () => null,
    );
    if (initialMessage != null) {
      final data = initialMessage.data;
      if (data.containsKey('groupId')) {
        pendingFcmNavData = {
          'groupId': data['groupId']?.toString() ?? '',
          'groupName': data['groupName']?.toString() ?? '',
        };
      }
    }
  } catch (e) {
    debugPrint('[Main] _initFcm failed: $e');
  }
}

Future<void> _handleIncomingMessage(
  RemoteMessage message, {
  required bool isFromTap,
}) async {
  final data = message.data;
  final type = data['type'];
  final groupId = data['groupId'];
  final groupName = data['groupName'];

  final ctx = navigatorKey.currentContext;
  if (ctx == null) return;

  // Handle presence updates
  if (type == 'presence' && groupId != null && data['userId'] != null && data['status'] != null) {
    final groupProvider = ctx.read<GroupProvider>();
    groupProvider.updateMemberStatus(
      data['userId'].toString(),
      data['status'].toString(),
    );
    return;
  }

  // Handle chat and penalty events
  if (groupId != null && (type == 'chat_message' || type == 'penalty')) {
    final groupProvider = ctx.read<GroupProvider>();
    await groupProvider.refreshFromPush(groupId.toString());
    if (isFromTap) {
      await _openGroupById(groupId.toString(), groupName);
    }
  }
}

Future<void> _openGroupById(String groupId, String? groupName) async {
  final ctx = navigatorKey.currentContext;
  if (ctx == null) {
    // Store for later (cold start)
    pendingFcmNavData = {
      'groupId': groupId,
      'groupName': groupName ?? '',
    };
    return;
  }
  homeTabNotifier.value = 2;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final ctx2 = navigatorKey.currentContext;
    if (ctx2 != null) {
      final groupProvider = ctx2.read<GroupProvider>();
      await groupProvider.openGroup(groupId);
    }
  });
}

class AntimatApp extends StatelessWidget {
  const AntimatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        return MaterialApp(
          title: 'Antimat',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: settings.themeMode,
          navigatorKey: navigatorKey,
          builder: (context, child) {
            return Stack(
              children: [
                if (child != null) child,
                const SyncIndicator(),
              ],
            );
          },
          home: const AppRouter(),
        );
      },
    );
  }
}

class AppRouter extends StatefulWidget {
  const AppRouter({super.key});

  @override
  State<AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<AppRouter> {
  bool _isLoadingFonts = true;
  bool _hasSeenOnboarding = false;
  bool _didHandlePendingFcmNav = false;

  void _handleOnboardingCompleted() {
    setState(() {
      _hasSeenOnboarding = true;
    });
  }

  @override
  void initState() {
    super.initState();
    debugPrint('[AppRouter] initState');
    _loadFonts();
  }

  Future<void> _loadFonts() async {
    try {
      debugPrint('[AppRouter] _loadFonts: start');
      // Check if onboarding has been seen
      final storage = context.read<LocalStorageService>();
      _hasSeenOnboarding = storage.hasSeenOnboarding;

      // Ensure fonts/assets are ready or minimum delay
      await Future.wait([
        Future.delayed(const Duration(seconds: 1)),
        // In the future, real font loading or asset preloading can be added here
      ]).timeout(
        const Duration(seconds: 3),
        onTimeout: () => [],
      );
      
      debugPrint('[AppRouter] _loadFonts: finished, hasSeenOnboarding=$_hasSeenOnboarding');
    } catch (e) {
      debugPrint('[AppRouter] Error loading fonts/assets: $e');
    }

    if (mounted) {
      setState(() {
        _isLoadingFonts = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Handle deferred FCM navigation after build (once)
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!_didHandlePendingFcmNav && pendingFcmNavData != null) {
        _didHandlePendingFcmNav = true;
        final data = Map<String, String>.from(pendingFcmNavData!);
        pendingFcmNavData = null;
        
        final groupId = data['groupId'] ?? '';
        final groupName = data['groupName'] ?? '';
        
        debugPrint('[AppRouter] Handling pending FCM nav: groupId=$groupId');
        if (groupId.isNotEmpty) {
          await _openGroupById(groupId, groupName);
        }
      }
    });

    if (_isLoadingFonts) {
      debugPrint('[AppRouter] build -> LoadingScreen (fonts)');
      return const LoadingScreen();
    }

    if (!_hasSeenOnboarding) {
      debugPrint('[AppRouter] build -> OnboardingScreen');
      return OnboardingScreen(onCompleted: _handleOnboardingCompleted);
    }

    return Consumer<AuthProvider>(
      builder: (context, auth, child) {
        if (auth.isLoading) {
          debugPrint('[AppRouter] build -> SplashScreen (auth loading)');
          return const SplashScreen();
        }

        // Show offline screen if server is unavailable (but only if user was authenticated before)
        // Unless user chose to continue offline
        if (auth.isOffline && auth.isAuthenticated && !auth.isOfflineMode) {
          debugPrint('[AppRouter] build -> OfflineScreen (auth offline)');
          return OfflineScreen(
            onRetry: () async {
              final penalty = context.read<PenaltyProvider>();
              await auth.syncOnReconnect(() async {
                await penalty.syncPendingPenalties();
              });
            },
            onContinueOffline: () {
              auth.continueOffline();
            },
          );
        }

        if (!auth.isAuthenticated) {
          debugPrint('[AppRouter] build -> LoginScreen');
          return const LoginScreen();
        }

        debugPrint('[AppRouter] build -> HomeScreen');
        return const HomeScreen();
      },
    );
  }
}
