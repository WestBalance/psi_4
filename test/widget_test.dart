import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:currencyflow_mobile/domain/usecases/convert_currency.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('same currency preserves amount', () {
    final rate = CurrencyRate(
      code: 'MDL',
      name: 'Moldovan Leu',
      nominal: 1,
      mdlPerUnit: Decimal.one,
      date: DateTime(2026, 12, 9),
    );

    final result = const ConvertCurrency().call(
      amount: Decimal.parse('123.45'),
      from: rate,
      to: rate,
    );

    expect(result, Decimal.parse('123.45'));
  });
}
