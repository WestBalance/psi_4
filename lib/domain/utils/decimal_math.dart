import 'package:decimal/decimal.dart';
import 'package:rational/rational.dart';

Decimal rationalToDecimal(Rational rational, {int scale = 12}) {
  if (scale < 0) {
    throw ArgumentError.value(scale, 'scale', 'Должен быть неотрицательным');
  }
  final numerator = rational.numerator;
  final denominator = rational.denominator;
  final isNegative = numerator.isNegative;
  final absoluteNumerator = numerator.isNegative ? -numerator : numerator;
  final ten = BigInt.from(10);
  final scaleFactor = ten.pow(scale);
  final scaled = (absoluteNumerator * scaleFactor) ~/ denominator;

  final sign = isNegative ? '-' : '';
  final digits = scaled.toString().padLeft(scale + 1, '0');
  if (scale == 0) {
    return Decimal.parse('$sign$digits');
  }
  final splitAt = digits.length - scale;
  final integer = digits.substring(0, splitAt);
  final fraction = digits.substring(splitAt);
  return Decimal.parse('$sign$integer.$fraction');
}
