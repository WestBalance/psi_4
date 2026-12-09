import 'package:rational/rational.dart';

String formatRational(
  Rational value, {
  int fractionDigits = 4,
  bool groupThousands = true,
}) {
  final numerator = value.numerator;
  final denominator = value.denominator;
  final negative = numerator.isNegative;
  final absoluteNumerator = negative ? -numerator : numerator;
  final scale = BigInt.from(10).pow(fractionDigits);
  final scaledNumerator = absoluteNumerator * scale;
  var rounded = scaledNumerator ~/ denominator;
  final remainder = scaledNumerator % denominator;
  if (remainder * BigInt.two >= denominator) {
    rounded += BigInt.one;
  }

  final digits = rounded.toString().padLeft(fractionDigits + 1, '0');
  final splitAt = digits.length - fractionDigits;
  var integer = fractionDigits == 0 ? digits : digits.substring(0, splitAt);
  if (groupThousands) {
    integer = integer.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]} ',
    );
  }
  final fraction = fractionDigits == 0 ? '' : ',${digits.substring(splitAt)}';
  return '${negative && rounded != BigInt.zero ? '−' : ''}$integer$fraction';
}

String formatShortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';

String formatFullDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
