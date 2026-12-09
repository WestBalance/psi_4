import '../entities/currency_rate.dart';

abstract interface class RatesRepository {
  Future<List<CurrencyRate>> getOfficialRates({DateTime? date});
  Future<List<CurrencyRate>> getCachedRates();
  Future<void> saveRates(List<CurrencyRate> rates);
  Future<List<CurrencyRate>> getHistory({required int days});
}
