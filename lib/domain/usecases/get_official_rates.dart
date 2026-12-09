import '../entities/currency_rate.dart';
import '../repositories/rates_repository.dart';

class GetOfficialRates {
  const GetOfficialRates(this._repository);

  final RatesRepository _repository;

  Future<List<CurrencyRate>> call({DateTime? date}) {
    return _repository.getOfficialRates(date: date);
  }
}
