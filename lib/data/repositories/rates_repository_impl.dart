import 'package:dio/dio.dart';

import '../../domain/entities/currency_rate.dart';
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

  String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}
