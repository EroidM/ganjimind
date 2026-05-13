// lib/core/database/profile_repository.dart
//
// PROFILE REPOSITORY — manages UserProfile, RecurringTransactions, Goals, CurrencyConfig.
//
// Design decisions:
//   - This is a SECOND repository alongside the existing TransactionRepository.
//     It does NOT touch the transaction box. Separation prevents accidental
//     cross-contamination of concerns.
//   - All four models share one repository because they are all "user config"
//     data — light reads/writes, no streaming needed beyond simple notifiers.
//   - Profile is stored as a single record (key: 'profile').
//   - Goals and RecurringTransactions are stored by their UUID keys.
//   - CurrencyConfig is stored as a single record (key: 'currency_config').

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:logger/logger.dart';
import 'package:uuid/uuid.dart';

import '../models/user_profile.dart';
import '../models/recurring_transaction.dart';
import '../models/goal_model.dart';
import '../models/currency_config.dart';

const _kProfileBox    = 'profile';
const _kRecurringBox  = 'recurring_transactions';
const _kGoalsBox      = 'goals';
const _kCurrencyBox   = 'currency_config';
const _kProfileKey    = 'profile';
const _kCurrencyKey   = 'currency';
const _uuid           = Uuid();

class ProfileRepository {
  ProfileRepository._();
  static final ProfileRepository instance = ProfileRepository._();

  final Logger _log = Logger(printer: PrettyPrinter(methodCount: 0));

  late Box<dynamic>            _profileBox;
  late Box<RecurringTransaction> _recurringBox;
  late Box<GoalModel>          _goalsBox;
  late Box<dynamic>            _currencyBox;

  // ── Initialisation ────────────────────────────────────────────────────────

  /// Called from LocalDatabase.init() — after its own adapters are registered.
  static Future<void> init() async {
    // Register new adapters
    if (!Hive.isAdapterRegistered(4))  Hive.registerAdapter(UserProfileAdapter());
    if (!Hive.isAdapterRegistered(5))  Hive.registerAdapter(RecurringTransactionAdapter());
    if (!Hive.isAdapterRegistered(6))  Hive.registerAdapter(GoalModelAdapter());
    if (!Hive.isAdapterRegistered(7))  Hive.registerAdapter(CurrencyConfigAdapter());
    if (!Hive.isAdapterRegistered(8))  Hive.registerAdapter(IncomeFrequencyAdapter());
    if (!Hive.isAdapterRegistered(9))  Hive.registerAdapter(NotificationLevelAdapter());
    if (!Hive.isAdapterRegistered(10)) Hive.registerAdapter(RecurrenceFrequencyAdapter());
    if (!Hive.isAdapterRegistered(11)) Hive.registerAdapter(GoalTypeAdapter());
    if (!Hive.isAdapterRegistered(12)) Hive.registerAdapter(CurrencyEntryAdapter());

    instance._profileBox   = await Hive.openBox<dynamic>(_kProfileBox);
    instance._recurringBox = await Hive.openBox<RecurringTransaction>(_kRecurringBox);
    instance._goalsBox     = await Hive.openBox<GoalModel>(_kGoalsBox);
    instance._currencyBox  = await Hive.openBox<dynamic>(_kCurrencyBox);

    instance._log.i('ProfileRepository ready');
  }

  // ── UserProfile ───────────────────────────────────────────────────────────

  UserProfile getProfile() {
    return _profileBox.get(_kProfileKey) as UserProfile? ?? const UserProfile();
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _profileBox.put(_kProfileKey, profile);
    _log.d('Profile saved: step ${profile.lastCompletedStep}');
  }

  bool get isOnboardingComplete => getProfile().isOnboardingComplete;

  // ── Recurring Transactions ────────────────────────────────────────────────

  List<RecurringTransaction> getAllRecurring() =>
      _recurringBox.values.toList();

  List<RecurringTransaction> getDueRecurring() =>
      _recurringBox.values.where((r) => r.isDue).toList();

  Future<RecurringTransaction> addRecurring({
    required String label,
    required double amount,
    required TransactionType type,
    required TransactionCategory category,
    required RecurrenceFrequency frequency,
    required DateTime startDate,
    String? currencyCode,
  }) async {
    final r = RecurringTransaction(
      id:        _uuid.v4(),
      label:     label,
      amount:    amount,
      type:      type,
      category:  category,
      frequency: frequency,
      startDate: startDate,
      currencyCode: currencyCode,
    );
    await _recurringBox.put(r.id, r);
    _log.d('Recurring added: ${r.label}');
    return r;
  }

  Future<void> updateRecurringLastFired(String id, DateTime firedAt) async {
    final existing = _recurringBox.get(id);
    if (existing == null) return;
    await _recurringBox.put(id, existing.copyWith(lastFiredAt: firedAt));
  }

  Future<void> toggleRecurring(String id, {required bool isActive}) async {
    final existing = _recurringBox.get(id);
    if (existing == null) return;
    await _recurringBox.put(id, existing.copyWith(isActive: isActive));
  }

  Future<void> deleteRecurring(String id) async => _recurringBox.delete(id);

  // ── Goals ─────────────────────────────────────────────────────────────────

  List<GoalModel> getAllGoals() =>
      _goalsBox.values.where((g) => !g.isArchived).toList();

  Future<GoalModel> addGoal({
    required String title,
    required double targetAmount,
    required GoalType type,
    DateTime? deadline,
    String? linkedCategory,
    String? iconEmoji,
  }) async {
    final goal = GoalModel(
      id:             _uuid.v4(),
      title:          title,
      targetAmount:   targetAmount,
      type:           type,
      createdAt:      DateTime.now(),
      deadline:       deadline,
      linkedCategory: linkedCategory,
      iconEmoji:      iconEmoji,
    );
    await _goalsBox.put(goal.id, goal);
    _log.d('Goal added: ${goal.title}');
    return goal;
  }

  Future<void> updateGoal(GoalModel updated) async =>
      _goalsBox.put(updated.id, updated);

  Future<void> archiveGoal(String id) async {
    final g = _goalsBox.get(id);
    if (g == null) return;
    await _goalsBox.put(id, g.copyWith(isArchived: true));
  }

  // ── CurrencyConfig ────────────────────────────────────────────────────────

  CurrencyConfig getCurrencyConfig() {
    return _currencyBox.get(_kCurrencyKey) as CurrencyConfig?
        ?? const CurrencyConfig();
  }

  Future<void> saveCurrencyConfig(CurrencyConfig config) async =>
      _currencyBox.put(_kCurrencyKey, config);

  Future<void> updateExchangeRate(String code, double newRate) async {
    final config = getCurrencyConfig();
    final updated = config.currencies.map((c) {
      if (c.code != code) return c;
      return c.copyWith(rateToBase: newRate, rateUpdatedAt: DateTime.now());
    }).toList();
    await saveCurrencyConfig(config.copyWith(currencies: updated));
  }
}
