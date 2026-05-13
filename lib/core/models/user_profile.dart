// lib/core/models/user_profile.dart
//
// USER PROFILE — persisted once, read everywhere.
//
// Design decisions:
//   - typeId 4 continues the existing sequence (0-3 are taken by TransactionModel
//     and its enums). Never reuse a typeId.
//   - incomeFrequency is an enum so the UI can render the right labels without
//     string comparisons.
//   - isOnboardingComplete is a single derived getter, not a stored flag.
//     It is computed from required fields. This prevents the state where a flag
//     says "complete" but actual data is missing.
//
// INTEGRATION NOTE:
//   main.dart reads this via profileProvider before deciding which screen to show.
//   OnboardingFlow writes to it step-by-step via ProfileNotifier.

import 'package:equatable/equatable.dart';
import 'package:hive_ce/hive.dart';

part 'user_profile.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ENUMS
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 8)
enum IncomeFrequency {
  @HiveField(0) monthly,
  @HiveField(1) weekly,
  @HiveField(2) biweekly,
  @HiveField(3) irregular,
}

@HiveType(typeId: 9)
enum NotificationLevel {
  @HiveField(0) all,        // every transaction + goals
  @HiveField(1) goalsOnly,  // only goal milestones
  @HiveField(2) none,
}

// ─────────────────────────────────────────────────────────────────────────────
// MODEL
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 4)
class UserProfile extends Equatable {
  // Step 2 — Currency
  @HiveField(0)
  final String primaryCurrency;        // e.g. "KES"

  @HiveField(1)
  final List<String> secondaryCurrencies; // e.g. ["USD", "EUR"]

  // Step 3 — Personal
  @HiveField(2)
  final String? displayName;

  @HiveField(3)
  final String? occupation;

  @HiveField(4)
  final IncomeFrequency incomeFrequency;

  // Step 7 — Notifications
  @HiveField(5)
  final NotificationLevel notificationLevel;

  @HiveField(6)
  final bool smsPermissionGranted;

  @HiveField(7)
  final bool notificationPermissionGranted;

  // Onboarding progress tracking
  // Stored as an int (0-7) representing the last completed step index.
  // -1 means no step has been saved yet (fresh install).
  @HiveField(8)
  final int lastCompletedStep;

  const UserProfile({
    this.primaryCurrency = 'KES',
    this.secondaryCurrencies = const [],
    this.displayName,
    this.occupation,
    this.incomeFrequency = IncomeFrequency.monthly,
    this.notificationLevel = NotificationLevel.all,
    this.smsPermissionGranted = false,
    this.notificationPermissionGranted = false,
    this.lastCompletedStep = -1,
  });

  // ── Derived ───────────────────────────────────────────────────────────────

  /// The onboarding is complete when the user has provided their name and
  /// completed at least through the permissions step (step 7, index 7).
  /// Checking displayName ensures the profile was intentionally filled, not
  /// just default-constructed.
  bool get isOnboardingComplete =>
      lastCompletedStep >= 7 && displayName != null && displayName!.isNotEmpty;

  /// Greeting string for the dashboard header.
  String get greeting {
    final hour = DateTime.now().hour;
    final salutation = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
    return displayName != null ? '$salutation, $displayName' : salutation;
  }

  // ── Mutation ─────────────────────────────────────────────────────────────

  UserProfile copyWith({
    String? primaryCurrency,
    List<String>? secondaryCurrencies,
    String? displayName,
    String? occupation,
    IncomeFrequency? incomeFrequency,
    NotificationLevel? notificationLevel,
    bool? smsPermissionGranted,
    bool? notificationPermissionGranted,
    int? lastCompletedStep,
  }) {
    return UserProfile(
      primaryCurrency:              primaryCurrency              ?? this.primaryCurrency,
      secondaryCurrencies:          secondaryCurrencies          ?? this.secondaryCurrencies,
      displayName:                  displayName                  ?? this.displayName,
      occupation:                   occupation                   ?? this.occupation,
      incomeFrequency:              incomeFrequency              ?? this.incomeFrequency,
      notificationLevel:            notificationLevel            ?? this.notificationLevel,
      smsPermissionGranted:         smsPermissionGranted         ?? this.smsPermissionGranted,
      notificationPermissionGranted:notificationPermissionGranted?? this.notificationPermissionGranted,
      lastCompletedStep:            lastCompletedStep            ?? this.lastCompletedStep,
    );
  }

  @override
  List<Object?> get props => [
    primaryCurrency, secondaryCurrencies, displayName, occupation,
    incomeFrequency, notificationLevel, smsPermissionGranted,
    notificationPermissionGranted, lastCompletedStep,
  ];
}
