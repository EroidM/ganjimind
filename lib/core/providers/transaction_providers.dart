// lib/core/providers/transaction_providers.dart
//
// RIVERPOD PROVIDERS — the reactive glue between the repository and the UI.
//
// Architecture rule: Widgets never call the repository directly.
// They read from providers and call notifier methods.
//
// Provider hierarchy:
//   repositoryProvider          → creates the repository singleton
//   transactionNotifierProvider → owns the list, exposes mutations
//   balanceSummaryProvider      → derived, no mutation
//   categoryBreakdownProvider   → derived, no mutation
//   todayTransactionsProvider   → derived, no mutation

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'; // Riverpod 3.x: StateNotifier lives here
import 'package:hive_ce/hive.dart';

import '../database/transaction_repository.dart';
import '../models/transaction_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// REPOSITORY PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

/// A single instance of TransactionRepository.
/// Override in tests to inject a mock.
final repositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository();
});

// ─────────────────────────────────────────────────────────────────────────────
// BALANCE SUMMARY DATA CLASS
// ─────────────────────────────────────────────────────────────────────────────

class BalanceSummary {
  final double totalBalance;
  final double monthlyIncome;
  final double monthlyExpenses;
  final double dailySpend;

  const BalanceSummary({
    required this.totalBalance,
    required this.monthlyIncome,
    required this.monthlyExpenses,
    required this.dailySpend,
  });

  double get savingsRate => monthlyIncome == 0
      ? 0
      : ((monthlyIncome - monthlyExpenses) / monthlyIncome).clamp(0, 1);
}

// ─────────────────────────────────────────────────────────────────────────────
// TRANSACTION NOTIFIER STATE
// ─────────────────────────────────────────────────────────────────────────────

class TransactionState {
  final List<TransactionModel> transactions;
  final bool isLoading;
  final String? errorMessage;

  const TransactionState({
    required this.transactions,
    this.isLoading = false,
    this.errorMessage,
  });

  TransactionState copyWith({
    List<TransactionModel>? transactions,
    bool? isLoading,
    String? errorMessage,
  }) {
    return TransactionState(
      transactions: transactions ?? this.transactions,
      isLoading:    isLoading    ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TRANSACTION NOTIFIER
// ─────────────────────────────────────────────────────────────────────────────

class TransactionNotifier extends StateNotifier<TransactionState> {
  final TransactionRepository _repo;

  TransactionNotifier(this._repo)
      : super(TransactionState(transactions: _repo.getAll())) {
    // Subscribe to the Hive box stream.
    // Every time the database changes (add/update/delete), we reload.
    _repo.stream.listen((_) => _reload());
  }

  void _reload() {
    state = state.copyWith(transactions: _repo.getAll());
  }

  // ── Public Mutations ──────────────────────────────────────────────────────

  Future<String?> addTransaction({
    required double amount,
    required TransactionType type,
    required TransactionCategory category,
    required TransactionSource source,
    DateTime? timestamp,
    String? notes,
    String? smsHash,
    String? externalRef,
  }) async {
    state = state.copyWith(isLoading: true);

    final result = await _repo.add(
      amount:      amount,
      type:        type,
      category:    category,
      source:      source,
      timestamp:   timestamp,
      notes:       notes,
      smsHash:     smsHash,
      externalRef: externalRef,
    );

    state = state.copyWith(isLoading: false);

    return switch (result) {
      RepositorySuccess() => null,           // null = no error
      RepositoryFailure(:final message) => message,
    };
  }

  Future<String?> updateTransaction(
    TransactionModel original, {
    double? amount,
    TransactionType? type,
    TransactionCategory? category,
    DateTime? timestamp,
    String? notes,
  }) async {
    final result = await _repo.update(
      original,
      amount:    amount,
      type:      type,
      category:  category,
      timestamp: timestamp,
      notes:     notes,
    );

    return switch (result) {
      RepositorySuccess() => null,
      RepositoryFailure(:final message) => message,
    };
  }

  Future<String?> deleteTransaction(String id) async {
    final result = await _repo.delete(id);

    return switch (result) {
      RepositorySuccess() => null,
      RepositoryFailure(:final message) => message,
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MAIN NOTIFIER PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

final transactionNotifierProvider =
    StateNotifierProvider<TransactionNotifier, TransactionState>((ref) {
  final repo = ref.watch(repositoryProvider);
  return TransactionNotifier(repo);
});

// ─────────────────────────────────────────────────────────────────────────────
// DERIVED PROVIDERS (read-only, computed)
// ─────────────────────────────────────────────────────────────────────────────

/// All transactions, newest first.
final allTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  return ref.watch(transactionNotifierProvider).transactions;
});

/// Balance summary for the dashboard cards.
final balanceSummaryProvider = Provider<BalanceSummary>((ref) {
  // Watching the notifier ensures this recomputes on any change.
  ref.watch(transactionNotifierProvider);
  final repo = ref.read(repositoryProvider);

  return BalanceSummary(
    totalBalance:    repo.totalBalance,
    monthlyIncome:   repo.monthlyIncome,
    monthlyExpenses: repo.monthlyExpenses,
    dailySpend:      repo.dailySpend,
  );
});

/// Category → spend map for the ring chart.
final categoryBreakdownProvider =
    Provider<Map<TransactionCategory, double>>((ref) {
  ref.watch(transactionNotifierProvider);
  return ref.read(repositoryProvider).categoryBreakdown;
});

/// Only today's transactions.
final todayTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  final all = ref.watch(allTransactionsProvider);
  final today = DateTime.now();
  return all.where((t) {
    return t.timestamp.year  == today.year  &&
           t.timestamp.month == today.month &&
           t.timestamp.day   == today.day;
  }).toList();
});

/// Only this month's transactions.
final thisMonthTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  final all = ref.watch(allTransactionsProvider);
  final now = DateTime.now();
  return all.where((t) =>
    t.timestamp.year == now.year && t.timestamp.month == now.month
  ).toList();
});

/// Filter provider — used by the transactions screen search/filter.
final transactionFilterProvider = StateProvider<TransactionFilter>((ref) {
  return const TransactionFilter();
});

final filteredTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  final all    = ref.watch(allTransactionsProvider);
  final filter = ref.watch(transactionFilterProvider);
  return filter.apply(all);
});

// ─────────────────────────────────────────────────────────────────────────────
// FILTER MODEL
// ─────────────────────────────────────────────────────────────────────────────

class TransactionFilter {
  final TransactionType? type;
  final TransactionCategory? category;
  final String? searchQuery;
  final DateTime? from;
  final DateTime? to;

  const TransactionFilter({
    this.type,
    this.category,
    this.searchQuery,
    this.from,
    this.to,
  });

  List<TransactionModel> apply(List<TransactionModel> all) {
    return all.where((t) {
      if (type != null && t.type != type) return false;
      if (category != null && t.category != category) return false;
      if (from != null && t.timestamp.isBefore(from!)) return false;
      if (to   != null && t.timestamp.isAfter(to!))    return false;
      if (searchQuery != null && searchQuery!.isNotEmpty) {
        final q = searchQuery!.toLowerCase();
        return t.notes?.toLowerCase().contains(q) == true ||
               t.categoryLabel.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }
}
