import 'package:rational/rational.dart';

import 'currency_rate.dart';

class HistoricalDay {
  const HistoricalDay({
    required this.date,
    required this.publicationDate,
    required this.rates,
  });

  final DateTime date;
  final DateTime? publicationDate;
  final List<CurrencyRate> rates;

  bool get isAvailable => publicationDate != null && rates.isNotEmpty;
}

class HistoricalWindow {
  const HistoricalWindow({
    required this.days,
    required this.requestedStart,
    required this.requestedEnd,
    required this.sourceUnavailableDates,
    required this.networkErrorDates,
    required this.lastSuccessfulFetch,
  });

  final List<HistoricalDay> days;
  final DateTime requestedStart;
  final DateTime requestedEnd;
  final List<DateTime> sourceUnavailableDates;
  final List<DateTime> networkErrorDates;
  final DateTime? lastSuccessfulFetch;

  int get expectedDays {
    final start = DateTime.utc(
      requestedStart.year,
      requestedStart.month,
      requestedStart.day,
    );
    final end = DateTime.utc(
      requestedEnd.year,
      requestedEnd.month,
      requestedEnd.day,
    );
    return end.difference(start).inDays + 1;
  }
}

class HistoricalPoint {
  const HistoricalPoint({required this.date, required this.rate});

  final DateTime date;
  final Rational rate;
}

enum ExchangeTrend { rising, falling, unchanged }

class ExchangeStatistics {
  const ExchangeStatistics({
    required this.minimum,
    required this.maximum,
    required this.average,
    required this.absoluteChange,
    required this.percentageChange,
    required this.trend,
    required this.firstRate,
    required this.lastRate,
    required this.points,
  });

  final Rational minimum;
  final Rational maximum;
  final Rational average;
  final Rational absoluteChange;
  final Rational percentageChange;
  final ExchangeTrend trend;
  final Rational firstRate;
  final Rational lastRate;
  final List<HistoricalPoint> points;
}
