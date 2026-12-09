import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:currencyflow_mobile/domain/entities/historical_rates.dart';
import 'package:currencyflow_mobile/domain/usecases/calculate_exchange_statistics.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

CurrencyRate _rate(String code, String value, DateTime date) => CurrencyRate(
  code: code,
  name: code,
  nominal: 1,
  mdlPerUnit: Decimal.parse(value),
  date: date,
);

HistoricalDay _day(DateTime date, String usd, {String eur = '1'}) =>
    HistoricalDay(
      date: date,
      publicationDate: date,
      rates: [_rate('USD', usd, date), _rate('EUR', eur, date)],
    );

void main() {
  const calculator = CalculateExchangeStatistics();
  final dates = [
    DateTime(2026, 1, 1),
    DateTime(2026, 1, 2),
    DateTime(2026, 1, 3),
  ];

  test('calculates min, max, average, absolute and percentage change', () {
    final stats = calculator(
      days: [_day(dates[0], '2'), _day(dates[1], '4'), _day(dates[2], '3')],
      fromCode: 'USD',
      toCode: 'EUR',
    )!;

    expect(stats.minimum, Rational.fromInt(2));
    expect(stats.maximum, Rational.fromInt(4));
    expect(stats.average, Rational.fromInt(3));
    expect(stats.absoluteChange, Rational.fromInt(1));
    expect(stats.percentageChange, Rational.fromInt(50));
    expect(stats.trend, ExchangeTrend.rising);
  });

  for (final (values, trend, change, percent) in [
    (['2', '4'], ExchangeTrend.rising, 2, 100),
    (['4', '2'], ExchangeTrend.falling, -2, -50),
    (['3', '3'], ExchangeTrend.unchanged, 0, 0),
  ]) {
    test('classifies trend for $values', () {
      final stats = calculator(
        days: [_day(dates[0], values[0]), _day(dates[1], values[1])],
        fromCode: 'USD',
        toCode: 'EUR',
      )!;

      expect(stats.trend, trend);
      expect(stats.absoluteChange, Rational.fromInt(change));
      expect(stats.percentageChange, Rational.fromInt(percent));
    });
  }

  test('sorts unsorted days and ignores unavailable or incomplete days', () {
    final unavailable = HistoricalDay(
      date: dates[1],
      publicationDate: null,
      rates: const [],
    );
    final missingPair = HistoricalDay(
      date: dates[2],
      publicationDate: dates[2],
      rates: [_rate('USD', '7', dates[2])],
    );
    final stats = calculator(
      days: [
        _day(dates[2], '5'),
        unavailable,
        missingPair,
        _day(dates[0], '1'),
      ],
      fromCode: 'USD',
      toCode: 'EUR',
    )!;

    expect(stats.points.map((point) => point.date).toList(), [
      dates[0],
      dates[2],
    ]);
    expect(stats.firstRate, Rational.fromInt(1));
    expect(stats.lastRate, Rational.fromInt(5));
  });

  test('returns null for no usable data and supports one value', () {
    expect(calculator(days: [], fromCode: 'USD', toCode: 'EUR'), isNull);

    final stats = calculator(
      days: [_day(dates.first, '2.5')],
      fromCode: 'USD',
      toCode: 'EUR',
    )!;

    final expected = Rational.fromInt(5) / Rational.fromInt(2);
    expect(stats.minimum, expected);
    expect(stats.maximum, expected);
    expect(stats.average, expected);
    expect(stats.absoluteChange, Rational.zero);
    expect(stats.percentageChange, Rational.zero);
    expect(stats.trend, ExchangeTrend.unchanged);
  });

  test('supports identical values and a partial historical period', () {
    final stats = calculator(
      days: [_day(dates[0], '2'), _day(dates[2], '2')],
      fromCode: 'USD',
      toCode: 'EUR',
    )!;

    expect(stats.points, hasLength(2));
    expect(stats.minimum, Rational.fromInt(2));
    expect(stats.maximum, Rational.fromInt(2));
    expect(stats.trend, ExchangeTrend.unchanged);
  });
}
