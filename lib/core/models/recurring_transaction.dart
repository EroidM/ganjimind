// lib/core/models/recurring_transaction.dart
//
// RECURRING TRANSACTION — a template, not a real transaction.
//
// Design decisions:
//   - A RecurringTransaction is a SCHEDULE. It never appears in the transaction
//     list itself. When it fires, it calls TransactionRepository.add() to create
//     a real TransactionModel with source: TransactionSource.recurring.
//   - This keeps the transaction engine clean: only TransactionModel instances
//     affect the balance. RecurringTransaction is purely scheduling metadata.
//   - nextFireAt is always computed from lastFiredAt + frequency, never stored
//     directly. This prevents drift where stored nextFireAt becomes stale.
//   - isActive lets the user pause without deleting.
//
// INTEGRATION:
//   A background scheduler (Phase 5) reads all active recurring transactions,
//   checks if nextFireAt <= now, and calls the repository if so.
//   Until Phase 5, the dashboard can display upcoming recurring items as a
//   "preview" row — they just don't yet create real transactions automatically.

import 'package:equatable/equatable.dart';
import 'package:hive_ce/hive.dart';

import 'transaction_model.dart';

part 'recurring_transaction.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ENUMS
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 10)
enum RecurrenceFrequency {
  @HiveField(0) daily,
  @HiveField(1) weekly,
  @HiveField(2) biweekly,  // every 2 weeks
  @HiveField(3) monthly,
  @HiveField(4) quarterly,
  @HiveField(5) yearly,
}

// ─────────────────────────────────────────────────────────────────────────────
// MODEL
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 5)
class RecurringTransaction extends Equatable {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String label;             // e.g. "Netflix", "House rent", "Salary"

  @HiveField(2)
  final double amount;            // Always positive

  @HiveField(3)
  final TransactionType type;     // Reuses existing enum — no duplication

  @HiveField(4)
  final TransactionCategory category;

  @HiveField(5)
  final RecurrenceFrequency frequency;

  @HiveField(6)
  final DateTime startDate;       // First fire date — user-defined during onboarding

  @HiveField(7)
  final DateTime? lastFiredAt;    // Null until the first time it fires

  @HiveField(8)
  final bool isActive;

  @HiveField(9)
  final String? currencyCode;     // If null, uses the user's primaryCurrency

  @HiveField(10)
  final double? exchangeRateAtCreation; // Snapshot of rate when created, nullable

  const RecurringTransaction({
    required this.id,
    required this.label,
    required this.amount,
    required this.type,
    required this.category,
    required this.frequency,
    required this.startDate,
    this.lastFiredAt,
    this.isActive = true,
    this.currencyCode,
    this.exchangeRateAtCreation,
  }) : assert(amount > 0, 'Amount must be positive');

  // ── Derived ───────────────────────────────────────────────────────────────

  /// Returns the next DateTime this should fire, based on lastFiredAt or startDate.
  // [BUG-10] Safe month arithmetic: clamps day to last valid day of target
  // month to prevent silent overflow (e.g. Jan 31 + 1mo = Mar 2 without clamp).
  static DateTime _addMonths(DateTime base, int months) {
    final rawMonth   = base.month + months;
    final targetYear  = base.year + (rawMonth - 1) ~/ 12;
    final targetMonth = (rawMonth - 1) % 12 + 1;
    final lastDay     = DateTime(targetYear, targetMonth + 1, 0).day;
    return DateTime(
      targetYear, targetMonth,
      base.day > lastDay ? lastDay : base.day,
      base.hour, base.minute, base.second,
    );
  }

  DateTime get nextFireAt {
    final base = lastFiredAt ?? startDate;
    return switch (frequency) {
      RecurrenceFrequency.daily     => base.add(const Duration(days: 1)),
      RecurrenceFrequency.weekly    => base.add(const Duration(days: 7)),
      RecurrenceFrequency.biweekly  => base.add(const Duration(days: 14)),
      RecurrenceFrequency.monthly   => _addMonths(base, 1),   // [BUG-10]
      RecurrenceFrequency.quarterly => _addMonths(base, 3),   // [BUG-10]
      RecurrenceFrequency.yearly    => _addMonths(base, 12),  // [BUG-10]
    };
  }

  /// True if this recurring transaction is due or overdue right now.
  bool get isDue => isActive && nextFireAt.isBefore(DateTime.now());

  RecurringTransaction copyWith({
    String? label,
    double? amount,
    TransactionType? type,
    TransactionCategory? category,
    RecurrenceFrequency? frequency,
    DateTime? startDate,
    DateTime? lastFiredAt,
    bool? isActive,
    String? currencyCode,
    double? exchangeRateAtCreation,
  }) {
    return RecurringTransaction(
      id:                     id,
      label:                  label                  ?? this.label,
      amount:                 amount                 ?? this.amount,
      type:                   type                   ?? this.type,
      category:               category               ?? this.category,
      frequency:              frequency              ?? this.frequency,
      startDate:              startDate              ?? this.startDate,
      lastFiredAt:            lastFiredAt            ?? this.lastFiredAt,
      isActive:               isActive               ?? this.isActive,
      currencyCode:           currencyCode           ?? this.currencyCode,
      exchangeRateAtCreation: exchangeRateAtCreation ?? this.exchangeRateAtCreation,
    );
  }

  @override
  List<Object?> get props => [
    id, label, amount, type, category, frequency,
    startDate, lastFiredAt, isActive, currencyCode, exchangeRateAtCreation,
  ];
}
