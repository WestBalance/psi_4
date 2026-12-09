import 'package:dio/dio.dart';

import '../../domain/entities/currency_rate.dart';
import '../../domain/entities/historical_rates.dart';
import '../../domain/repositories/rates_repository.dart';
import '../datasources/bnm_remote_data_source.dart';
import '../datasources/rates_local_data_source.dart';

class RatesRepositoryImpl implements RatesRepository {
  RatesRepositoryImpl({required this.remote, required this.local});

  final BnmRemoteDataSource remote;
  final RatesLocalDataSource local;

  @override
  Future<List<CurrencyRate>> getOfficialRates({DateTime? date}) async {
    final requestedDate = date ?? DateTime.now();
    Object? lastError;
    for (var offset = 0; offset < 7; offset++) {
      final candidate = DateTime(
        requestedDate.year,
        requestedDate.month,
        requestedDate.day - offset,
      );
      try {
        final snapshot = await remote.fetch(candidate);
        if (snapshot != null && snapshot.rates.isNotEmpty) {
          await local.save(snapshot.rates);
          return snapshot.rates;
        }
        lastError = StateError('Пустой ответ за ${_date(candidate)}');
      } on DioException catch (error) {
        lastError = error;
      } on FormatException catch (error) {
        lastError = error;
      } catch (error) {
        lastError = error;
      }
    }
    throw lastError is StateError
        ? lastError
        : StateError('Не удалось получить официальные курсы');
  }

  @override
  Future<List<CurrencyRate>> getCachedRates() => local.getLatest();

  @override
  Future<void> saveRates(List<CurrencyRate> rates) => local.save(rates);

  @override
  Future<List<CurrencyRate>> getHistory({required int days}) =>
      local.getHistory(days);

