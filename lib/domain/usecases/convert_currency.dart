import 'package:decimal/decimal.dart';

import '../entities/currency_rate.dart';
import '../utils/decimal_math.dart';

class ConvertCurrency {
  const ConvertCurrency();

  Decimal call({
    required Decimal amount,
    required CurrencyRate from,
    required CurrencyRate to,
  }) {
    if (amount < Decimal.zero || amount == Decimal.zero) {
      throw ArgumentError('Сумма должна быть больше нуля');
    }
    if (from.code == to.code) {
      return amount;
    }
    if (from.mdlPerUnit <= Decimal.zero || to.mdlPerUnit <= Decimal.zero) {
      throw ArgumentError('Некорректный курс валюты');
    }
    return rationalToDecimal(
      (amount * from.mdlPerUnit) / to.mdlPerUnit,
      scale: 12,
    );
  }

  String formatResult(Decimal value) {
    final valueAsString = value.toStringAsFixed(2);
    final parts = valueAsString.split('.');
    final integer = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]} ',
    );
    return parts.length == 2 ? '$integer.${parts[1]}' : integer;
  }
}
