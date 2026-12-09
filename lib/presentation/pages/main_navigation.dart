import 'package:flutter/material.dart';

import 'analytics_screen.dart';
import 'converter_screen.dart';
import '../theme/app_theme.dart';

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
      const AnalyticsScreen(periodDays: 7),
      const AnalyticsScreen(periodDays: 30),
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
