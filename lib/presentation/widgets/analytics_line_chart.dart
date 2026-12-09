import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../domain/entities/historical_rates.dart';
import '../theme/app_theme.dart';
import '../utils/analytics_number_format.dart';

class AnalyticsLineChart extends StatelessWidget {
  const AnalyticsLineChart({
    super.key,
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
    if (points.isEmpty) {
      return const SizedBox(
        height: 240,
        child: Center(child: Text('Пока нет значений для графика')),
      );
    }

    final values = points.map((point) => point.rate.toDouble()).toList();
    final minimum = values.reduce(math.min);
    final maximum = values.reduce(math.max);
    final spread = maximum - minimum;
    final padding = spread == 0
        ? math.max(maximum.abs() * 0.015, 0.0001)
        : spread * 0.18;
    final minY = math.max(0.0, minimum - padding);
    final maxY = maximum + padding;
    final interval = math.max((maxY - minY) / 4, 0.00001);
    final maxX = math.max(periodDays - 1, 1).toDouble();
    final xInterval = math.max(1, ((periodDays - 1) / 4).ceil());

    return SizedBox(
      height: 258,
      child: Padding(
        padding: const EdgeInsets.only(top: 16, right: 12, bottom: 4),
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: maxX,
            minY: minY,
            maxY: maxY,
            clipData: const FlClipData.all(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) => FlLine(
                color: AppColors.border.withValues(alpha: 0.58),
                strokeWidth: 1,
                dashArray: [4, 4],
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 61,
                  interval: interval,
                  getTitlesWidget: (value, meta) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      _axisNumber(value),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final dayOffset = value.round();
                    if (dayOffset < 0 ||
                        dayOffset >= periodDays ||
                        (value - dayOffset).abs() > 0.1 ||
                        (dayOffset != periodDays - 1 &&
                            dayOffset % xInterval != 0)) {
                      return const SizedBox.shrink();
                    }
                    final labelDate = DateTime(
                      periodStart.year,
                      periodStart.month,
                      periodStart.day + dayOffset,
                    );
                    return SideTitleWidget(
                      meta: meta,
                      space: 8,
                      child: Text(
                        formatShortDate(labelDate),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              enabled: true,
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => AppColors.surfaceHigh,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                tooltipBorderRadius: BorderRadius.circular(12),
                tooltipPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                getTooltipItems: (spots) => spots.map((spot) {
                  final dayOffset = spot.x.round();
                  HistoricalPoint? point;
                  for (final item in points) {
                    if (_dayOffset(item.date, periodStart) == dayOffset) {
                      point = item;
                      break;
                    }
                  }
                  if (point == null) return null;
                  final date = formatFullDate(point.date);
                  final rateText = formatRational(
                    point.rate,
                    fractionDigits: 6,
                  );
                  return LineTooltipItem(
                    '$date\n1 $fromCode = $rateText $toCode',
                    const TextStyle(
                      color: AppColors.text,
                      fontSize: 12,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              getTouchLineStart: (_, _) => minY,
              getTouchLineEnd: (_, _) => maxY,
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var index = 0; index < points.length; index++)
                    FlSpot(
                      _dayOffset(points[index].date, periodStart).toDouble(),
                      values[index],
                    ),
                ],
                isCurved: points.length > 2,
                curveSmoothness: 0.18,
                color: AppColors.teal,
                barWidth: 2.8,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: points.length <= 8,
                  getDotPainter: (spot, percent, bar, index) =>
                      FlDotCirclePainter(
                        radius: 3,
                        color: AppColors.tealBright,
                        strokeWidth: 1.5,
                        strokeColor: AppColors.background,
                      ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.teal.withValues(alpha: 0.24),
                      AppColors.teal.withValues(alpha: 0.01),
                    ],
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        ),
      ),
    );
  }

  String _axisNumber(double value) {
    final digits = value.abs() < 1
        ? 4
        : value.abs() < 10
        ? 3
        : 2;
    return value.toStringAsFixed(digits);
  }

  int _dayOffset(DateTime date, DateTime start) {
    final utcDate = DateTime.utc(date.year, date.month, date.day);
    final utcStart = DateTime.utc(start.year, start.month, start.day);
    return utcDate.difference(utcStart).inDays;
  }
}
