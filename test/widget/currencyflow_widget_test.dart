import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:currencyflow_mobile/domain/entities/historical_rates.dart';
import 'package:currencyflow_mobile/presentation/pages/main_navigation.dart';
import 'package:currencyflow_mobile/presentation/providers/app_providers.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

CurrencyRate _rate(String code, String value, DateTime date) => CurrencyRate(
  code: code,
  name: code,
  nominal: 1,
  mdlPerUnit: Decimal.parse(value),
  date: date,
);

List<CurrencyRate> _rates(DateTime date) => [
  _rate('MDL', '1', date),
  _rate('USD', '17.25', date),
  _rate('EUR', '19.45', date),
];

class _FixedRatesNotifier extends RatesNotifier {
  _FixedRatesNotifier(this.value);

  final RatesState value;

  @override
  Future<RatesState> build() async => value;
}

class _FixedAnalyticsNotifier extends AnalyticsNotifier {
  _FixedAnalyticsNotifier(this.value);

  final AnalyticsState value;

  @override
  AnalyticsState build() => value;
}

Widget _app({
  required RatesState rates,
  AnalyticsState analytics = const AnalyticsState(
    isLoading: false,
    errorMessage: 'Не удалось загрузить тестовую историю',
  ),
}) {
  return ProviderScope(
    key: ObjectKey(analytics),
    overrides: [
      ratesProvider.overrideWith(() => _FixedRatesNotifier(rates)),
      analyticsProvider.overrideWith(() => _FixedAnalyticsNotifier(analytics)),
    ],
    child: const MaterialApp(home: MainNavigation()),
  );
}

void main() {
  final today = DateTime.now();
  final rates = _rates(today);

  testWidgets('accepts amount, converts on tap, and swaps currency direction', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        rates: RatesState(
          rates: rates,
          isOffline: false,
          isRefreshing: false,
          errorMessage: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final amountField = find.byKey(const Key('amount_input'));
    await tester.enterText(amountField, '10');
    final convertButton = find.widgetWithText(FilledButton, 'Конвертировать');
    expect(tester.widget<FilledButton>(convertButton).onPressed, isNotNull);
    await tester.tap(convertButton);
    await tester.pumpAndSettle();

    expect(find.text('172.50'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Поменять валюты местами'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 MDL ='), findsOneWidget);
  });

  testWidgets(
    'disables conversion for empty amount and reports offline rate date',
    (tester) async {
      final date = DateTime(2026, 12, 9);
      await tester.pumpWidget(
        _app(
          rates: RatesState(
            rates: _rates(date),
            isOffline: true,
            isRefreshing: false,
            errorMessage: 'Нет подключения. Используются сохранённые курсы.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('amount_input')), '');
      await tester.pump();
      final convertButton = find.widgetWithText(FilledButton, 'Конвертировать');

      expect(tester.widget<FilledButton>(convertButton).onPressed, isNull);
      expect(
        find.text('Нет подключения. Используются сохранённые курсы.'),
        findsOneWidget,
      );
      expect(find.text('BNM • 09.12.2026'), findsOneWidget);
    },
  );

  testWidgets('switches among converter, weekly, and monthly screens', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        rates: RatesState(
          rates: rates,
          isOffline: false,
          isRefreshing: false,
          errorMessage: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Конвертер'), findsWidgets);
    await tester.tap(find.text('Неделя').first);
    await tester.pumpAndSettle();
    expect(find.text('Неделя'), findsWidgets);

    await tester.tap(find.text('Месяц').first);
    await tester.pumpAndSettle();
    expect(find.text('Месяц'), findsWidgets);

    await tester.tap(find.text('Конвертер').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('amount_input')), findsOneWidget);
  });

  testWidgets('shows weekly/monthly statistics and market publication date', (
    tester,
  ) async {
    final start = DateTime(today.year, today.month, today.day - 29);
    final days = List.generate(30, (index) {
      final date = start.add(Duration(days: index));
      final rate = (17 + index / 100).toStringAsFixed(2);
      return HistoricalDay(
        date: date,
        publicationDate: date,
        rates: [_rate('MDL', '1', date), _rate('USD', rate, date)],
      );
    });
    final window = HistoricalWindow(
      days: days,
      requestedStart: start,
      requestedEnd: today,
      sourceUnavailableDates: const [],
      networkErrorDates: const [],
      lastSuccessfulFetch: today,
    );
    await tester.pumpWidget(
      _app(
        rates: RatesState(
          rates: rates,
          isOffline: false,
          isRefreshing: false,
          errorMessage: null,
        ),
        analytics: AnalyticsState(
          window: window,
          isLoading: false,
          completed: 30,
          total: 30,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Неделя').first);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    expect(find.text('Минимум'), findsOneWidget);
    expect(find.text('Максимум'), findsOneWidget);
    expect(find.text('Средний курс'), findsOneWidget);
    expect(find.text('Тенденция'), findsOneWidget);

    await tester.tap(find.text('Месяц').first);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -1600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Изменение'), findsOneWidget);
    expect(find.textContaining('Курс опубликован'), findsOneWidget);
  });

  testWidgets('shows loading, error, and no-data analytics states', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        rates: RatesState(
          rates: rates,
          isOffline: false,
          isRefreshing: false,
          errorMessage: null,
        ),
        analytics: const AnalyticsState(isLoading: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Неделя').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Загружаем историю официальных курсов'), findsOneWidget);

    await tester.tap(find.text('Конвертер').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(
      _app(
        rates: RatesState(
          rates: rates,
          isOffline: false,
          isRefreshing: false,
          errorMessage: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Неделя').first);
    await tester.pumpAndSettle();
    expect(find.text('Не удалось загрузить тестовую историю'), findsOneWidget);

    final emptyWindow = HistoricalWindow(
      days: const [],
      requestedStart: today,
      requestedEnd: today,
      sourceUnavailableDates: const [],
      networkErrorDates: const [],
      lastSuccessfulFetch: null,
    );
    await tester.pumpWidget(
      _app(
        rates: RatesState(
          rates: rates,
          isOffline: false,
          isRefreshing: false,
          errorMessage: null,
        ),
        analytics: AnalyticsState(window: emptyWindow, isLoading: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Неделя').first);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    expect(find.text('Недостаточно данных'), findsOneWidget);
  });
}
