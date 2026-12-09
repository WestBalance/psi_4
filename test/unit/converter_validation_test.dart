import 'package:currencyflow_mobile/presentation/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ProviderContainer container;
  late ConverterNotifier notifier;

  setUp(() {
    container = ProviderContainer();
    notifier = container.read(converterProvider.notifier);
  });

  tearDown(() => container.dispose());

  for (final (value, expected) in [
    ('1', true),
    ('123.4567', true),
    ('123,4567', true),
    ('1000000000', true),
    ('', false),
    ('  ', false),
    ('-1', false),
    ('0', false),
    ('0.0001', true),
    ('1000000000.01', false),
    ('1.12345', false),
    ('abc', false),
    ('\$5', false),
    ('1..2', false),
  ]) {
    test('validates input "$value" as $expected', () {
      notifier.setAmount(value);

      expect(notifier.isValidAmount(), expected);
    });
  }

  test('normalizes decimal separators and rejects missing currency rates', () {
    notifier.setAmount('12,5');
    expect(notifier.isValidAmount(), isTrue);

    notifier.convert(const []);

    expect(notifier.state.result, isNull);
    expect(notifier.state.errorMessage, 'Одна из валют отсутствует в курсе');
  });
}
