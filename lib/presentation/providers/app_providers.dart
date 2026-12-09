import 'package:dio/dio.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/bnm_remote_data_source.dart';
import '../../data/datasources/rates_local_data_source.dart';
import '../../data/repositories/rates_repository_impl.dart';
import '../../domain/entities/currency_rate.dart';
import '../../domain/entities/historical_rates.dart';
import '../../domain/repositories/rates_repository.dart';
import '../../domain/usecases/calculate_exchange_statistics.dart';
import '../../domain/usecases/convert_currency.dart';
import '../../domain/usecases/get_historical_rates.dart';
import '../../domain/usecases/get_official_rates.dart';

final dioProvider = Provider<Dio>((ref) => Dio());
final localDataSourceProvider = Provider<RatesLocalDataSource>(
  (ref) => RatesLocalDataSource(),
);
final remoteDataSourceProvider = Provider<BnmRemoteDataSource>((ref) {
  return BnmRemoteDataSource(dio: ref.watch(dioProvider));
});
final ratesRepositoryProvider = Provider<RatesRepository>((ref) {
  return RatesRepositoryImpl(
    remote: ref.watch(remoteDataSourceProvider),
    local: ref.watch(localDataSourceProvider),
  );
});
final getOfficialRatesProvider = Provider<GetOfficialRates>((ref) {
  return GetOfficialRates(ref.watch(ratesRepositoryProvider));
});
final getHistoricalRatesProvider = Provider<GetHistoricalRates>((ref) {
  return GetHistoricalRates(ref.watch(ratesRepositoryProvider));
});
final calculateExchangeStatisticsProvider =
    Provider<CalculateExchangeStatistics>(
      (ref) => const CalculateExchangeStatistics(),
    );
final convertCurrencyProvider = Provider<ConvertCurrency>(
  (ref) => const ConvertCurrency(),
);

class RatesState {
  const RatesState({
    required this.rates,
    required this.isOffline,
    required this.isRefreshing,
    required this.errorMessage,
  });

  final List<CurrencyRate> rates;
  final bool isOffline;
  final bool isRefreshing;
  final String? errorMessage;
}

class RatesNotifier extends AsyncNotifier<RatesState> {
  @override
  Future<RatesState> build() async {
    return _load();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<RatesState>();
    state = AsyncData(await _load());
  }

  Future<RatesState> _load() async {
    final repository = ref.read(ratesRepositoryProvider);
    try {
      final rates = await ref.read(getOfficialRatesProvider).call();
      return RatesState(
        rates: rates,
        isOffline: false,
        isRefreshing: false,
        errorMessage: null,
      );
    } catch (_) {
      final cached = await repository.getCachedRates();
      if (cached.isNotEmpty) {
        return RatesState(
          rates: cached,
          isOffline: true,
          isRefreshing: false,
          errorMessage: 'Нет подключения. Используются сохранённые курсы.',
        );
      }
      return const RatesState(
        rates: [],
        isOffline: true,
        isRefreshing: false,
        errorMessage: 'Не удалось загрузить курсы и нет сохранённой копии. Проверьте интернет-соединение.',
      );
    }
  }
}

final ratesProvider = AsyncNotifierProvider<RatesNotifier, RatesState>(
  RatesNotifier.new,
);

class ConverterState {
  const ConverterState({
    this.amountText = '100',
    this.fromCode = 'USD',
    this.toCode = 'MDL',
    this.result,
    this.errorMessage,
  });

  final String amountText;
  final String fromCode;
  final String toCode;
  final String? result;
  final String? errorMessage;

  ConverterState copyWith({
    String? amountText,
    String? fromCode,
    String? toCode,
    String? result,
    String? errorMessage,
  }) {
    return ConverterState(
      amountText: amountText ?? this.amountText,
      fromCode: fromCode ?? this.fromCode,
      toCode: toCode ?? this.toCode,
      result: result,
      errorMessage: errorMessage,
    );
  }
}

