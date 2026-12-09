import '../entities/historical_rates.dart';
import '../repositories/rates_repository.dart';

class GetHistoricalRates {
  const GetHistoricalRates(this._repository);

  final RatesRepository _repository;

  Future<HistoricalWindow> call({
    required DateTime start,
    required DateTime end,
    bool refreshRecent = false,
    void Function(int completed, int total)? onProgress,
  }) {
    return _repository.getHistoricalWindow(
      start: start,
      end: end,
      refreshRecent: refreshRecent,
      onProgress: onProgress,
    );
  }
}
