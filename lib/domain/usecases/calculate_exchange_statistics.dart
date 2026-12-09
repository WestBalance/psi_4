import 'package:decimal/decimal.dart';
import 'package:rational/rational.dart';

import '../entities/currency_rate.dart';
import '../entities/historical_rates.dart';

class CalculateExchangeStatistics {
  const CalculateExchangeStatistics();

  ExchangeStatistics? call({
    required Iterable<HistoricalDay> days,
    required String fromCode,
    required String toCode,
  }) {
    final points = <HistoricalPoint>[];
    final orderedDays = days.toList()..sort((a, b) => a.date.compareTo(b.date));
    for (final day in orderedDays) {
      if (!day.isAvailable) continue;
      final from = _findRate(day.rates, fromCode);
      final to = _findRate(day.rates, toCode);
      if (from == null ||
          to == null ||
          from.mdlPerUnit <= Decimal.zero ||
          to.mdlPerUnit <= Decimal.zero) {
        continue;
      }

      final value = from.mdlPerUnit.toRational() / to.mdlPerUnit.toRational();
      if (value <= Rational.zero) continue;
      points.add(HistoricalPoint(date: day.date, rate: value));
    }

    if (points.isEmpty) return null;
    final values = points.map((point) => point.rate).toList(growable: false);
    final first = values.first;
    final last = values.last;
    final change = last - first;
    final trend = change > Rational.zero
        ? ExchangeTrend.rising
        : change < Rational.zero
        ? ExchangeTrend.falling
        : ExchangeTrend.unchanged;

    var minimum = values.first;
    var maximum = values.first;
    var sum = Rational.zero;
    for (final value in values) {
      if (value < minimum) minimum = value;
      if (value > maximum) maximum = value;
      sum += value;
    }

    return ExchangeStatistics(
      minimum: minimum,
      maximum: maximum,
      average: sum / Rational.fromInt(values.length),
      absoluteChange: change,
      percentageChange: change / first * Rational.fromInt(100),
      trend: trend,
      firstRate: first,
      lastRate: last,
      points: List.unmodifiable(points),
    );
  }

  CurrencyRate? _findRate(List<CurrencyRate> rates, String code) {
    for (final rate in rates) {
      if (rate.code == code) return rate;
    }
    return null;
  }
}
