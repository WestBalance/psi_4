import 'dart:io';

import 'package:currencyflow_mobile/data/parsers/bnm_xml_parser.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = BnmXmlParser();

  test('parses official BNM response and required currency fields', () {
    final xml = File('test/fixtures/bnm_response.xml').readAsStringSync();

    final snapshot = parser.parse(xml);

    expect(snapshot, isNotNull);
    expect(snapshot!.date, DateTime(2026, 12, 9));
    final euro = snapshot.rates.firstWhere((rate) => rate.code == 'EUR');
    expect(euro.name, 'Euro');
    expect(euro.nominal, 1);
    expect(euro.mdlPerUnit, Decimal.parse('19.4500'));
  });

  for (final (nominal, value, expected) in [
    (1, '19.45', '19.45'),
    (10, '172.5', '17.25'),
    (100, '11.25', '0.1125'),
  ]) {
    test('normalizes a nominal of $nominal correctly', () {
      final xml =
          '''
      <ValCurs Date="09.12.2026">
        <Valute><CharCode>TST</CharCode><Name>Test</Name>
        <Nominal>$nominal</Nominal><Value>$value</Value></Valute>
      </ValCurs>
    ''';

      final rate = parser
          .parse(xml)!
          .rates
          .singleWhere((rate) => rate.code == 'TST');

      expect(rate.nominal, nominal);
      expect(rate.mdlPerUnit, Decimal.parse(expected));
    });
  }

  test('returns null for an empty response', () {
    expect(parser.parse(' \n\t'), isNull);
  });

  test('returns null for malformed XML', () {
    expect(parser.parse('<ValCurs><Valute>'), isNull);
  });

  test('returns null when the response has no currency entries', () {
    expect(parser.parse('<ValCurs Date="09.12.2026"></ValCurs>'), isNull);
  });

  for (final xml in [
    '<ValCurs><Valute><CharCode>TST</CharCode><Name>Test</Name><Nominal>1</Nominal><Value>1</Value></Valute></ValCurs>',
    '<ValCurs Date="09.12.2026"><Valute><Name>Test</Name><Nominal>1</Nominal><Value>1</Value></Valute></ValCurs>',
    '<ValCurs Date="09.12.2026"><Valute><CharCode>TST</CharCode><Nominal>1</Nominal><Value>1</Value></Valute></ValCurs>',
    '<ValCurs Date="09.12.2026"><Valute><CharCode>TST</CharCode><Name>Test</Name><Value>1</Value></Valute></ValCurs>',
  ]) {
    test('rejects required field omissions', () {
      expect(parser.parse(xml), isNull);
    });
  }

  for (final value in ['0', '-1', 'invalid']) {
    test('does not accept an invalid exchange rate: $value', () {
      final xml =
          '''
        <ValCurs Date="09.12.2026">
          <Valute><CharCode>TST</CharCode><Name>Test</Name>
          <Nominal>1</Nominal><Value>$value</Value></Valute>
        </ValCurs>
      ''';

      expect(parser.parse(xml), isNull);
    });
  }
}
