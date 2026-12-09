import 'package:currencyflow_mobile/data/datasources/bnm_remote_data_source.dart';
import 'package:currencyflow_mobile/data/datasources/rates_local_data_source.dart';
import 'package:currencyflow_mobile/data/parsers/bnm_xml_parser.dart';
import 'package:currencyflow_mobile/data/repositories/rates_repository_impl.dart';
import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRemoteDataSource extends Mock implements BnmRemoteDataSource {}

class MockLocalDataSource extends Mock implements RatesLocalDataSource {}

class FakeDateTime extends Fake implements DateTime {}

CurrencyRate _rate(String code, String value, DateTime date) => CurrencyRate(
  code: code,
  name: code,
  nominal: 1,
  mdlPerUnit: Decimal.parse(value),
  date: date,
);

List<CurrencyRate> _rates(DateTime date, {String usd = '17.25'}) => [
  _rate('MDL', '1', date),
  _rate('USD', usd, date),
];

void main() {
  setUpAll(() => registerFallbackValue(FakeDateTime()));

  late MockRemoteDataSource remote;
  late MockLocalDataSource local;
  late RatesRepositoryImpl repository;

  setUp(() {
    remote = MockRemoteDataSource();
    local = MockLocalDataSource();
    repository = RatesRepositoryImpl(remote: remote, local: local);
  });

  test('fetches official rates and saves them locally', () async {
    final date = DateTime(2026, 12, 9);
    final rates = _rates(date);
    when(() => remote.fetch(date))
        .thenAnswer((_) async => CurrencySnapshot(date: date, rates: rates));
    when(() => local.save(rates)).thenAnswer((_) async {});

    final result = await repository.getOfficialRates(date: date);

    expect(result, rates);
    verify(() => remote.fetch(date)).called(1);
    verify(() => local.save(rates)).called(1);
  });

  test(
    'does not contact the network when consumers request cached rates',
    () async {
      final cached = _rates(DateTime(2026, 12, 8));
      when(() => local.getLatest()).thenAnswer((_) async => cached);

      expect(await repository.getCachedRates(), cached);

      verifyNever(() => remote.fetch(any()));
    },
  );

  test(
    'reports absent network and cache after exhausting the retry window',
    () async {
      when(() => remote.fetch(any())).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/official_exchange_rates'),
          type: DioExceptionType.connectionTimeout,
        ),
      );
      when(() => local.getLatest()).thenAnswer((_) async => const []);
      final requestDate = DateTime(2026, 12, 9);

      await expectLater(
        repository.getOfficialRates(date: requestDate),
        throwsA(isA<StateError>()),
      );
      expect(await repository.getCachedRates(), isEmpty);
      verify(() => remote.fetch(any())).called(7);
    },
  );

  test('rejects repeated invalid or empty official responses', () async {
    when(() => remote.fetch(any())).thenAnswer((_) async => null);

    await expectLater(
      repository.getOfficialRates(date: DateTime(2026, 12, 9)),
      throwsA(isA<StateError>()),
    );
    verify(() => remote.fetch(any())).called(7);
  });

  for (final periodDays in [7, 30]) {
    test(
      'returns and reuses a complete cached $periodDays-day window',
      () async {
        final start = DateTime(2020, 1, 1);
        final end = start.add(Duration(days: periodDays - 1));
        final cacheStart = start.subtract(const Duration(days: 7));
        final coverage = <DateTime, CachedHistoryCoverage>{};
        final snapshots = <DateTime, List<CurrencyRate>>{};
        for (var offset = -7; offset < periodDays; offset++) {
          final date = start.add(Duration(days: offset));
          coverage[date] = CachedHistoryCoverage(
            publicationDate: date,
            status: 'published',
            checkedAt: date,
          );
          snapshots[date] = _rates(date);
        }
        when(() => local.getCoverage(cacheStart, end))
            .thenAnswer((_) async => coverage);
        when(() => local.getSnapshots(cacheStart, end))
            .thenAnswer((_) async => snapshots);

        final window = await repository.getHistoricalWindow(
          start: start,
          end: end,
        );

        expect(window.days, hasLength(periodDays));
        expect(window.days.every((day) => day.isAvailable), isTrue);
        expect(window.expectedDays, periodDays);
        verifyNever(() => remote.fetch(any()));
      },
    );
  }

  test('uses the last publication across weekends and holidays', () async {
    final start = DateTime(2020, 1, 4);
    final end = DateTime(2020, 1, 6);
    final cacheStart = start.subtract(const Duration(days: 7));
    final coverage = <DateTime, CachedHistoryCoverage>{};
    final snapshots = <DateTime, List<CurrencyRate>>{};
    for (var offset = -7; offset <= 3; offset++) {
      final date = start.add(Duration(days: offset));
      final publication = date.isBefore(start)
          ? date
          : date.isBefore(DateTime(2020, 1, 6))
          ? DateTime(2020, 1, 3)
          : DateTime(2020, 1, 6);
      coverage[date] = CachedHistoryCoverage(
        publicationDate: publication,
        status: publication == date ? 'published' : 'unchanged',
        checkedAt: date,
      );
      snapshots[publication] = _rates(publication);
    }
    when(() => local.getCoverage(cacheStart, end))
        .thenAnswer((_) async => coverage);
    when(() => local.getSnapshots(cacheStart, end))
        .thenAnswer((_) async => snapshots);

    final window = await repository.getHistoricalWindow(start: start, end: end);

    expect(window.days, hasLength(3));
    expect(window.days.map((day) => day.publicationDate).toList(), [
      DateTime(2020, 1, 3),
      DateTime(2020, 1, 3),
      DateTime(2020, 1, 6),
    ]);
  });

  test('returns partial history when some dates cannot be fetched', () async {
    final start = DateTime(2020, 2, 1);
    final end = start.add(const Duration(days: 6));
    when(() => local.getCoverage(any(), end)).thenAnswer((_) async => const {});
    when(() => local.getSnapshots(any(), end))
        .thenAnswer((_) async => const {});
    when(() => local.save(any())).thenAnswer((_) async {});
    when(
      () => local.saveCoverage(
        requestedDate: any(named: 'requestedDate'),
        publicationDate: any(named: 'publicationDate'),
        status: any(named: 'status'),
      ),
    ).thenAnswer((_) async {});
    final unavailable = DateTime(2020, 2, 3);
    when(() => remote.fetch(any())).thenAnswer((invocation) async {
      final date = invocation.positionalArguments.single as DateTime;
      if (date == unavailable) return null;
      return CurrencySnapshot(date: date, rates: _rates(date));
    });

    final window = await repository.getHistoricalWindow(start: start, end: end);

    expect(window.days, hasLength(7));
    expect(window.days[2].isAvailable, isFalse);
    expect(window.days.where((day) => day.isAvailable), hasLength(6));
    expect(window.networkErrorDates, contains(unavailable));
  });
}
