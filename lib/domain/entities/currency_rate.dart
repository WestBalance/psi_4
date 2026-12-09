import 'package:decimal/decimal.dart';

class CurrencyRate {
  const CurrencyRate({
    required this.code,
    required this.name,
    required this.nominal,
    required this.mdlPerUnit,
    required this.date,
  });

  final String code;
  final String name;
  final int nominal;
  final Decimal mdlPerUnit;
  final DateTime date;

  CurrencyRate copyWith({
    String? code,
    String? name,
    int? nominal,
    Decimal? mdlPerUnit,
    DateTime? date,
  }) {
    return CurrencyRate(
      code: code ?? this.code,
      name: name ?? this.name,
      nominal: nominal ?? this.nominal,
      mdlPerUnit: mdlPerUnit ?? this.mdlPerUnit,
      date: date ?? this.date,
    );
  }
}
