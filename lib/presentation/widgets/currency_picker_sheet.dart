import 'package:flutter/material.dart';

import '../../domain/entities/currency_rate.dart';
import '../theme/app_theme.dart';
import 'currency_flag.dart';

class CurrencyPickerSheet extends StatefulWidget {
  const CurrencyPickerSheet({
    super.key,
    required this.rates,
    required this.onSelected,
  });

  final List<CurrencyRate> rates;
  final ValueChanged<String> onSelected;

  @override
  State<CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<CurrencyPickerSheet> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.rates.where((rate) {
      final text = '${rate.code} ${_russianName(rate)} ${rate.name}'
          .toLowerCase();
      return text.contains(query.toLowerCase().trim());
    }).toList()..sort((a, b) => a.code.compareTo(b.code));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  autofocus: true,
                  onChanged: (value) => setState(() => query = value),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Поиск по коду или названию',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final rate = filtered[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      leading: CurrencyFlag(code: rate.code),
                      title: Text(
                        rate.code,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        _russianName(rate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.muted,
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onSelected(rate.code);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _russianName(CurrencyRate rate) {
    const names = {
      'MDL': 'Молдавский лей',
      'USD': 'Доллар США',
      'EUR': 'Евро',
      'GBP': 'Фунт стерлингов',
      'RON': 'Румынский лей',
      'UAH': 'Украинская гривна',
      'RUB': 'Российский рубль',
      'JPY': 'Японская йена',
      'CAD': 'Канадский доллар',
      'AUD': 'Австралийский доллар',
      'CHF': 'Швейцарский франк',
      'CNY': 'Китайский юань',
      'PLN': 'Польский злотый',
      'TRY': 'Турецкая лира',
    };
    return names[rate.code] ?? rate.name;
  }
}
