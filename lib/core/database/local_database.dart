// lib/core/database/local_database.dart
//
// ALL reads and writes to the local Hive database go through this class.
// No other file in the app should access Hive directly.
//
// This is the persistence half of the "single source of truth" rule.
// The Riverpod provider layer sits above this and reacts to changes.

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:logger/logger.dart';

import '../models/transaction_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────────────────────

const String _kTransactionBox = 'transactions';
const String _kSmsHashBox     = 'sms_hashes';   // Set<String> of seen SMS hashes
const String _kHashSetKey     = 'hashes';

// ─────────────────────────────────────────────────────────────────────────────
// LOCAL DATABASE
// ─────────────────────────────────────────────────────────────────────────────

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  final Logger _log = Logger(printer: PrettyPrinter(methodCount: 0));
  late Box<TransactionModel> _txBox;
  late Box<dynamic> _smsHashBox;

  // [BUG-9] In-memory SMS hash cache — O(1) lookups, loaded once at init().
  final Set<String> _smsHashCache = {};

  // ── Initialisation ────────────────────────────────────────────────────────

  /// Must be called once in main() before runApp().
  /// Registers all Hive type adapters and opens boxes.
  static Future<void> init() async {
    await Hive.initFlutter();

    // Register adapters (order matters — lower typeIds first)
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransactionModelAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(TransactionTypeAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(TransactionSourceAdapter());
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(TransactionCategoryAdapter());

    instance._txBox      = await Hive.openBox<TransactionModel>(_kTransactionBox);
    instance._smsHashBox = await Hive.openBox<dynamic>(_kSmsHashBox);

    // [BUG-9] Warm in-memory cache from persisted list
    final persisted = (instance._smsHashBox.get('hashes') as List?)
        ?.cast<String>() ?? <String>[];
    instance._smsHashCache.addAll(persisted);

    instance._log.i('LocalDatabase ready — ${instance._txBox.length} transactions loaded');
  }

  // ── Transaction CRUD ─────────────────────────────────────────────────────

  /// Returns all transactions sorted by timestamp descending (newest first).
  List<TransactionModel> getAllTransactions() {
    final list = _txBox.values.toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  /// Returns transactions within [start]..[end] inclusive.
  List<TransactionModel> getTransactionsInRange(DateTime start, DateTime end) {
    return _txBox.values
        .where((t) =>
            !t.timestamp.isBefore(start) && !t.timestamp.isAfter(end))
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  /// Returns transactions for the current calendar month.
  List<TransactionModel> getThisMonthTransactions() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end   = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    return getTransactionsInRange(start, end);
  }

  /// Returns transactions for today only.
  List<TransactionModel> getTodayTransactions() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end   = DateTime(now.year, now.month, now.day, 23, 59, 59);
    return getTransactionsInRange(start, end);
  }

  /// Persists a new transaction.
  ///
  /// VALIDATION:
  ///   - amount must be > 0 (enforced by the model constructor)
  ///   - id must not already exist (guards against double-saves)
  Future<void> addTransaction(TransactionModel tx) async {
    if (_txBox.containsKey(tx.id)) {
      _log.w('Duplicate transaction id ignored: ${tx.id}');
      return;
    }
    await _txBox.put(tx.id, tx);
    _log.d('Added transaction: $tx');
  }

  /// Replaces an existing transaction with updated values.
  ///
  /// RULE: The id never changes. Balance is recalculated by the provider.
  Future<void> updateTransaction(TransactionModel updated) async {
    if (!_txBox.containsKey(updated.id)) {
      _log.e('Update failed — transaction not found: ${updated.id}');
      throw StateError('Cannot update non-existent transaction: ${updated.id}');
    }
    await _txBox.put(updated.id, updated);
    _log.d('Updated transaction: $updated');
  }

  /// Permanently deletes a transaction.
  ///
  /// The calling provider is responsible for recalculating the balance after
  /// this call. The database does not maintain a running balance — it stores
  /// raw events. Balance is always derived.
  Future<void> deleteTransaction(String id) async {
    if (!_txBox.containsKey(id)) {
      _log.w('Delete called on unknown id: $id');
      return;
    }
    await _txBox.delete(id);
    _log.d('Deleted transaction id: $id');
  }

  // ── Balance Computation ───────────────────────────────────────────────────
  //
  // Balance is ALWAYS computed from the full transaction list.
  // We do NOT store a running balance. This guarantees correctness even if
  // transactions are edited, deleted, or re-ordered.

  double computeTotalBalance() {
    return _txBox.values.fold(0.0, (sum, tx) => sum + tx.signedAmount);
  }

  double computeMonthlyIncome() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    return _txBox.values
        .where((t) => t.type == TransactionType.income && !t.timestamp.isBefore(start))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double computeMonthlyExpenses() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    return _txBox.values
        .where((t) => t.type == TransactionType.expense && !t.timestamp.isBefore(start))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double computeDailySpend() {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return _txBox.values
        .where((t) => t.type == TransactionType.expense && !t.timestamp.isBefore(start))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Returns a map of category → total spend for the current month.
  /// Used by the ring chart on the dashboard.
  Map<TransactionCategory, double> computeCategoryBreakdown() {
    final result = <TransactionCategory, double>{};
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);

    for (final tx in _txBox.values) {
      if (tx.type == TransactionType.expense && !tx.timestamp.isBefore(start)) {
        result[tx.category] = (result[tx.category] ?? 0) + tx.amount;
      }
    }
    return result;
  }

  // ── SMS Deduplication ─────────────────────────────────────────────────────

  /// Returns true if this SMS hash has been seen before.
  // [BUG-9] O(1) — reads in-memory cache, no Hive I/O per check
  bool smsHashExists(String hash) => _smsHashCache.contains(hash);

  /// Records an SMS hash so future identical messages are rejected.
  // [BUG-9] Updates both the in-memory cache and the persisted list atomically.
  Future<void> saveSmsHash(String hash) async {
    _smsHashCache.add(hash);
    await _smsHashBox.put(_kHashSetKey, _smsHashCache.toList());
  }

  // ── Reactive Stream ───────────────────────────────────────────────────────

  /// Emits every time the transaction box changes.
  /// Riverpod providers listen to this to trigger UI rebuilds.
  Stream<BoxEvent> get transactionStream => _txBox.watch();

  // ── Debug Helpers ─────────────────────────────────────────────────────────

  Future<void> clearAllData() async {
    await _txBox.clear();
    await _smsHashBox.clear();
    _smsHashCache.clear(); // [BUG-9]
    _log.w('All local data cleared');
  }

  int get transactionCount => _txBox.length;
}
