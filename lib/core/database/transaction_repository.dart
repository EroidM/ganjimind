// lib/core/database/transaction_repository.dart
//
// THE TRANSACTION ENGINE.
//
// This is the only class allowed to call LocalDatabase methods that mutate
// data. All other classes (providers, SMS parser, AI) must go through here.
//
// Responsibilities:
//   1. Validate incoming data
//   2. Generate IDs
//   3. Delegate to LocalDatabase
//   4. Return results to the caller
//
// It does NOT know about Flutter widgets or Riverpod. Pure Dart.

import 'package:uuid/uuid.dart';
import 'package:logger/logger.dart';

import '../models/transaction_model.dart';
import 'local_database.dart';

const _uuid = Uuid();

// ─────────────────────────────────────────────────────────────────────────────
// RESULT TYPES
// ─────────────────────────────────────────────────────────────────────────────

/// Wraps the outcome of any repository operation.
/// The UI can switch on this to show success or an error message.
sealed class RepositoryResult<T> {
  const RepositoryResult();
}

class RepositorySuccess<T> extends RepositoryResult<T> {
  final T value;
  const RepositorySuccess(this.value);
}

class RepositoryFailure<T> extends RepositoryResult<T> {
  final String message;
  const RepositoryFailure(this.message);
}

// ─────────────────────────────────────────────────────────────────────────────
// REPOSITORY
// ─────────────────────────────────────────────────────────────────────────────

class TransactionRepository {
  final LocalDatabase _db;
  final Logger _log = Logger(printer: PrettyPrinter(methodCount: 0));

  TransactionRepository({LocalDatabase? db})
      : _db = db ?? LocalDatabase.instance;

  // ── Validation ────────────────────────────────────────────────────────────

  /// All inputs are validated here before touching the database.
  String? _validate({
    required double amount,
    required TransactionType type,
    required TransactionCategory category,
    required DateTime timestamp,
    String? smsHash,
  }) {
    if (amount <= 0)        return 'Amount must be greater than zero';
    if (amount > 1e9)       return 'Amount exceeds the maximum allowed value';
    if (timestamp.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return 'Timestamp cannot be in the future';
    }
    // Duplicate SMS guard
    if (smsHash != null && _db.smsHashExists(smsHash)) {
      return 'This SMS transaction has already been recorded';
    }
    return null; // null = valid
  }

  // ── Add ───────────────────────────────────────────────────────────────────

  /// Creates and persists a new transaction.
  /// Returns the saved model on success, or an error message on failure.
  Future<RepositoryResult<TransactionModel>> add({
    required double amount,
    required TransactionType type,
    required TransactionCategory category,
    required TransactionSource source,
    DateTime? timestamp,
    String? notes,
    String? smsHash,
    String? externalRef,
  }) async {
    final ts = timestamp ?? DateTime.now();

    final error = _validate(
      amount: amount,
      type: type,
      category: category,
      timestamp: ts,
      smsHash: smsHash,
    );

    if (error != null) {
      _log.w('Transaction validation failed: $error');
      return RepositoryFailure(error);
    }

    final tx = TransactionModel(
      id:          _uuid.v4(),
      amount:      amount,
      type:        type,
      category:    category,
      timestamp:   ts,
      source:      source,
      notes:       notes,
      smsHash:     smsHash,
      externalRef: externalRef,
    );

    try {
      await _db.addTransaction(tx);
      if (smsHash != null) await _db.saveSmsHash(smsHash);
      _log.i('Transaction added: ${tx.id}');
      return RepositorySuccess(tx);
    } catch (e) {
      _log.e('Failed to persist transaction', error: e);
      return RepositoryFailure('Failed to save transaction: $e');
    }
  }

  // ── Update ────────────────────────────────────────────────────────────────

  /// Updates an existing transaction. The id must already exist.
  Future<RepositoryResult<TransactionModel>> update(
    TransactionModel original, {
    double? amount,
    TransactionType? type,
    TransactionCategory? category,
    DateTime? timestamp,
    String? notes,
  }) async {
    final newAmount    = amount    ?? original.amount;
    final newType      = type      ?? original.type;
    final newCategory  = category  ?? original.category;
    final newTimestamp = timestamp ?? original.timestamp;

    final error = _validate(
      amount: newAmount,
      type: newType,
      category: newCategory,
      timestamp: newTimestamp,
    );

    if (error != null) {
      return RepositoryFailure(error);
    }

    final updated = original.copyWith(
      amount:    newAmount,
      type:      newType,
      category:  newCategory,
      timestamp: newTimestamp,
      notes:     notes,
    );

    try {
      await _db.updateTransaction(updated);
      _log.i('Transaction updated: ${updated.id}');
      return RepositorySuccess(updated);
    } catch (e) {
      return RepositoryFailure('Failed to update transaction: $e');
    }
  }

  // ── Delete ────────────────────────────────────────────────────────────────

  /// Permanently removes a transaction. Balance recalculates automatically
  /// because providers derive balance from the full list.
  Future<RepositoryResult<void>> delete(String id) async {
    try {
      await _db.deleteTransaction(id);
      _log.i('Transaction deleted: $id');
      return const RepositorySuccess(null);
    } catch (e) {
      return RepositoryFailure('Failed to delete transaction: $e');
    }
  }

  // ── Read ─────────────────────────────────────────────────────────────────

  List<TransactionModel> getAll()          => _db.getAllTransactions();
  List<TransactionModel> getThisMonth()    => _db.getThisMonthTransactions();
  List<TransactionModel> getToday()        => _db.getTodayTransactions();
  double get totalBalance                  => _db.computeTotalBalance();
  double get monthlyIncome                 => _db.computeMonthlyIncome();
  double get monthlyExpenses               => _db.computeMonthlyExpenses();
  double get dailySpend                    => _db.computeDailySpend();
  Map<TransactionCategory, double> get categoryBreakdown => _db.computeCategoryBreakdown();

  // ── Stream ────────────────────────────────────────────────────────────────

  Stream<BoxEvent> get stream => _db.transactionStream;
}
