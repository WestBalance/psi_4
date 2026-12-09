import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rational/rational.dart';

import '../../domain/entities/currency_rate.dart';
import '../../domain/entities/historical_rates.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../utils/analytics_number_format.dart';
import '../widgets/analytics_line_chart.dart';
import '../widgets/currency_flag.dart';
import '../widgets/currency_picker_sheet.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key, required this.periodDays});

  final int periodDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = periodDays == 7 ? 'Неделя' : 'Месяц';
    final state = ref.watch(analyticsProvider);
    final pair = ref.watch(converterProvider);
    final statsUseCase = ref.watch(calculateExchangeStatisticsProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(today.year, today.month, today.day - periodDays + 1);
    final days =
        state.window?.days
            .where(
              (day) => !day.date.isBefore(start) && !day.date.isAfter(today),
            )
            .toList(growable: false) ??
        const <HistoricalDay>[];
    final statistics = statsUseCase(
      days: days,
      fromCode: pair.fromCode,
      toCode: pair.toCode,
    );
    final availableDays = statistics?.points.length ?? 0;
    final missingDays = periodDays - availableDays;
    final ratesAsync = ref.watch(ratesProvider);
    final pickerRates = _availableRates(
      ratesAsync.asData?.value.rates ?? const [],
      days,
    );
    final latestDay = _latestAvailableDay(days);
    final currentRate = statistics?.lastRate;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _Header(
                      title: title,
                      isLoading: state.isLoading,
                      onRefresh: () =>
                          ref.read(analyticsProvider.notifier).refresh(),
                    ),
                    const SizedBox(height: 16),
                    if (state.window == null && state.isLoading)
                      _InitialLoading(
                        completed: state.completed,
                        total: state.total,
                      ),
                    if (state.errorMessage != null)
                      _MessageBanner(
                        icon: Icons.error_outline_rounded,
                        color: AppColors.danger,
                        message: state.errorMessage!,
                      ),
                    if (state.window?.networkErrorDates.isNotEmpty ?? false)
                      const _MessageBanner(
                        icon: Icons.cloud_off_rounded,
                        color: AppColors.warning,
                        message: 'Источник недоступен. Отображаются сохранённые значения, если они есть.',
                      ),
                    if (state.window != null && missingDays > 0) ...[
                      const SizedBox(height: 10),
                      _MessageBanner(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.warning,
                        message:
                            'Доступно $availableDays из $periodDays дней. Статистика рассчитана только по доступным данным.',
                      ),
                    ],
                    const SizedBox(height: 12),
                    _CurrencyPairSelector(
                      fromCode: pair.fromCode,
                      toCode: pair.toCode,
                      onSelect: (isFrom) =>
                          _openPicker(context, ref, pickerRates, isFrom),
                    ),
                    const SizedBox(height: 14),
                    _CurrentRate(
                      fromCode: pair.fromCode,
                      toCode: pair.toCode,
                      rate: currentRate,
                    ),
                    const SizedBox(height: 14),
                    _ChartPanel(
                      points: statistics?.points ?? const [],
                      fromCode: pair.fromCode,
                      toCode: pair.toCode,
                      periodStart: start,
                      periodDays: periodDays,
                    ),
                    const SizedBox(height: 16),
                    if (statistics != null)
                      _StatisticsGrid(
                        statistics: statistics,
                        fromCode: pair.fromCode,
                        toCode: pair.toCode,
                      )
                    else if (!(state.isLoading && state.window == null))
                      const _NoDataPanel(),
                    const SizedBox(height: 16),
                    _DataSourceFooter(
                      publicationDate: latestDay?.publicationDate,
                      lastUpdated: state.window?.lastSuccessfulFetch,
                    ),
                    if (state.isLoading && state.window != null) ...[
                      const SizedBox(height: 12),
                      _InlineProgress(
                        completed: state.completed,
                        total: state.total,
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<CurrencyRate> _availableRates(
    List<CurrencyRate> currentRates,
    List<HistoricalDay> days,
  ) {
    final ratesByCode = <String, CurrencyRate>{};
    for (final rate in currentRates) {
      ratesByCode[rate.code] = rate;
    }
    for (final day in days.reversed) {
      for (final rate in day.rates) {
        ratesByCode.putIfAbsent(rate.code, () => rate);
      }
    }
    return ratesByCode.values.toList()
      ..sort((a, b) => a.code.compareTo(b.code));
  }

  HistoricalDay? _latestAvailableDay(List<HistoricalDay> days) {
    for (final day in days.reversed) {
      if (day.isAvailable) return day;
    }
    return null;
  }

  void _openPicker(
    BuildContext context,
    WidgetRef ref,
    List<CurrencyRate> rates,
    bool isFrom,
  ) {
    if (rates.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CurrencyPickerSheet(
        rates: rates,
        onSelected: (code) {
          if (isFrom) {
            ref.read(converterProvider.notifier).setFrom(code);
          } else {
            ref.read(converterProvider.notifier).setTo(code);
          }
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.isLoading,
    required this.onRefresh,
  });

  final String title;
  final bool isLoading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'АНАЛИТИКА',
                style: TextStyle(
                  color: AppColors.teal,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 3),
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Обновить историю',
          onPressed: isLoading ? null : onRefresh,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.teal,
            side: const BorderSide(color: AppColors.border),
          ),
          icon: isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }
}

class _InitialLoading extends StatelessWidget {
  const _InitialLoading({required this.completed, required this.total});

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? null : completed / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Загружаем историю официальных курсов',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            'Проверяем даты за последний месяц',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: AppColors.border,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '$completed из ${total == 0 ? '…' : total} дат',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _InlineProgress extends StatelessWidget {
  const _InlineProgress({required this.completed, required this.total});

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? null : completed / total;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: AppColors.border,
              color: AppColors.teal,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$completed/${total == 0 ? '…' : total}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
    required this.icon,
    required this.color,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyPairSelector extends StatelessWidget {
  const _CurrencyPairSelector({
    required this.fromCode,
    required this.toCode,
    required this.onSelect,
  });

  final String fromCode;
  final String toCode;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _PairCurrency(
              code: fromCode,
              caption: 'Базовая',
              onTap: () => onSelect(true),
            ),
          ),
          Container(
            width: 1,
            height: 38,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: AppColors.border,
          ),
          Expanded(
            child: _PairCurrency(
              code: toCode,
              caption: 'Котируемая',
              onTap: () => onSelect(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _PairCurrency extends StatelessWidget {
  const _PairCurrency({
    required this.code,
    required this.caption,
    required this.onTap,
  });

  final String code;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              CurrencyFlag(code: code, size: 38),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caption,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const Icon(
                          Icons.expand_more_rounded,
                          size: 18,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CurrentRate extends StatelessWidget {
  const _CurrentRate({
    required this.fromCode,
    required this.toCode,
    required this.rate,
  });

  final String fromCode;
  final String toCode;
  final Rational? rate;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.tealDark.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Текущий курс', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 5),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: rate == null
                ? const Text(
                    'Нет данных',
                    key: ValueKey('no-rate'),
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : FittedBox(
                    key: ValueKey('$fromCode-$toCode-$rate'),
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '1 $fromCode = ${formatRational(rate!, fractionDigits: 6)} $toCode',
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 25,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChartPanel extends StatelessWidget {
  const _ChartPanel({
    required this.points,
    required this.fromCode,
    required this.toCode,
    required this.periodStart,
    required this.periodDays,
  });

  final List<HistoricalPoint> points;
  final String fromCode;
  final String toCode;
  final DateTime periodStart;
  final int periodDays;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 14, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Динамика курса',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(
                  Icons.touch_app_outlined,
                  size: 16,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 5),
                Text(
                  'Нажмите на график',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: AnalyticsLineChart(
              key: ValueKey(
                points.map((point) => '${point.date}:${point.rate}').join(),
              ),
              points: points,
              fromCode: fromCode,
              toCode: toCode,
              periodStart: periodStart,
              periodDays: periodDays,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatisticsGrid extends StatelessWidget {
  const _StatisticsGrid({
    required this.statistics,
    required this.fromCode,
    required this.toCode,
  });

  final ExchangeStatistics statistics;
  final String fromCode;
  final String toCode;

  @override
  Widget build(BuildContext context) {
    final trendColor = switch (statistics.trend) {
      ExchangeTrend.rising => const Color(0xFF52D98B),
      ExchangeTrend.falling => AppColors.danger,
      ExchangeTrend.unchanged => AppColors.teal,
    };
    final trendIcon = switch (statistics.trend) {
      ExchangeTrend.rising => Icons.trending_up_rounded,
      ExchangeTrend.falling => Icons.trending_down_rounded,
      ExchangeTrend.unchanged => Icons.trending_flat_rounded,
    };
    final trendText = switch (statistics.trend) {
      ExchangeTrend.rising => 'Рост',
      ExchangeTrend.falling => 'Падение',
      ExchangeTrend.unchanged => 'Без изменений',
    };
    final changeSign = statistics.absoluteChange > Rational.zero ? '+' : '';
    final changeValue =
        '$changeSign${formatRational(statistics.absoluteChange, fractionDigits: 6)} $toCode';
    final percentageSign = statistics.percentageChange > Rational.zero
        ? '+'
        : '';
    final changePercent =
        '$percentageSign${formatRational(statistics.percentageChange, fractionDigits: 2)}%';

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _StatCard(
              width: width,
              label: 'Минимум',
              value:
                  '${formatRational(statistics.minimum, fractionDigits: 6)} $toCode',
              icon: Icons.south_rounded,
              color: AppColors.muted,
            ),
            _StatCard(
              width: width,
              label: 'Максимум',
              value:
                  '${formatRational(statistics.maximum, fractionDigits: 6)} $toCode',
              icon: Icons.north_rounded,
              color: AppColors.teal,
            ),
            _StatCard(
              width: width,
              label: 'Средний курс',
              value:
                  '${formatRational(statistics.average, fractionDigits: 6)} $toCode',
              icon: Icons.functions_rounded,
              color: AppColors.teal,
            ),
            _StatCard(
              width: width,
              label: 'Изменение',
              value: changeValue,
              detail: changePercent,
              icon: trendIcon,
              color: trendColor,
            ),
            _StatCard(
              width: constraints.maxWidth,
              label: 'Тенденция',
              value: trendText,
              icon: trendIcon,
              color: trendColor,
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.detail,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 82),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: color == AppColors.muted ? AppColors.text : color,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 3),
            Text(
              detail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoDataPanel extends StatelessWidget {
  const _NoDataPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.query_stats_rounded,
            color: AppColors.muted,
            size: 32,
          ),
          const SizedBox(height: 8),
          Text(
            'Недостаточно данных',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Для выбранной пары пока нет доступных официальных курсов.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _DataSourceFooter extends StatelessWidget {
  const _DataSourceFooter({
    required this.publicationDate,
    required this.lastUpdated,
  });

  final DateTime? publicationDate;
  final DateTime? lastUpdated;

  @override
  Widget build(BuildContext context) {
    final dateText = publicationDate == null
        ? 'Дата публикации неизвестна'
        : 'Курс опубликован ${formatFullDate(publicationDate!)}';
    final updatedText = lastUpdated == null
        ? 'Обновление ещё не выполнялось'
        : 'Проверено ${formatFullDate(lastUpdated!.toLocal())}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.account_balance_outlined,
            size: 18,
            color: AppColors.teal,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Источник: Национальный банк Молдовы (BNM)',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$dateText · $updatedText',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