class ConverterNotifier extends Notifier<ConverterState> {
  @override
  ConverterState build() => const ConverterState();

  void setAmount(String value) {
    state = state.copyWith(amountText: value, result: null, errorMessage: null);
  }

  void setFrom(String code) {
    state = state.copyWith(fromCode: code, result: null, errorMessage: null);
  }

  void setTo(String code) {
    state = state.copyWith(toCode: code, result: null, errorMessage: null);
  }

  void swap() {
    state = state.copyWith(
      fromCode: state.toCode,
      toCode: state.fromCode,
      result: null,
      errorMessage: null,
    );
  }

  bool isValidAmount() {
    final value = state.amountText.trim().replaceAll(',', '.');
    if (value.isEmpty) return false;
    if (!RegExp(r'^\d+(?:\.\d{1,4})?$').hasMatch(value)) return false;
    final amount = Decimal.tryParse(value);
    if (amount == null || amount <= Decimal.zero) return false;
    return amount <= Decimal.fromInt(1000000000);
  }

  void convert(List<CurrencyRate> rates) {
    if (!isValidAmount()) {
      state = state.copyWith(
        result: null,
        errorMessage: 'Введите корректную положительную сумму',
      );
      return;
    }
    CurrencyRate? from;
    CurrencyRate? to;
    for (final rate in rates) {
      if (rate.code == state.fromCode) from = rate;
      if (rate.code == state.toCode) to = rate;
    }
    if (from == null || to == null) {
      state = state.copyWith(
        result: null,
        errorMessage: 'Одна из валют отсутствует в курсе',
      );
      return;
    }
    try {
      final amount = Decimal.parse(
        state.amountText.trim().replaceAll(',', '.'),
      );
      final result = ref
          .read(convertCurrencyProvider)
          .call(amount: amount, from: from, to: to);
      final formatted = ref.read(convertCurrencyProvider).formatResult(result);
      state = state.copyWith(
        result: '$formatted ${to.code}',
        errorMessage: null,
      );
    } on ArgumentError catch (error) {
      state = state.copyWith(
        result: null,
        errorMessage:
            error.message?.toString() ?? 'Не удалось выполнить конвертацию',
      );
    }
  }
}

final converterProvider = NotifierProvider<ConverterNotifier, ConverterState>(
  ConverterNotifier.new,
);

class AnalyticsState {
  const AnalyticsState({
    this.window,
    this.isLoading = true,
    this.completed = 0,
    this.total = 0,
    this.errorMessage,
  });

  final HistoricalWindow? window;
  final bool isLoading;
  final int completed;
  final int total;
  final String? errorMessage;
}

class AnalyticsNotifier extends Notifier<AnalyticsState> {
  @override
  AnalyticsState build() {
    Future<void>.microtask(() => _load(refreshRecent: false));
    return const AnalyticsState();
  }

  Future<void> refresh() => _load(refreshRecent: true);

  Future<void> _load({required bool refreshRecent}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(today.year, today.month, today.day - 29);
    state = AnalyticsState(
      window: state.window,
      isLoading: true,
      completed: 0,
      total: 0,
    );
    try {
      final window = await ref
          .read(getHistoricalRatesProvider)
          .call(
            start: start,
            end: DateTime(now.year, now.month, now.day),
            refreshRecent: refreshRecent,
            onProgress: (completed, total) {
              state = AnalyticsState(
                window: state.window,
                isLoading: true,
                completed: completed,
                total: total,
              );
            },
          );
      state = AnalyticsState(
        window: window,
        isLoading: false,
        completed: window.days.length,
        total: window.expectedDays,
      );
    } on Exception catch (error) {
      state = AnalyticsState(
        window: state.window,
        isLoading: false,
        completed: state.completed,
        total: state.total,
        errorMessage: 'Не удалось загрузить историю: $error',
      );
    }
  }
}

final analyticsProvider = NotifierProvider<AnalyticsNotifier, AnalyticsState>(
  AnalyticsNotifier.new,
);
