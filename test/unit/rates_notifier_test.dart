import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:currencyflow_mobile/domain/repositories/rates_repository.dart';
import 'package:currencyflow_mobile/presentation/providers/app_providers.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRatesRepository extends Mock implements RatesRepository {}

void main() {
  late MockRatesRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = MockRatesRepository();
    container = ProviderContainer(
      overrides: [ratesRepositoryProvider.overrideWithValue(repository)],
    );
  });

  tearDown(() => container.dispose());

  test('uses saved rates when fetching current rates fails', () async {
    final cached = [
      CurrencyRate(
        code: 'USD',
        name: 'US Dollar',
        nominal: 1,
        mdlPerUnit: Decimal.parse('17.25'),
        date: DateTime(2026, 12, 9),
      ),
    ];
    when(() => repository.getOfficialRates(date: any(named: 'date')))
        .thenThrow(StateError('offline'));
    when(() => repository.getCachedRates()).thenAnswer((_) async => cached);

    final state = await container.read(ratesProvider.future);

    expect(state.rates, cached);
    expect(state.isOffline, isTrue);
    expect(state.errorMessage, contains('сохранённые курсы'));
    verify(() => repository.getCachedRates()).called(1);
  });

  test('shows an explicit offline message when no saved rates exist', () async {
    when(() => repository.getOfficialRates(date: any(named: 'date')))
        .thenThrow(StateError('offline'));
    when(() => repository.getCachedRates()).thenAnswer((_) async => const []);

    final state = await container.read(ratesProvider.future);

    expect(state.rates, isEmpty);
    expect(state.isOffline, isTrue);
    expect(state.errorMessage, contains('нет сохранённой копии'));
  });

  test('uses fresh official rates without reading the cache', () async {
    final fresh = [
      CurrencyRate(
        code: 'EUR',
        name: 'Euro',
        nominal: 1,
        mdlPerUnit: Decimal.parse('19.45'),
        date: DateTime(2026, 12, 9),
      ),
    ];
    when(() => repository.getOfficialRates(date: any(named: 'date')))
        .thenAnswer((_) async => fresh);

    final state = await container.read(ratesProvider.future);

    expect(state.rates, fresh);
    expect(state.isOffline, isFalse);
    expect(state.errorMessage, isNull);
    verifyNever(() => repository.getCachedRates());
  });
}
