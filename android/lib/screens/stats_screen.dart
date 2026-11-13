import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../theme/app_theme.dart';
import '../providers/penalty_provider.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  String _selectedPeriod = 'week';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PenaltyProvider>().loadStats(period: _selectedPeriod);
      context.read<PenaltyProvider>().loadHistory();
    });
  }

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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'СТАТИСТИКА',
                  style: Theme.of(
                    context,
                  ).textTheme.displaySmall?.copyWith(letterSpacing: 4),
                ),
                _PeriodSelector(
                  selected: _selectedPeriod,
                  onChanged: (period) {
                    setState(() => _selectedPeriod = period);
                    context.read<PenaltyProvider>().loadStats(period: period);
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Stats cards
            const _StatsCards(),
            const SizedBox(height: 24),

            // Chart
            const _WeeklyChart(),
            const SizedBox(height: 24),

            // Top words
            const _TopWords(),
            const SizedBox(height: 24),

            // History
            const _HistorySection(),
          ],
        ),
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;

  const _PeriodSelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      initialValue: selected,
      onSelected: onChanged,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Theme.of(context).dividerTheme.color ?? Colors.grey,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_getPeriodLabel(selected)),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 20),
          ],
        ),
      ),
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'day', child: Text('За сегодня')),
        const PopupMenuItem(value: 'week', child: Text('За неделю')),
        const PopupMenuItem(value: 'month', child: Text('За месяц')),
        const PopupMenuItem(value: 'all', child: Text('Всё время')),
      ],
    );
  }

  String _getPeriodLabel(String period) {
    switch (period) {
      case 'day':
        return 'Сегодня';
      case 'week':
        return 'Неделя';
      case 'month':
        return 'Месяц';
      case 'all':
        return 'Всё';
      default:
        return 'Неделя';
    }
  }
}

class _StatsCards extends StatelessWidget {
  const _StatsCards();

  @override
  Widget build(BuildContext context) {
    return Consumer<PenaltyProvider>(
      builder: (context, penalty, child) {
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.warning_amber_rounded,
                    iconColor: AppColors.accent,
                    bgColor: AppColors.accent.withOpacity(0.1),
                    label: 'Нарушений',
                    value: penalty.totalViolations.toString(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    icon: Icons.payments_outlined,
                    iconColor: AppColors.warning,
                    bgColor: AppColors.warning.withOpacity(0.1),
                    label: 'Сумма',
                    value: '${penalty.totalAmount} ₸',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.check_circle_outline,
                    iconColor: AppColors.success,
                    bgColor: AppColors.success.withOpacity(0.1),
                    label: 'Списано',
                    value: penalty.forgivenCount.toString(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    icon: Icons.account_balance_wallet,
                    iconColor: Colors.white,
                    bgColor: AppColors.accent,
                    label: 'Текущий долг',
                    value: '${penalty.currentDebt} ₸',
                    isHighlight: true,
                  ),
                ),
              ],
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
  final Color bgColor;
  final String label;
  final String value;
  final bool isHighlight;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.label,
    required this.value,
    this.isHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isHighlight ? bgColor : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isHighlight ? Colors.white.withOpacity(0.2) : bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isHighlight ? Colors.white : null,
                    ),
                  ),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isHighlight ? Colors.white70 : null,
                    ),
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

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Штрафы за неделю',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            Consumer<PenaltyProvider>(
              builder: (context, penalty, child) {
                // Calculate max value from data and add padding
                final maxCount = penalty.dailyStats.isEmpty
                    ? 10.0
                    : penalty.dailyStats
                        .map((d) => (d['count'] ?? 0) as num)
                        .reduce((a, b) => a > b ? a : b)
                        .toDouble();
                final maxY = (maxCount * 1.2).ceilToDouble().clamp(5.0, double.infinity);
                
                return SizedBox(
                  height: 200,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxY,
                      minY: 0,
                      barTouchData: BarTouchData(enabled: false),
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              const days = [
                                'Пн',
                                'Вт',
                                'Ср',
                                'Чт',
                                'Пт',
                                'Сб',
                                'Вс',
                              ];
                              return Text(
                                days[value.toInt() % 7],
                                style: Theme.of(context).textTheme.bodySmall,
                              );
                            },
                          ),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      barGroups: List.generate(7, (index) {
                        // Get data from daily stats or use random for demo
                        final count = penalty.dailyStats.isNotEmpty
                            ? (penalty.dailyStats.elementAtOrNull(
                                    index,
                                  )?['count'] ??
                                  0)
                            : 0;
                        return BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: count.toDouble(),
                              color: AppColors.accent,
                              width: 24,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(6),
                                topRight: Radius.circular(6),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TopWords extends StatelessWidget {
  const _TopWords();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Топ слов', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Consumer<PenaltyProvider>(
              builder: (context, penalty, child) {
                if (penalty.topWords.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Нет данных'),
                    ),
                  );
                }

                return Column(
                  children: List.generate(penalty.topWords.length, (index) {
                    final word = penalty.topWords[index];
                    return _TopWordItem(
                      rank: index + 1,
                      word: _maskWord(word['_id'] ?? ''),
                      count: word['count'] ?? 0,
                    );
                  }),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _maskWord(String word) {
    if (word.length <= 2) return '*' * word.length;
    return word[0] + '*' * (word.length - 2) + word[word.length - 1];
  }
}

class _TopWordItem extends StatelessWidget {
  final int rank;
  final String word;
  final int count;

  const _TopWordItem({
    required this.rank,
    required this.word,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '$rank',
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(word, style: Theme.of(context).textTheme.titleMedium),
          ),
          Text('$count раз', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'История штрафов',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Consumer<PenaltyProvider>(
              builder: (context, penalty, child) {
                if (penalty.history.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Нет штрафов'),
                    ),
                  );
                }

                return Column(
                  children: penalty.history.take(10).map((p) {
                    return _HistoryItem(
                      word: _maskWord(p['word'] ?? ''),
                      amount: p['amount'] ?? 0,
                      time: p['detectedAt'] ?? '',
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _maskWord(String word) {
    if (word.length <= 2) return '*' * word.length;
    return word[0] + '*' * (word.length - 2) + word[word.length - 1];
  }
}

class _HistoryItem extends StatelessWidget {
  final String word;
  final int amount;
  final String time;

  const _HistoryItem({
    required this.word,
    required this.amount,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(word, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  _formatTime(time),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            '+$amount ₸',
            style: const TextStyle(
              color: AppColors.accent,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(date);

      if (diff.inMinutes < 1) return 'Только что';
      if (diff.inHours < 1) return '${diff.inMinutes} мин назад';
      if (diff.inDays < 1) return '${diff.inHours} ч назад';

      return '${date.day}.${date.month}.${date.year}';
    } catch (e) {
      return '';
    }
  }
}
