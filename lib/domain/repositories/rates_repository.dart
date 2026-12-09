import '../entities/currency_rate.dart';
import '../entities/historical_rates.dart';

abstract interface class RatesRepository {
  Future<List<CurrencyRate>> getOfficialRates({DateTime? date});
  Future<List<CurrencyRate>> getCachedRates();
  Future<void> saveRates(List<CurrencyRate> rates);
  Future<List<CurrencyRate>> getHistory({required int days});
  Future<HistoricalWindow> getHistoricalWindow({
    required DateTime start,
    required DateTime end,
    bool refreshRecent = false,
    void Function(int completed, int total)? onProgress,
  });
}
