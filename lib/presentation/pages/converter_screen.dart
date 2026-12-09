import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/currency_rate.dart';
import '../../domain/utils/decimal_math.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/currency_flag.dart';
import '../widgets/currency_picker_sheet.dart';

class ConverterScreen extends ConsumerWidget {
  const ConverterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratesAsync = ref.watch(ratesProvider);
    final converter = ref.watch(converterProvider);

    return Scaffold(
      body: SafeArea(
        child: ratesAsync.when(
          loading: () => const _LoadingView(),
          error: (_, _) => _ErrorView(
            message: 'Не удалось загрузить курсы',
            onRetry: () => ref.read(ratesProvider.notifier).refresh(),
          ),
          data: (ratesState) {
            final rates = ratesState.rates;
            if (rates.isEmpty) {
              return _ErrorView(
                message:
                    ratesState.errorMessage ??
                    'Нет доступных курсов для конвертации',
                onRetry: () => ref.read(ratesProvider.notifier).refresh(),
              );
            }
            return _ConverterContent(
              ratesState: ratesState,
              converter: converter,
              onRefresh: () => ref.read(ratesProvider.notifier).refresh(),
            );
          },
        ),
      ),
    );
  }
}

class _AmountField extends StatefulWidget {
  const _AmountField({
    required this.amount,
    required this.fromCode,
    required this.onChanged,
    required this.onPick,
  });

  final String amount;
  final String fromCode;
  final ValueChanged<String> onChanged;
  final VoidCallback onPick;

  @override
  State<_AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<_AmountField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.amount);
  }

  @override
  void didUpdateWidget(covariant _AmountField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount != widget.amount &&
        _controller.text != widget.amount) {
      _controller.text = widget.amount;
      _controller.selection = TextSelection.collapsed(
        offset: widget.amount.length,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('У вас есть', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('amount_input'),
                  onChanged: widget.onChanged,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    LengthLimitingTextInputFormatter(14),
                  ],
                  controller: _controller,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    fillColor: Colors.transparent,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 34,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _CurrencyButton(code: widget.fromCode, onTap: widget.onPick),
            ],
          ),
        ],
      ),
    );
  }
}

class _CurrencyResultField extends StatelessWidget {
  const _CurrencyResultField({
    required this.code,
    required this.name,
    required this.result,
    required this.onPick,
  });

  final String code;
  final String name;
  final String? result;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Вы получите', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          result?.replaceFirst(RegExp(r'\s+[A-Z]{3}$'), '') ??
                              '—',
                          maxLines: 1,
                          style: const TextStyle(
                            color: AppColors.tealBright,
                            fontSize: 34,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                    ),
                    if (result != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Копировать результат',
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: result!));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Результат скопирован'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        color: AppColors.muted,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _CurrencyButton(code: code, onTap: onPick),
            ],
          ),
        ],
      ),
    );
  }
}

class _CurrencyButton extends StatelessWidget {
  const _CurrencyButton({required this.code, required this.onTap});

  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.field,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minWidth: 92),
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CurrencyFlag(code: code, size: 32),
              const SizedBox(width: 7),
              Text(code, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RateMeta extends StatelessWidget {
  const _RateMeta({
    required this.from,
    required this.to,
    required this.unitRate,
    required this.date,
  });

  final CurrencyRate from;
  final CurrencyRate to;
  final Decimal unitRate;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final rateText = unitRate
        .toStringAsFixed(6)
        .replaceFirst(RegExp(r'0+$'), '');
    final dateText =
        '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.teal,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '1 ${from.code} = $rateText ${to.code}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'BNM • $dateText',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: AppColors.warning,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message ?? 'Офлайн — используются сохранённые курсы',
              style: const TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          SizedBox(height: 14),
          Text('Получаем официальные курсы'),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 42,
              color: AppColors.warning,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConverterContent extends ConsumerWidget {
  const _ConverterContent({
    required this.ratesState,
    required this.converter,
    required this.onRefresh,
  });

  final RatesState ratesState;
  final ConverterState converter;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final from =
        _findRate(ratesState.rates, converter.fromCode) ??
        ratesState.rates.first;
    final to =
        _findRate(ratesState.rates, converter.toCode) ?? ratesState.rates.first;
    final controller = ref.read(converterProvider.notifier);
    final valid = controller.isValidAmount();
    final unitRate = converter.fromCode == converter.toCode
        ? Decimal.one
        : rationalToDecimal(from.mdlPerUnit / to.mdlPerUnit, scale: 12);

    return LayoutBuilder(
      builder: (context, constraints) {
        return RefreshIndicator(
          onRefresh: () async => onRefresh(),
          color: AppColors.teal,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 36,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CONVERT',
                              style: TextStyle(
                                color: AppColors.teal,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text('Конвертер'),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Обновить курсы',
                        onPressed: onRefresh,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.teal,
                          side: const BorderSide(color: AppColors.border),
                        ),
                        icon: ratesState.isRefreshing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (ratesState.isOffline)
                    _OfflineBanner(message: ratesState.errorMessage),
                  const SizedBox(height: 12),
                  _AmountField(
                    amount: converter.amountText,
                    fromCode: from.code,
                    onChanged: controller.setAmount,
                    onPick: () =>
                        _openPicker(context, ref, ratesState.rates, true),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Semantics(
                      label: 'Поменять валюты местами',
                      button: true,
                      child: IconButton(
                        onPressed: controller.swap,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(52, 52),
                          backgroundColor: AppColors.teal,
                          foregroundColor: const Color(0xFF082018),
                          elevation: 4,
                          shadowColor: AppColors.teal.withValues(alpha: 0.25),
                        ),
                        icon: const Icon(Icons.swap_vert_rounded, size: 26),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _CurrencyResultField(
                    code: to.code,
                    name: to.name,
                    result: converter.result,
                    onPick: () =>
                        _openPicker(context, ref, ratesState.rates, false),
                  ),
                  const SizedBox(height: 12),
                  _RateMeta(
                    from: from,
                    to: to,
                    unitRate: unitRate,
                    date: from.date,
                  ),
                  if (converter.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      converter.errorMessage!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton(
                      onPressed: valid
                          ? () => controller.convert(ratesState.rates)
                          : null,
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Конвертировать'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  CurrencyRate? _findRate(List<CurrencyRate> rates, String code) {
    for (final rate in rates) {
      if (rate.code == code) return rate;
    }
    return null;
  }

  void _openPicker(
    BuildContext context,
    WidgetRef ref,
    List<CurrencyRate> rates,
    bool isFrom,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CurrencyPickerSheet(
        rates: rates,
        onSelected: (code) {
          if (isFrom) {
            ref.read(converterProvider.notifier).setFrom(code);
          } else {
            ref.read(converterProvider.notifier).setTo(code);
          }
        },
      ),
    );
  }
}
