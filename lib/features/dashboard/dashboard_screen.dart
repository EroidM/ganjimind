// lib/features/dashboard/dashboard_screen.dart
//
// THE DASHBOARD — first screen the user sees.
//
// Layout (top to bottom):
//   1. Balance card (total balance, income/expense summary)
//   2. Today + Monthly spend stat row
//   3. Ring chart (spending by category)
//   4. Recent transactions (last 5)
//
// All data comes from Riverpod providers. No direct database calls.

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/transaction_model.dart';
import '../../core/providers/transaction_providers.dart';
import '../../core/utils/formatters.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary  = ref.watch(balanceSummaryProvider);
    final recent   = ref.watch(allTransactionsProvider).take(5).toList();
    final breakdown= ref.watch(categoryBreakdownProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // ── Header ───────────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ganjimind', style: AppTextStyles.headlineLarge),
                    Text(
                      Formatters.monthYear(DateTime.now()),
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
                // Logo placeholder — replace with SVG asset
                Container(
                  width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.brand.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.brand.withValues(alpha: 0.3)),
                  ),
                  child: const Icon(Icons.account_balance_wallet_rounded,
                      color: AppColors.brandLight, size: 20),
                ),
              ],
            ).animate().fadeIn(delay: 50.ms),
            const SizedBox(height: AppSpacing.md),

            // ── Balance Card ─────────────────────────────────────────────
            _BalanceCard(summary: summary),
            const SizedBox(height: AppSpacing.md),

            // ── Stat Row ─────────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Today',
                    amount: summary.dailySpend,
                    type: TransactionType.expense,
                    icon: Icons.today_rounded,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StatCard(
                    label: 'This Month',
                    amount: summary.monthlyExpenses,
                    type: TransactionType.expense,
                    icon: Icons.calendar_month_rounded,
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 150.ms),
            const SizedBox(height: AppSpacing.md),

            // ── Ring Chart ───────────────────────────────────────────────
            if (breakdown.isNotEmpty) ...[
              AppCard(child: _SpendingChart(breakdown: breakdown))
                  .animate().fadeIn(delay: 200.ms),
              const SizedBox(height: AppSpacing.md),
            ],

            // ── Recent Transactions ──────────────────────────────────────
            SectionHeader(
              title: 'Recent transactions',
              trailing: TextButton(
                onPressed: () {},
                child: Text('See all', style: AppTextStyles.bodySmall.copyWith(color: AppColors.brandLight)),
              ),
            ),
            if (recent.isEmpty)
              const EmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'No transactions yet',
                subtitle: 'Tap + to add your first transaction',
              )
            else
              ...recent.map((t) => TransactionTile(transaction: t)),

            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BALANCE CARD
// ─────────────────────────────────────────────────────────────────────────────

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary});
  final BalanceSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.brand, AppColors.brandDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined,
                  color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              Text('Total Balance',
                  style: AppTextStyles.label.copyWith(color: Colors.white70, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            Formatters.currency(summary.totalBalance),
            style: AppTextStyles.displayLarge.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _BalanceStatItem(
                  label: 'Income',
                  amount: summary.monthlyIncome,
                  icon: Icons.arrow_downward_rounded,
                  color: const Color(0xFF80FFB8),
                ),
              ),
              Container(width: 0.5, height: 36, color: Colors.white24),
              Expanded(
                child: _BalanceStatItem(
                  label: 'Expenses',
                  amount: summary.monthlyExpenses,
                  icon: Icons.arrow_upward_rounded,
                  color: const Color(0xFFFF8B8B),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.05, end: 0);
  }
}

class _BalanceStatItem extends StatelessWidget {
  const _BalanceStatItem({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
  });

  final String label;
  final double amount;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, color: color, size: 12),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.label.copyWith(color: Colors.white60)),
              Text(
                Formatters.currencyCompact(amount),
                style: AppTextStyles.titleMedium.copyWith(color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STAT CARD
// ─────────────────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.amount,
    required this.type,
    required this.icon,
  });

  final String label;
  final double amount;
  final TransactionType type;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Text(label, style: AppTextStyles.label),
            ],
          ),
          const SizedBox(height: 6),
          AmountDisplay(
            amount: amount,
            type:   type,
            style:  AppTextStyles.amountSmall,
            showSign: false,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RING CHART (spending distribution)
// ─────────────────────────────────────────────────────────────────────────────

class _SpendingChart extends StatefulWidget {
  const _SpendingChart({required this.breakdown});
  final Map<TransactionCategory, double> breakdown;

  @override
  State<_SpendingChart> createState() => _SpendingChartState();
}

class _SpendingChartState extends State<_SpendingChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final entries = widget.breakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final total = entries.fold(0.0, (s, e) => s + e.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Spending breakdown', style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            // Ring chart
            SizedBox(
              width: 130,
              height: 130,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 36,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      setState(() {
                        _touchedIndex = response?.touchedSection?.touchedSectionIndex ?? -1;
                      });
                    },
                  ),
                  sections: entries.asMap().entries.map((entry) {
                    final idx     = entry.key;
                    final cat     = entry.value.key;
                    final amount  = entry.value.value;
                    final isTouched = idx == _touchedIndex;
                    final color   = AppColors.categoryPalette[idx % AppColors.categoryPalette.length];

                    return PieChartSectionData(
                      value:       amount,
                      color:       color,
                      radius:      isTouched ? 40 : 34,
                      showTitle:   false,
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Legend
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: entries.asMap().entries.take(5).map((entry) {
                  final idx    = entry.key;
                  final cat    = entry.value.key;
                  final amount = entry.value.value;
                  final pct    = total > 0 ? (amount / total * 100).toStringAsFixed(0) : '0';
                  final color  = AppColors.categoryPalette[idx % AppColors.categoryPalette.length];

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 8, height: 8,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(cat.name, style: AppTextStyles.bodySmall),
                        ),
                        Text('$pct%', style: AppTextStyles.label),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
