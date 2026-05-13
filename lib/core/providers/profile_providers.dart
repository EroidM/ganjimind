// lib/core/providers/profile_providers.dart
//
// PROFILE PROVIDERS — reactive state for UserProfile, Goals, CurrencyConfig.
//
// These are additive to the existing transaction_providers.dart.
// They do NOT replace or modify any existing provider.
//
// Provider hierarchy (new):
//   profileRepositoryProvider  → singleton repo
//   profileNotifierProvider    → UserProfile state + mutations
//   goalNotifierProvider       → Goals state + mutations
//   currencyProvider           → CurrencyConfig (simpler, no notifier needed)
//   recurringProvider          → RecurringTransactions list
//   goalProgressProvider       → derived: goal + computed currentAmount

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'; // Riverpod 3.x: StateNotifier lives here

import '../database/profile_repository.dart';
import '../models/user_profile.dart';
import '../models/recurring_transaction.dart';
import '../models/goal_model.dart';
import '../models/currency_config.dart';
import '../models/transaction_model.dart';
import 'transaction_providers.dart';

// ─────────────────────────────────────────────────────────────────────────────
// REPOSITORY PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository.instance;
});

// ─────────────────────────────────────────────────────────────────────────────
// USER PROFILE NOTIFIER
// ─────────────────────────────────────────────────────────────────────────────

class ProfileNotifier extends StateNotifier<UserProfile> {
  final ProfileRepository _repo;

  ProfileNotifier(this._repo) : super(_repo.getProfile());

  // ── Step saves ────────────────────────────────────────────────────────────
  // Each onboarding step calls the relevant method.
  // Each method marks the step complete immediately — no form submission.

  Future<void> saveCurrencyStep({
    required String primaryCurrency,
    required List<String> secondaryCurrencies,
  }) async {
    final updated = state.copyWith(
      primaryCurrency:     primaryCurrency,
      secondaryCurrencies: secondaryCurrencies,
      lastCompletedStep:   state.lastCompletedStep < 1 ? 1 : state.lastCompletedStep,
    );
    await _repo.saveProfile(updated);
    state = updated;
  }

  Future<void> saveProfileStep({
    required String displayName,
    required String occupation,
    required IncomeFrequency incomeFrequency,
  }) async {
    final updated = state.copyWith(
      displayName:      displayName,
      occupation:       occupation,
      incomeFrequency:  incomeFrequency,
      lastCompletedStep: state.lastCompletedStep < 2 ? 2 : state.lastCompletedStep,
    );
    await _repo.saveProfile(updated);
    state = updated;
  }

  Future<void> saveNotificationStep(NotificationLevel level) async {
    final updated = state.copyWith(
      notificationLevel: level,
      lastCompletedStep: state.lastCompletedStep < 6 ? 6 : state.lastCompletedStep,
    );
    await _repo.saveProfile(updated);
    state = updated;
  }

  Future<void> savePermissionsStep({
    required bool smsGranted,
    required bool notifGranted,
  }) async {
    final updated = state.copyWith(
      smsPermissionGranted:          smsGranted,
      notificationPermissionGranted: notifGranted,
      lastCompletedStep:             7, // Final step — always set to 7
    );
    await _repo.saveProfile(updated);
    state = updated;
  }

  /// Called when the user skips a step. Advances the step counter without
  /// changing data so the gate knows they intentionally skipped.
  Future<void> skipStep(int stepIndex) async {
    if (state.lastCompletedStep >= stepIndex) return;
    final updated = state.copyWith(lastCompletedStep: stepIndex);
    await _repo.saveProfile(updated);
    state = updated;
  }
}

final profileNotifierProvider =
    StateNotifierProvider<ProfileNotifier, UserProfile>((ref) {
  return ProfileNotifier(ref.watch(profileRepositoryProvider));
});

// ─────────────────────────────────────────────────────────────────────────────
// CURRENCY PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

class CurrencyNotifier extends StateNotifier<CurrencyConfig> {
  final ProfileRepository _repo;

  CurrencyNotifier(this._repo) : super(_repo.getCurrencyConfig());

  Future<void> save(CurrencyConfig config) async {
    await _repo.saveCurrencyConfig(config);
    state = config;
  }