  @override
  Future<HistoricalWindow> getHistoricalWindow({
    required DateTime start,
    required DateTime end,
    bool refreshRecent = false,
    void Function(int completed, int total)? onProgress,
  }) async {
    final firstDay = _dateOnly(start);
    final lastDay = _dateOnly(end);
    final fetchStart = DateTime(
      firstDay.year,
      firstDay.month,
      firstDay.day - 7,
    );
    final dates = _datesBetween(fetchStart, lastDay);
    final coverage = await local.getCoverage(fetchStart, lastDay);
    var snapshotStart = fetchStart;
    for (final item in coverage.values) {
      if (item.publicationDate.isBefore(snapshotStart)) {
        snapshotStart = item.publicationDate;
      }
    }
    final snapshots = await local.getSnapshots(snapshotStart, lastDay);
    final now = _dateOnly(DateTime.now());
    final refreshFrom = now.subtract(Duration(days: refreshRecent ? 3 : 1));
    final datesToFetch = dates
        .where((date) {
          final cachedCoverage = coverage[date];
          final hasCachedSnapshot =
              cachedCoverage != null &&
              snapshots.containsKey(cachedCoverage.publicationDate);
          final hasDirectSnapshot = snapshots.containsKey(date);
          final recentlyUpdated = !date.isBefore(refreshFrom);
          return recentlyUpdated || (!hasCachedSnapshot && !hasDirectSnapshot);
        })
        .toList(growable: false);

    final fetched = <DateTime, List<CurrencyRate>>{};
    final failures = <DateTime>{};
    var completed = dates.length - datesToFetch.length;
    onProgress?.call(completed, dates.length);
    var nextIndex = 0;
    Future<void> worker() async {
      while (true) {
        final index = nextIndex++;
        if (index >= datesToFetch.length) return;
        final date = datesToFetch[index];
        try {
          final snapshot = await remote.fetch(date);
          if (snapshot == null || snapshot.rates.length < 2) {
            failures.add(date);
          } else {
            fetched[date] = snapshot.rates;
          }
        } on DioException {
          failures.add(date);
        } on FormatException {
          failures.add(date);
        } on StateError {
          failures.add(date);
        }
        completed++;
        onProgress?.call(completed, dates.length);
      }
    }

    await Future.wait(List.generate(4, (_) => worker()));

    DateTime? effectivePublication;
    List<CurrencyRate>? effectiveRates;
    DateTime? lastSuccessfulFetch;
    final resolved = <DateTime, HistoricalDay>{};

    for (final date in dates) {
      final newlyFetched = fetched[date];
      if (newlyFetched != null) {
        final sameAsPrevious =
            effectiveRates != null &&
            _signature(newlyFetched) == _signature(effectiveRates);
        if (!sameAsPrevious || effectivePublication == null) {
          effectivePublication = date;
          effectiveRates = newlyFetched;
          await local.save(newlyFetched);
        }
        await local.saveCoverage(
          requestedDate: date,
          publicationDate: effectivePublication,
          status: sameAsPrevious ? 'unchanged' : 'published',
        );
        lastSuccessfulFetch = date;
      } else {
        final cachedCoverage = coverage[date];
        final cachedPublication = cachedCoverage?.publicationDate;
        final cachedRates = cachedPublication == null
            ? snapshots[date]
            : snapshots[cachedPublication];

        if (cachedRates != null && cachedRates.length > 1) {
          final sameAsPrevious =
              effectiveRates != null &&
              _signature(cachedRates) == _signature(effectiveRates);
          if (cachedCoverage != null) {
            effectivePublication = cachedPublication;
            effectiveRates = cachedRates;
            final checkedAt = cachedCoverage.checkedAt;
            if (lastSuccessfulFetch == null ||
                checkedAt.isAfter(lastSuccessfulFetch)) {
              lastSuccessfulFetch = checkedAt;
            }
          } else if (!sameAsPrevious || effectivePublication == null) {
            effectivePublication = date;
            effectiveRates = cachedRates;
            await local.saveCoverage(
              requestedDate: date,
              publicationDate: date,
              status: 'published',
            );
          } else {
            await local.saveCoverage(
              requestedDate: date,
              publicationDate: effectivePublication,
              status: 'unchanged',
            );
          }
        }
      }

      if (!date.isBefore(firstDay) && !date.isAfter(lastDay)) {
        final itemCoverage = coverage[date];
        final isNewlyFetched = fetched.containsKey(date);
        final hasCachedDate =
            itemCoverage != null || snapshots.containsKey(date);
        final failedWithoutCache =
            failures.contains(date) && !hasCachedDate && !isNewlyFetched;
        final itemPublication = isNewlyFetched
            ? effectivePublication
            : itemCoverage?.publicationDate ?? effectivePublication;
        final itemRates = isNewlyFetched
            ? effectiveRates
            : itemCoverage == null
            ? effectiveRates
            : snapshots[itemCoverage.publicationDate];
        final hasResult =
            !failedWithoutCache && itemPublication != null && itemRates != null;
        if (hasResult) {
          resolved[date] = HistoricalDay(
            date: date,
            publicationDate: itemPublication,
            rates: itemRates,
          );
        } else {
          resolved[date] = HistoricalDay(
            date: date,
            publicationDate: null,
            rates: const [],
          );
        }
        if (isNewlyFetched &&
            (lastSuccessfulFetch == null ||
                date.isAfter(lastSuccessfulFetch))) {
          lastSuccessfulFetch = date;
        }
      }
    }

    final days = _datesBetween(firstDay, lastDay)
        .map(
          (date) =>
              resolved[date] ??
              HistoricalDay(date: date, publicationDate: null, rates: const []),
        )
        .toList(growable: false);
    if (fetched.isNotEmpty) {
      lastSuccessfulFetch = DateTime.now();
    }
    return HistoricalWindow(
      days: days,
      requestedStart: firstDay,
      requestedEnd: lastDay,
      sourceUnavailableDates: days
          .where((day) => !day.isAvailable)
          .map((day) => day.date)
          .toList(growable: false),
      networkErrorDates: failures
          .where((date) => !date.isBefore(firstDay) && !date.isAfter(lastDay))
          .toList(growable: false),
      lastSuccessfulFetch: lastSuccessfulFetch,
    );
  }

  List<DateTime> _datesBetween(DateTime start, DateTime end) {
    final days = <DateTime>[];
    for (
      var date = start;
      !date.isAfter(end);
      date = DateTime(date.year, date.month, date.day + 1)
    ) {
      days.add(date);
    }
    return days;
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _signature(List<CurrencyRate> rates) {
    final ordered = rates.toList()..sort((a, b) => a.code.compareTo(b.code));
    return ordered.map((rate) => '${rate.code}:${rate.mdlPerUnit}').join('|');
  }

  String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}
