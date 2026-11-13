import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:app_links/app_links.dart';
import 'package:permission_handler/permission_handler.dart';

import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/group_provider.dart';
import '../providers/speech_provider.dart';
import '../providers/penalty_provider.dart';
import '../providers/update_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/recording_timer.dart';
import 'groups_screen.dart';
import 'stats_screen.dart';
import 'words_screen.dart';
import 'settings_screen.dart';
import '../utils/app_globals.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  AppLinks? _appLinks;
  StreamSubscription<Uri>? _linkSub;

  late final List<Widget> _pages = const [
    _HomePage(),
    StatsScreen(),
    GroupsScreen(),
    WordsScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Set up providers for SpeechProvider
      final speech = context.read<SpeechProvider>();
      speech.setPenaltyProvider(context.read<PenaltyProvider>());
      
      // Request microphone permission
      final permission = await Permission.microphone.request();
      if (permission.isGranted) {
        speech.initialize();
      } else if (permission.isPermanentlyDenied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Разрешение на использование микрофона необходимо для работы приложения',
            ),
            duration: Duration(seconds: 5),
          ),
        );
      }
      // Load stats and sync pending penalties if any
      final penalty = context.read<PenaltyProvider>();
      await penalty.syncPendingPenalties();
      await penalty.loadStats();
      
      // Check for updates (async, не блокирует UI) - откладываем на 2 секунды после загрузки
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          try {
            context.read<UpdateProvider>().checkForUpdate();
          } catch (e) {
            // Игнорируем ошибки проверки обновлений
            print('Error checking updates: $e');
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: homeTabNotifier,
      builder: (context, tabIndex, _) {
        if (_currentIndex != tabIndex) {
          // sync with external requests (push taps)
          _currentIndex = tabIndex;
        }
        return Scaffold(
          body: IndexedStack(index: _currentIndex, children: _pages),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color:
                      Theme.of(context).dividerTheme.color ?? Colors.transparent,
                ),
              ),
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) {
                setState(() => _currentIndex = index);
                homeTabNotifier.value = index;
              },
              items: [
                const BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home),
                  label: 'Главная',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_outlined),
                  activeIcon: Icon(Icons.bar_chart),
                  label: 'Статистика',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.group_outlined),
                  activeIcon: Icon(Icons.group),
                  label: 'Группы',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.edit_note_outlined),
                  activeIcon: Icon(Icons.edit_note),
                  label: 'Слова',
                ),
                BottomNavigationBarItem(
                  icon: Consumer<UpdateProvider>(
                    builder: (context, update, child) {
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.settings_outlined),
                          if (update.hasUpdate)
                            Positioned(
                              right: -6,
                              top: -6,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  activeIcon: Consumer<UpdateProvider>(
                    builder: (context, update, child) {
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.settings),
                          if (update.hasUpdate)
                            Positioned(
                              right: -6,
                              top: -6,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  label: 'Настройки',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _initDeepLinks() async {
    try {
      _appLinks = AppLinks();
      final initial = await _appLinks!.getInitialLink();
      if (initial != null) {
        _handleLink(initial);
      }
      _linkSub = _appLinks!.uriLinkStream.listen(_handleLink);
    } catch (e) {
      debugPrint('Deep link init error: $e');
    }
  }

  Future<void> _handleLink(Uri uri) async {
    final segments = uri.pathSegments;
    if (segments.isNotEmpty && segments.first.toLowerCase() == 'invite') {
      final code = segments.length > 1 ? segments[1] : '';
      if (code.isEmpty) return;

      final groupProvider = context.read<GroupProvider>();
      final scaffold = ScaffoldMessenger.of(context);
      scaffold.showSnackBar(
        const SnackBar(content: Text('Присоединяемся по приглашению...')),
      );

      final joinedGroupId = await groupProvider.joinGroup(code.toUpperCase());
      if (joinedGroupId != null && joinedGroupId.isNotEmpty) {
        await groupProvider.openGroup(joinedGroupId);
        setState(() {
          _currentIndex = 2; // переключиться на группы
        });
        scaffold.showSnackBar(
          SnackBar(content: Text('Вы вошли в группу ($code)')),
        );
      } else {
        final error = groupProvider.error ?? 'Ошибка присоединения';
        scaffold.showSnackBar(
          SnackBar(content: Text(error), backgroundColor: AppColors.error),
        );
      }
    }
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                // Logo
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/logo.png',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: AppColors.accent,
                          child: const Icon(
                            Icons.block,
                            size: 28,
                            color: Colors.white,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ANTIMAT',
                        style: Theme.of(
                          context,
                        ).textTheme.displaySmall?.copyWith(letterSpacing: 4),
                      ),
                      Consumer<AuthProvider>(
                        builder: (context, auth, child) {
                          return Text(
                            'Привет, ${auth.userName}!',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.color,
                                ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Consumer<SettingsProvider>(
                  builder: (context, settings, child) {
                    return IconButton(
                      onPressed: () => settings.toggleTheme(),
                      icon: Icon(
                        settings.isDarkMode
                            ? Icons.light_mode
                            : Icons.dark_mode,
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Recording button
            const _RecordingButton(),
            const SizedBox(height: 32),

            // Quick stats
            const _QuickStats(),
            const SizedBox(height: 24),

            // Current debt card
            const _DebtCard(),
          ],
        ),
      ),
    );
  }
}

class _RecordingButton extends StatelessWidget {
  const _RecordingButton();

  @override
  Widget build(BuildContext context) {
    return Consumer2<SpeechProvider, AuthProvider>(
      builder: (context, speech, auth, child) {
        final isListening = speech.isListening;
        final isPremium = auth.isPremium;

        return Center(
          child: GestureDetector(
            onTap: () {
              if (isListening) {
                speech.stopListening();
              } else {
                speech.startListening(isPremium: isPremium);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isListening
                    ? AppColors.accent
                    : Theme.of(context).cardTheme.color,
                border: Border.all(
                  color: isListening
                      ? AppColors.accent
                      : Theme.of(context).dividerTheme.color ?? Colors.grey,
                  width: 3,
                ),
                boxShadow: isListening
                    ? [
                        BoxShadow(
                          color: AppColors.accent.withOpacity(0.4),
                          blurRadius: 40,
                          spreadRadius: 10,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isListening ? Icons.mic : Icons.mic_none,
                    size: 64,
                    color: isListening ? Colors.white : AppColors.accent,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isListening ? 'СЛУШАЮ...' : 'НАЧАТЬ',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: isListening ? Colors.white : null,
                      letterSpacing: 2,
                    ),
                  ),
                  if (isListening && !isPremium) ...[
                    const SizedBox(height: 4),
                    const RecordingTimer(
                      durationSeconds: 3 * 60 * 60, // 3 hours
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QuickStats extends StatelessWidget {
  const _QuickStats();

  @override
  Widget build(BuildContext context) {
    return Consumer<PenaltyProvider>(
      builder: (context, penalty, child) {
        return Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.warning_amber_rounded,
                iconColor: AppColors.accent,
                label: 'Нарушений',
                value: penalty.totalViolations.toString(),
                pendingValue: penalty.pendingAmount > 0 ? '+${(penalty.pendingAmount / 100).toInt()}' : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.check_circle_outline,
                iconColor: AppColors.success,
                label: 'Списано',
                value: penalty.forgivenCount.toString(),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String? pendingValue;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.pendingValue,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 32),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (pendingValue != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    pendingValue!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard();

  @override
  Widget build(BuildContext context) {
    return Consumer<PenaltyProvider>(
      builder: (context, penalty, child) {
        return Card(
          color: AppColors.accent,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Текущий долг',
                        style: TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${penalty.currentDebt} ₸',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (penalty.pendingAmount > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              '+${penalty.pendingAmount} ₸',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

