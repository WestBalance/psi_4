import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'converter_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const ConverterScreen(),
      const _PlaceholderScreen(
        title: 'Неделя',
        subtitle: 'История курсов за 7 дней появится на следующем этапе',
        icon: Icons.date_range_rounded,
      ),
      const _PlaceholderScreen(
        title: 'Месяц',
        subtitle: 'Аналитика за 30 дней появится на следующем этапе',
        icon: Icons.calendar_month_rounded,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.teal.withValues(alpha: 0.12),
        height: 70,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.currency_exchange_rounded),
            label: 'Конвертер',
          ),
          NavigationDestination(
            icon: Icon(Icons.view_week_rounded),
            label: 'Неделя',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            label: 'Месяц',
          ),
        ],
      ),
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44, color: AppColors.teal),
              const SizedBox(height: 14),
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
