import 'package:currencyflow_mobile/domain/entities/currency_rate.dart';
import 'package:currencyflow_mobile/domain/usecases/convert_currency.dart';
import 'package:currencyflow_mobile/domain/utils/decimal_math.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rational/rational.dart';

CurrencyRate _rate(String code, String value, {int nominal = 1}) =>
    CurrencyRate(
      code: code,
      name: code,
      nominal: nominal,
      mdlPerUnit: Decimal.parse(value),
      date: DateTime(2026, 12, 9),
    );

void main() {
  const converter = ConvertCurrency();
  final mdl = _rate('MDL', '1');
  final usd = _rate('USD', '17.25');
  final eur = _rate('EUR', '19.45');

  test('converts from and to MDL with exact decimal arithmetic', () {
    final toMdl = converter.call(
      amount: Decimal.parse('10'),
      from: usd,
      to: mdl,
    );
    final fromMdl = converter.call(
      amount: Decimal.parse('172.5'),
      from: mdl,
      to: usd,
    );

    expect(toMdl, Decimal.parse('172.5'));
    expect(fromMdl, Decimal.parse('10'));
  });

  test('converts between two foreign currencies', () {
    final result = converter.call(
      amount: Decimal.parse('10'),
      from: usd,
      to: eur,
    );

    expect(result, Decimal.parse('8.868894601542'));
  });

  test('preserves amount when currencies match', () {
    expect(
      converter.call(amount: Decimal.parse('123.45'), from: usd, to: usd),
      Decimal.parse('123.45'),
    );
  });

  test('uses the normalized per-unit rate regardless of nominal', () {
    final tenDollarUnits = _rate('USD', '17.25', nominal: 10);

    expect(
      converter.call(
        amount: Decimal.parse('10'),
        from: tenDollarUnits,
        to: mdl,
      ),
      Decimal.parse('172.5'),
    );
  });

  test('retains calculation precision and formats the result to cents', () {
    final result = converter.call(
      amount: Decimal.parse('1'),
      from: mdl,
      to: eur,
    );

    expect(result, Decimal.parse('0.051413881748'));
    expect(converter.formatResult(result), '0.05');
    expect(converter.formatResult(Decimal.parse('12345.6')), '12 345.60');
    expect(converter.formatResult(Decimal.parse('0.055')), '0.06');
  });

  test('rejects non-positive amount and missing/invalid rates', () {
    expect(
      () => converter.call(amount: Decimal.zero, from: mdl, to: usd),
      throwsArgumentError,
    );
    expect(
      () => converter.call(amount: Decimal.parse('-1'), from: mdl, to: usd),
      throwsArgumentError,
    );
    expect(
      () =>
          converter.call(amount: Decimal.one, from: _rate('BAD', '0'), to: usd),
      throwsArgumentError,
    );
  });

  test(
    'decimal conversion supports integer scale and rejects negative scale',
    () {
      expect(
        rationalToDecimal(Rational.fromInt(123), scale: 0),
        Decimal.fromInt(123),
      );
      expect(
        () => rationalToDecimal(Rational.one, scale: -1),
        throwsArgumentError,
      );
    },
  );
}
