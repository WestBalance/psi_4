import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class CurrencyFlag extends StatelessWidget {
  const CurrencyFlag({super.key, required this.code, this.size = 38});

  final String code;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(_flag(code), style: TextStyle(fontSize: size * 0.55)),
    );
  }

  String _flag(String code) {
    const flags = {
      'MDL': '🇲🇩',
      'USD': '🇺🇸',
      'EUR': '🇪🇺',
      'GBP': '🇬🇧',
      'RON': '🇷🇴',
      'UAH': '🇺🇦',
      'RUB': '🇷🇺',
      'JPY': '🇯🇵',
      'CAD': '🇨🇦',
      'AUD': '🇦🇺',
      'CHF': '🇨🇭',
      'CNY': '🇨🇳',
      'PLN': '🇵🇱',
      'TRY': '🇹🇷',
    };
    return flags[code] ?? '◉';
  }
}