  Future<void> updateRate(String code, double rate) async {
    await _repo.updateExchangeRate(code, rate);
    state = _repo.getCurrencyConfig();
  }
}

final currencyNotifierProvider =
    StateNotifierProvider<CurrencyNotifier, CurrencyConfig>((ref) {
  return CurrencyNotifier(ref.watch(profileRepositoryProvider));
});

// ─────────────────────────────────────────────────────────────────────────────
// GOAL NOTIFIER
// ─────────────────────────────────────────────────────────────────────────────

class GoalNotifier extends StateNotifier<List<GoalModel>> {
  final ProfileRepository _repo;

  GoalNotifier(this._repo) : super(_repo.getAllGoals());

  void _reload() => state = _repo.getAllGoals();

  Future<void> addGoal({
    required String title,
    required double targetAmount,
    required GoalType type,
    DateTime? deadline,
    String? linkedCategory,
    String? iconEmoji,
  }) async {
    await _repo.addGoal(
      title:          title,
      targetAmount:   targetAmount,
      type:           type,
      deadline:       deadline,
      linkedCategory: linkedCategory,
      iconEmoji:      iconEmoji,
    );
    _reload();
  }

  Future<void> updateGoal(GoalModel updated) async {
    await _repo.updateGoal(updated);
    _reload();
  }

  Future<void> archiveGoal(String id) async {
    await _repo.archiveGoal(id);
    _reload();
  }
}

final goalNotifierProvider =
    StateNotifierProvider<GoalNotifier, List<GoalModel>>((ref) {
  return GoalNotifier(ref.watch(profileRepositoryProvider));
});

// ─────────────────────────────────────────────────────────────────────────────
// RECURRING TRANSACTION PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

// [BUG-12] RecurringNotifier replaces the static Provider so that adding,
// toggling, or deleting a recurring transaction triggers UI rebuilds.
class RecurringNotifier extends StateNotifier<List<RecurringTransaction>> {
  final ProfileRepository _repo;
  RecurringNotifier(this._repo) : super(_repo.getAllRecurring());

  void reload() => state = _repo.getAllRecurring();

  Future<void> toggle(String id, {required bool isActive}) async {
    await _repo.toggleRecurring(id, isActive: isActive);
    reload();
  }

  Future<void> remove(String id) async {
    await _repo.deleteRecurring(id);
    reload();
  }
}

final recurringNotifierProvider =
    StateNotifierProvider<RecurringNotifier, List<RecurringTransaction>>((ref) {
  return RecurringNotifier(ref.watch(profileRepositoryProvider));
});

// Convenience read-only alias — screens watch this, mutations go via notifier.
final recurringProvider = Provider<List<RecurringTransaction>>((ref) {
  return ref.watch(recurringNotifierProvider);
});

// ─────────────────────────────────────────────────────────────────────────────
// GOAL PROGRESS PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

/// A goal paired with its computed current amount.
class GoalWithProgress {
  final GoalModel goal;
  final double currentAmount;

  const GoalWithProgress({required this.goal, required this.currentAmount});

  double get ratio => goal.progressRatio(currentAmount);
  bool get isComplete => goal.isComplete(currentAmount);
}

/// Derived provider — reads both goals and transactions.
/// No mutation. Recomputes whenever either changes.
final goalProgressProvider = Provider<List<GoalWithProgress>>((ref) {
  final goals        = ref.watch(goalNotifierProvider);
  final transactions = ref.watch(allTransactionsProvider);
  final now          = DateTime.now();

  return goals.map((goal) {
    // Filter transactions relevant to this goal
    final relevant = transactions.where((tx) {
      // Match by category if linked
      if (goal.linkedCategory != null &&
          tx.category.name != goal.linkedCategory) return false;
      // For savings goals: count income transactions from creation date
      // For spending goals: count expense transactions this month
      if (goal.type == GoalType.savings) {
        return tx.type == TransactionType.income &&
               !tx.timestamp.isBefore(goal.createdAt);
      } else {
        // spending cap — this month only
        return tx.type == TransactionType.expense &&
               tx.timestamp.year  == now.year &&
               tx.timestamp.month == now.month;
      }
    });

    final current = relevant.fold(0.0, (sum, tx) => sum + tx.amount);

    return GoalWithProgress(goal: goal, currentAmount: current);
  }).toList();
});
