import 'package:decimal/decimal.dart';
import 'package:xml/xml.dart';

import '../../domain/entities/currency_rate.dart';
import '../../domain/utils/decimal_math.dart';

class BnmXmlParser {
  const BnmXmlParser();

  CurrencySnapshot? parse(String xml) {
    if (xml.trim().isEmpty) {
      return null;
    }
    try {
      final document = XmlDocument.parse(xml);
      final root = document.rootElement;
      if (root.name.local != 'ValCurs') {
        return null;
      }

      final dateText = root.getAttribute('Date')?.trim();
      final date = _parseDate(dateText);
      if (date == null) {
        return null;
      }

      final rates = <CurrencyRate>[
        CurrencyRate(
          code: 'MDL',
          name: 'Moldovan Leu',
          nominal: 1,
          mdlPerUnit: Decimal.one,
          date: date,
        ),
      ];

      for (final element in root.findElements('Valute')) {
        final code = element.getElement('CharCode')?.innerText.trim();
        final name = element.getElement('Name')?.innerText.trim();
        final nominalText = element.getElement('Nominal')?.innerText.trim();
        final valueText = element.getElement('Value')?.innerText.trim();
        if (code == null ||
            code.isEmpty ||
            name == null ||
            name.isEmpty ||
            nominalText == null ||
            valueText == null) {
          continue;
        }

        final nominal = int.tryParse(nominalText);
        if (nominal == null || nominal <= 0) {
          continue;
        }
        final normalizedValue = valueText.replaceAll(',', '.');
        final value = Decimal.tryParse(normalizedValue);
        if (value == null || value <= Decimal.zero) {
          continue;
        }

        rates.add(
          CurrencyRate(
            code: code.toUpperCase(),
            name: name,
            nominal: nominal,
            mdlPerUnit: rationalToDecimal(
              value / Decimal.fromInt(nominal),
              scale: 12,
            ),
            date: date,
          ),
        );
      }
      return rates.length > 1
          ? CurrencySnapshot(date: date, rates: rates)
          : null;
    } on XmlException {
      return null;
    } on FormatException {
      return null;
    }
  }

  DateTime? _parseDate(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(value);
    if (match == null) return null;
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }
}

class CurrencySnapshot {
  const CurrencySnapshot({required this.date, required this.rates});

  final DateTime date;
  final List<CurrencyRate> rates;
}
