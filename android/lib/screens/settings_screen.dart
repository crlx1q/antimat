import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/speech_provider.dart';
import '../providers/update_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _penaltyController = TextEditingController();
  bool _canChangePenalty = true;
  String _penaltyChangeHint = 'Можно изменить сейчас';

  String _formatTime(int minutes) {
    final hh = (minutes ~/ 60).toString().padLeft(2, '0');
    final mm = (minutes % 60).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    return '$dd.$mm.$yyyy';
  }

  void _showPremiumDetails(BuildContext context, {required bool hasPremium}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final auth = context.read<AuthProvider>();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      hasPremium ? 'ВЫ НА PRO' : 'PRO',
                      style: TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                hasPremium ? 'Ваши преимущества' : 'Зачем нужен PRO',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              if (hasPremium) ...[
                _PremiumStatusDetails(auth: auth),
                const SizedBox(height: 12),
              ],
              _PremiumFeatureRow(icon: Icons.mic_none, text: 'Авто запись непрерывно фоново'),
              const SizedBox(height: 10),
              const _PremiumFeatureRow(icon: Icons.block, text: 'Без рекламы'),
              const SizedBox(height: 10),
              const _PremiumFeatureRow(icon: Icons.text_fields, text: 'База данных до 30 слов'),
              const SizedBox(height: 10),
              const _PremiumFeatureRow(icon: Icons.group, text: 'До 30 групп'),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Покупка Premium скоро будет доступна!'),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(hasPremium ? 'Продлить PRO' : 'Получить PRO'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
    // Check for updates when settings screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await context.read<UpdateProvider>().checkForUpdate();
      } catch (e) {
        // Игнорируем ошибки проверки обновлений
        print('Error checking updates: $e');
      }
    });
  }

  @override
  void dispose() {
    _penaltyController.dispose();
    super.dispose();
  }

  void _loadSettings() {
    final auth = context.read<AuthProvider>();
    _penaltyController.text = auth.penaltyAmount.toString();

    // Check if can change penalty
    final user = auth.user;
    if (user != null && user['penaltyAmountUpdatedAt'] != null) {
      try {
        final lastUpdate = DateTime.parse(user['penaltyAmountUpdatedAt']);
        final nextUpdate = lastUpdate.add(const Duration(days: 7));

        if (DateTime.now().isBefore(nextUpdate)) {
          setState(() {
            _canChangePenalty = false;
            _penaltyChangeHint =
                'Можно изменить после ${nextUpdate.day}.${nextUpdate.month}.${nextUpdate.year}';
          });
        }
      } catch (e) {
        // Ignore
      }
    }
  }

  Future<void> _savePenalty() async {
    final amount = int.tryParse(_penaltyController.text);
    if (amount == null || amount < 1 || amount > 100000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите сумму от 1 до 100000')),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = await auth.updateSettings(penaltyAmount: amount);

    if (success && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Сумма штрафа сохранена')));
      setState(() {
        _canChangePenalty = false;
        final nextUpdate = DateTime.now().add(const Duration(days: 7));
        _penaltyChangeHint =
            'Можно изменить после ${nextUpdate.day}.${nextUpdate.month}.${nextUpdate.year}';
      });
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Ошибка сохранения'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final update = context.watch<UpdateProvider>();
    final speech = context.watch<SpeechProvider>();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'НАСТРОЙКИ',
              style: Theme.of(
                context,
              ).textTheme.displaySmall?.copyWith(letterSpacing: 4),
            ),
            const SizedBox(height: 24),

            // Update block
            if (update.hasUpdate) ...[
              _UpdateCard(update: update),
              const SizedBox(height: 16),
            ],

            // Penalty section
            _SectionCard(
              title: 'Штрафы',
              children: [
                _SettingItem(
                  title: 'Сумма штрафа',
                  subtitle: 'Сумма в тенге за каждое нарушение',
                  trailing: SizedBox(
                    width: 120,
                    child: TextField(
                      controller: _penaltyController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.right,
                      enabled: _canChangePenalty,
                      decoration: const InputDecoration(
                        suffixText: '₸',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                ),
                _SettingItem(
                  title: 'Изменение суммы',
                  subtitle: _penaltyChangeHint,
                  subtitleColor: _canChangePenalty ? AppColors.success : null,
                  trailing: ElevatedButton(
                    onPressed: _canChangePenalty ? _savePenalty : null,
                    child: const Text('Сохранить'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Downtime (PRO)
            _SectionCard(
              title: 'Режим простоя (PRO)',
              children: [
                _SettingItem(
                  title: 'Время остановки работы',
                  subtitle: auth.isPremium
                      ? (settings.downtimeMinutes != null
                          ? 'Ежедневно в ${_formatTime(settings.downtimeMinutes!)}'
                          : 'Не настроено')
                      : 'Доступно в PRO',
                  trailing: auth.isPremium
                      ? _DowntimeTimePicker(
                          initialMinutes: settings.downtimeMinutes,
                          onChanged: (minutes) {
                            settings.setDowntimeMinutes(minutes);
                            speech.updateDowntime(minutes);
                          },
                        )
                      : const _ProLockBadge(),
                ),
                _SettingItem(
                  title: 'Статус',
                  subtitle: auth.isPremium
                      ? (settings.downtimeMinutes == null
                          ? 'Простой не настроен'
                          : 'Приложение остановится в указанное время')
                      : 'Доступно только для PRO',
                  trailing: auth.isPremium
                      ? TextButton(
                          onPressed: () {
                            settings.setDowntimeMinutes(null);
                            speech.updateDowntime(null);
                          },
                          child: const Text('Сбросить'),
                        )
                      : const _ProLockBadge(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Appearance section
            _SectionCard(
              title: 'Внешний вид',
              children: [
                _SettingItem(
                  title: 'Тема',
                  subtitle: settings.isDarkMode
                      ? 'Тёмная тема'
                      : 'Светлая тема',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ThemeButton(
                        icon: Icons.dark_mode,
                        label: 'Тёмная',
                        isSelected: settings.isDarkMode,
                        onTap: () => settings.setThemeMode(ThemeMode.dark),
                      ),
                      const SizedBox(width: 8),
                      _ThemeButton(
                        icon: Icons.light_mode,
                        label: 'Светлая',
                        isSelected: !settings.isDarkMode,
                        onTap: () => settings.setThemeMode(ThemeMode.light),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Notifications section
            _SectionCard(
              title: 'Уведомления',
              children: [
                _SettingItem(
                  title: 'Звук при штрафе',
                  subtitle: 'Воспроизводить звук при обнаружении',
                  trailing: Switch(
                    value: settings.soundEnabled,
                    onChanged: (value) => settings.setSoundEnabled(value),
                    activeColor: AppColors.accent,
                  ),
                ),
                _SettingItem(
                  title: 'Уведомления',
                  subtitle: 'Push-уведомления о штрафах в группе',
                  trailing: Switch(
                    value: settings.notificationsEnabled,
                    onChanged: (value) =>
                        settings.setNotificationsEnabled(value),
                    activeColor: AppColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Premium section
            if (auth.isPremium) ...[
              _PremiumStatusCard(
                auth: auth,
                onDetails: () => _showPremiumDetails(context, hasPremium: true),
                formatDate: _formatDate,
              ),
              const SizedBox(height: 16),
            ] else ...[
              Column(
                children: [
                  _PremiumBanner(
                    onDetails: () =>
                        _showPremiumDetails(context, hasPremium: false),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ],

            // Account section
            _SectionCard(
              title: 'Аккаунт',
              children: [
                _SettingItem(title: 'Email', subtitle: auth.userEmail),
                _SettingItem(title: 'Имя', subtitle: auth.userName),
                if (auth.isPremium)
                  const _SettingItem(
                    title: 'Статус',
                    subtitle: 'Premium',
                    subtitleColor: AppColors.warning,
                  ),
                _SettingItem(
                  title: 'Выйти из аккаунта',
                  subtitle: 'Вы будете перенаправлены на страницу входа',
                  trailing: OutlinedButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Выйти?'),
                          content: const Text(
                            'Вы уверены, что хотите выйти из аккаунта?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Отмена'),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.error,
                              ),
                              child: const Text('Выйти'),
                            ),
                          ],
                        ),
                      );

                      if (confirmed == true) {
                        auth.logout();
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                    ),
                    child: const Text('Выйти'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // App info
            Center(
              child: Column(
                children: [
                  Text(
                    'ANTIMAT',
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(letterSpacing: 4),
                  ),
                  const SizedBox(height: 4),
                  Consumer<UpdateProvider>(
                    builder: (context, update, child) {
                      return Text(
                        'Версия ${update.currentVersion ?? "1.0.0"}',
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Разработано с ❤️ для чистой речи',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: AppColors.accent),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SectionCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const Divider(height: 24),
            ...children.expand(
              (child) => [
                child,
                if (child != children.last) const SizedBox(height: 16),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color? subtitleColor;
  final Widget? trailing;

  const _SettingItem({
    required this.title,
    required this.subtitle,
    this.subtitleColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: subtitleColor),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _DowntimeTimePicker extends StatelessWidget {
  final int? initialMinutes;
  final ValueChanged<int?> onChanged;

  const _DowntimeTimePicker({
    required this.initialMinutes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final display = initialMinutes != null
        ? '${(initialMinutes! ~/ 60).toString().padLeft(2, '0')}:${(initialMinutes! % 60).toString().padLeft(2, '0')}'
        : 'Не выбрано';

    return OutlinedButton.icon(
      icon: const Icon(Icons.schedule),
      label: Text(display),
      onPressed: () async {
        final now = TimeOfDay.now();
        final current = initialMinutes != null
            ? TimeOfDay(hour: initialMinutes! ~/ 60, minute: initialMinutes! % 60)
            : now;
        final picked = await showTimePicker(
          context: context,
          initialTime: current,
          builder: (ctx, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(
                    primary: AppColors.accent,
                  ),
            ),
            child: child!,
          ),
        );
        if (picked != null) {
          onChanged(picked.hour * 60 + picked.minute);
        }
      },
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }
}

class _ProLockBadge extends StatelessWidget {
  const _ProLockBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).disabledColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).disabledColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.lock, size: 16, color: Colors.grey),
          SizedBox(width: 6),
          Text(
            'PRO',
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThemeButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accent : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? AppColors.accent
                : Theme.of(context).dividerTheme.color ?? Colors.grey,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: isSelected ? Colors.white : null),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : null,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PremiumBanner extends StatelessWidget {
  final VoidCallback onDetails;

  const _PremiumBanner({required this.onDetails});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.accent, AppColors.accentDark],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'PRO',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Получите больше возможностей',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            const _PremiumFeatureRow(
              icon: Icons.mic_none,
              text: 'Авто запись непрерывно фоново',
              color: Colors.white,
              checkColor: Colors.white,
            ),
            const SizedBox(height: 12),
            const _PremiumFeatureRow(
              icon: Icons.block,
              text: 'Без рекламы',
              color: Colors.white,
              checkColor: Colors.white,
            ),
            const SizedBox(height: 12),
            const _PremiumFeatureRow(
              icon: Icons.text_fields,
              text: 'База данных до 30 слов',
              color: Colors.white,
              checkColor: Colors.white,
            ),
            const SizedBox(height: 12),
            const _PremiumFeatureRow(
              icon: Icons.group,
              text: 'До 30 групп',
              color: Colors.white,
              checkColor: Colors.white,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onDetails,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(
                  'Подробнее о PRO',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PremiumStatusCard extends StatelessWidget {
  final AuthProvider auth;
  final VoidCallback onDetails;
  final String Function(DateTime?) formatDate;

  const _PremiumStatusCard({
    required this.auth,
    required this.onDetails,
    required this.formatDate,
  });

  @override
  Widget build(BuildContext context) {
    final expiresAt = auth.premiumExpiresAt;
    final daysLeft = auth.premiumDaysLeft;

    return Card(
      color: AppColors.accent.withOpacity(0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'PRO',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Активна',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.accent,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onDetails,
                  child: const Text('Подробно'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.timer, color: AppColors.accent),
                const SizedBox(width: 8),
                Text(
                  daysLeft != null ? '$daysLeft дн. осталось' : 'Срок не указан',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.event, color: AppColors.accent),
                const SizedBox(width: 8),
                Text(
                  'До ${formatDate(expiresAt)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PremiumStatusDetails extends StatelessWidget {
  final AuthProvider auth;

  const _PremiumStatusDetails({required this.auth});

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    return '$dd.$mm.$yyyy';
  }

  @override
  Widget build(BuildContext context) {
    final expiresAt = auth.premiumExpiresAt;
    final daysLeft = auth.premiumDaysLeft;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.accent.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                'Статус PRO активен',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.timer, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                daysLeft != null ? '$daysLeft дн. осталось' : 'Срок не указан',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.event, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                'До ${_formatDate(expiresAt)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PremiumFeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  final Color? checkColor;

  const _PremiumFeatureRow({
    required this.icon,
    required this.text,
    this.color,
    this.checkColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color ?? Theme.of(context).iconTheme.color, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color ?? Theme.of(context).textTheme.bodyMedium?.color, fontSize: 14),
          ),
        ),
        Icon(Icons.check_circle, color: checkColor ?? AppColors.accent, size: 20),
      ],
    );
  }
}

class _UpdateCard extends StatelessWidget {
  final UpdateProvider update;

  const _UpdateCard({required this.update});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.accent.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.system_update,
                  color: AppColors.accent,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  update.updateTitle ?? 'Доступно обновление',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              update.updateDescription ?? 'Новая версия приложения доступна для скачивания',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            if (update.latestVersion != null)
              Text(
                'Версия ${update.latestVersion}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.accent,
                ),
              ),
            const SizedBox(height: 16),
            
            // Download progress
            if (update.isDownloading) ...[
              Column(
                children: [
                  LinearProgressIndicator(
                    value: update.downloadProgress,
                    backgroundColor: Colors.grey[300],
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${(update.downloadProgress * 100).toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ] else if (update.downloadedFilePath != null) ...[
              // Файл скачан, установка запускается автоматически
              Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Скачивание завершено. Установка запускается...',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              // Download button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final success = await update.downloadUpdate();
                    if (context.mounted) {
                      if (!success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Ошибка скачивания'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Скачать'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
