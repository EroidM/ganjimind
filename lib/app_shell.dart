// lib/app_shell.dart
//
// The navigation shell. Owns the bottom nav bar and the indexed stack.
// The FAB is here because it is shared across all screens.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'; // Riverpod 3.x: StateNotifier lives here

import 'features/dashboard/dashboard_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'features/transactions/add_transaction_sheet.dart';
import 'features/insights/insights_screen.dart';
import 'features/goals/goals_screen.dart';
import 'shared/theme/app_theme.dart';

final _currentIndexProvider = StateProvider<int>((ref) => 0);

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  static const _screens = [
    DashboardScreen(),
    TransactionsScreen(),
    InsightsScreen(),
    GoalsScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(_currentIndexProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          backgroundColor: AppColors.surface,
          elevation: 0,
          onDestinationSelected: (i) =>
              ref.read(_currentIndexProvider.notifier).state = i,
          destinations: const [
            NavigationDestination(
              icon:          Icon(Icons.home_outlined),
              selectedIcon:  Icon(Icons.home_rounded),
              label:         'Dashboard',
            ),
            NavigationDestination(
              icon:          Icon(Icons.receipt_long_outlined),
              selectedIcon:  Icon(Icons.receipt_long_rounded),
              label:         'Transactions',
            ),
            NavigationDestination(
              icon:          Icon(Icons.auto_awesome_outlined),
              selectedIcon:  Icon(Icons.auto_awesome_rounded),
              label:         'Insights',
            ),
            NavigationDestination(
              icon:          Icon(Icons.flag_outlined),
              selectedIcon:  Icon(Icons.flag_rounded),
              label:         'Goals',
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => AddTransactionSheet.show(context),
        tooltip: 'Add transaction',
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
