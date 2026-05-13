// lib/features/transactions/transactions_screen.dart
//
// Full transaction list with search and filter capabilities.
// Grouped by date for readability.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/transaction_model.dart';
import '../../core/providers/transaction_providers.dart';
import '../../core/utils/formatters.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final transactions = ref.watch(filteredTransactionsProvider);
    final filter       = ref.watch(transactionFilterProvider);

    // Group by date
    final grouped = _groupByDate(transactions);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header + Search ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text('Transactions', style: AppTextStyles.headlineLarge),
                      const Spacer(),
                      Text(
                        '${transactions.length} records',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Search bar
                  TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search transactions...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                    ),
                    onChanged: (q) {
                      ref.read(transactionFilterProvider.notifier).state =
                          TransactionFilter(
                            type:        filter.type,
                            category:    filter.category,
                            searchQuery: q,
                          );
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Type filter chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChip(
                          label: 'All',
                          selected: filter.type == null,
                          onTap: () => ref.read(transactionFilterProvider.notifier).state =
                              const TransactionFilter(),
                        ),
                        const SizedBox(width: 6),
                        _FilterChip(
                          label: 'Income',
                          selected: filter.type == TransactionType.income,
                          color: AppColors.income,
                          onTap: () => ref.read(transactionFilterProvider.notifier).state =
                              TransactionFilter(type: TransactionType.income),
                        ),
                        const SizedBox(width: 6),
                        _FilterChip(
                          label: 'Expenses',
                          selected: filter.type == TransactionType.expense,
                          color: AppColors.expense,
                          onTap: () => ref.read(transactionFilterProvider.notifier).state =
                              TransactionFilter(type: TransactionType.expense),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── List ─────────────────────────────────────────────────────
            Expanded(
              child: transactions.isEmpty
                  ? const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No transactions found',
                      subtitle: 'Try adjusting your filters',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      itemCount: grouped.length,
                      itemBuilder: (context, index) {
                        final group = grouped[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(title: group.dateLabel),
                            ...group.transactions.map((t) => TransactionTile(
                              transaction: t,
                              onDelete: () => _confirmDelete(t.id),
                            )),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete transaction?', style: AppTextStyles.titleLarge),
        content: Text(
          'This action cannot be undone.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: TextStyle(color: AppColors.expense)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final error = await ref
          .read(transactionNotifierProvider.notifier)
          .deleteTransaction(id);
      if (error != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: AppColors.expense),
        );
      }
    }
  }

  List<_DateGroup> _groupByDate(List<TransactionModel> transactions) {
    final Map<String, List<TransactionModel>> map = {};

    for (final t in transactions) {
      final key = Formatters.relativeDate(t.timestamp);
      map.putIfAbsent(key, () => []).add(t);
    }

    return map.entries
        .map((e) => _DateGroup(dateLabel: e.key, transactions: e.value))
        .toList();
  }
}

class _DateGroup {
  final String dateLabel;
  final List<TransactionModel> transactions;
  const _DateGroup({required this.dateLabel, required this.transactions});
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.brand;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color:  selected ? c.withValues(alpha: 0.15) : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? c.withValues(alpha: 0.5) : AppColors.border,
            width: selected ? 1 : 0.5,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.label.copyWith(
            color: selected ? c : AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
