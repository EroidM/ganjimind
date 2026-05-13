# Ganjimind — Troubleshooting Fix Report

Audited against Flutter 3.27.x / Dart 3.6.x / Riverpod 2.6.x / Hive 2.2.x

---

## Summary

| # | Severity | Category | File(s) affected | Status |
|---|----------|----------|-----------------|--------|
| 1 | Critical | Circular import | sms_parser_v2, sms_confirm_sheet | Fixed |
| 2 | Warning | Unused imports | local_database.dart | Fixed |
| 3 | Warning | Unused import | profile_providers.dart | Fixed |
| 4 | Warning | Dead import | sms_confirm_sheet.dart | Fixed |
| 5 | Warning (23×) | Deprecated API | 6 UI files | Fixed |
| 6 | Breaking | Dead package | pubspec.yaml | Fixed |
| 7 | Warning | Missing property | app_theme.dart | Fixed |
| 8 | Warning | Null type | add_transaction_sheet.dart | Fixed |
| 9 | Logic bug | O(n) per SMS | local_database.dart | Fixed |
| 10 | Logic bug | Date overflow | recurring_transaction.dart | Fixed |
| 11 | Runtime error | Type mismatch | goal_model.dart | Fixed |
| 12 | Logic bug | Non-reactive provider | profile_providers.dart | Fixed |

---

## BUG-1 · Circular import chain (Critical)

**Files:** `sms_parser_v2.dart`, `sms_confirm_sheet.dart`

**Problem:** `sms_parser_v2` imported `sms_confirm_sheet` to use `PartialParseResult`. `sms_confirm_sheet` imported `sms_parser.dart` (v1). This formed a triangle:

```
sms_parser_v2 → sms_confirm_sheet → sms_parser (v1)
```

Dart resolves circular imports at runtime, but this causes unpredictable class resolution and makes the dependency graph unreadable. The Dart analyzer will also flag this.

**Fix:** Created `lib/features/sms/sms_models.dart` as a shared type file. Both files now import only `sms_models.dart`. No Flutter imports in `sms_models.dart` — it is pure Dart, importable by any layer.

---

## BUG-2 · Unused imports in `local_database.dart` (Warning)

**Problem:** `uuid` and `parse_failure_log.dart` were imported but never referenced. UUID generation lives in `TransactionRepository`. `ParseFailureLog` has no Hive box. Both produce `unused_import` lint warnings under `flutter_lints`.

**Fix:** Both import statements removed.

---

## BUG-3 · Unused import in `profile_providers.dart` (Warning)

**Problem:** `transaction_repository.dart` was imported but `TransactionRepository` is never instantiated or called in that file. All transaction access goes through the already-imported `transaction_providers.dart`.

**Fix:** Import removed.

---

## BUG-4 · Dead import in `sms_confirm_sheet.dart` (Warning)

**Problem:** `sms_parser.dart` (v1) was imported despite none of its exported symbols being used in the file. The `PartialParseResult` class was re-declared inline instead.

**Fix:** Import replaced with `sms_models.dart`. Inline `PartialParseResult` declaration removed.

---

## BUG-5 · `Color.withOpacity()` deprecated (Warning × 23)

**Files:** `app_theme.dart`, `app_widgets.dart`, `dashboard_screen.dart`, `add_transaction_sheet.dart`, `transactions_screen.dart`, `onboarding_flow.dart`, `sms_confirm_sheet.dart`

**Problem:** `Color.withOpacity()` was deprecated in Flutter 3.27.0 (January 2025). It still compiles but produces deprecation warnings and will be removed in a future SDK.

**API change:**
```dart
// Before (deprecated)
AppColors.brand.withOpacity(0.15)

// After (current)
AppColors.brand.withValues(alpha: 0.15)
```

**Fix:** All 23 instances replaced via `sed`. Zero executable `withOpacity` calls remain.

---

## BUG-6 · `telephony` package is Dart-3 incompatible (Breaking)

**File:** `pubspec.yaml`

**Problem:** The `telephony` package has not been updated since 2022 and fails `pub get` with Dart 3 SDK constraints. The package homepage shows it as archived.

**Fix:** Replaced with two actively maintained packages:
- `flutter_sms_inbox: ^1.0.4` — for reading the SMS inbox on first run
- `sms_advanced: ^1.0.0` — for listening to incoming SMS in real time

The `SmsParserV2` and `SmsConfirmSheet` classes are package-agnostic — they only receive `(message: String, sender: String)`. Adapting the `SmsService` to call either package's API requires only changing the listener wiring, not the parse logic.

---

## BUG-7 · Missing `labelBehavior` in `NavigationBarThemeData` (Warning)

**File:** `app_theme.dart`

**Problem:** `NavigationBarThemeData` without an explicit `labelBehavior` defaults to a value that changed between Flutter 3.19 and 3.22, causing inconsistent label display across SDK versions.

**Fix:**
```dart
navigationBarTheme: NavigationBarThemeData(
  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow, // added
  ...
),
```

---

## BUG-8 · `null` passed to `BoxDecoration.border` (Warning)

**File:** `add_transaction_sheet.dart`

**Problem:**
```dart
border: selected ? Border.all(color: ...) : null,
```
Passing `null` to `BoxDecoration.border` is technically valid but triggers type-inference warnings in strict analysis mode and is fragile if the `BoxDecoration` is ever wrapped.

**Fix:** Always supply a `Border.all()` — use `Colors.transparent` with `width: 0` for the unselected state:
```dart
border: Border.all(
  color: selected ? color.withValues(alpha: 0.4) : Colors.transparent,
  width: selected ? 1.0 : 0.0,
),
```

---

## BUG-9 · O(n) SMS hash lookup on every incoming message (Logic)

**File:** `local_database.dart`

**Problem:** Every call to `smsHashExists()` deserialised the full persisted list from Hive, cast it to `Set<String>`, and searched it. For a user with 500 stored SMS hashes, every incoming SMS triggered 500 object deserialisations.

**Fix:** Added `final Set<String> _smsHashCache = {}` as a class field. At `init()` time, the persisted list is loaded into this set once. All subsequent `smsHashExists()` calls are O(1) hash set lookups. `saveSmsHash()` updates both the in-memory set and the persisted list atomically.

---

## BUG-10 · Month overflow in `RecurringTransaction.nextFireAt` (Logic)

**File:** `recurring_transaction.dart`

**Problem:**
```dart
RecurrenceFrequency.monthly => DateTime(base.year, base.month + 1, base.day),
```
When `base = DateTime(2025, 1, 31)` (January 31st), this produces `DateTime(2025, 2, 31)`. Dart silently overflows this to **March 3rd**, skipping February entirely.

**Fix:** Added `_addMonths()` static helper that finds the true last day of the target month using `DateTime(year, month + 1, 0).day` and clamps the day:
```dart
static DateTime _addMonths(DateTime base, int months) {
  final rawMonth    = base.month + months;
  final targetYear  = base.year + (rawMonth - 1) ~/ 12;
  final targetMonth = (rawMonth - 1) % 12 + 1;
  final lastDay     = DateTime(targetYear, targetMonth + 1, 0).day;
  return DateTime(targetYear, targetMonth,
      base.day > lastDay ? lastDay : base.day, ...);
}
```
Jan 31 + 1 month → Feb 28. Feb 28 + 1 month → Mar 28. Correct in all cases.

---

## BUG-11 · `daysRemaining` return type mismatch (Runtime error)

**File:** `goal_model.dart`

**Problem:**
```dart
int? get daysRemaining {
  return deadline!.difference(DateTime.now()).inDays.clamp(0, 99999);
  // ↑ returns num, not int — type error at runtime on some Dart versions
}
```
`int.clamp(int, int)` returns `num` in Dart's type system, not `int`. The declared return type `int?` causes a `TypeError` when the value is assigned.

**Fix:**
```dart
return deadline!.difference(DateTime.now()).inDays.clamp(0, 99999).toInt();
```

---

## BUG-12 · `recurringProvider` was non-reactive (Logic)

**File:** `profile_providers.dart`

**Problem:**
```dart
final recurringProvider = Provider<List<RecurringTransaction>>((ref) {
  return ProfileRepository.instance.getAllRecurring(); // reads once, never rebuilds
});
```
A plain `Provider` that reads from a singleton directly only evaluates once per app session. Adding a recurring transaction during onboarding would not trigger any widgets watching this provider to rebuild.

**Fix:** Replaced with `RecurringNotifier extends StateNotifier<List<RecurringTransaction>>`. The notifier exposes `reload()`, `toggle()`, and `remove()` methods that call `setState()` after each mutation. A read-only `recurringProvider` alias wraps the notifier for widgets that only need to watch.

---

## Dependency versions updated

| Package | Was | Now | Reason |
|---------|-----|-----|--------|
| `telephony` | `^0.2.0` | removed | Dart 3 incompatible, archived |
| `flutter_sms_inbox` | — | `^1.0.4` | Replacement (inbox reading) |
| `sms_advanced` | — | `^1.0.0` | Replacement (incoming SMS) |
| `firebase_core` | `^2.32.0` | `^3.8.0` | Firebase Flutter SDK v3 |
| `cloud_firestore` | `^4.17.5` | `^5.5.0` | Firebase Flutter SDK v3 |
| `firebase_auth` | `^4.20.0` | `^5.3.4` | Firebase Flutter SDK v3 |
| `flutter_local_notifications` | `^17.2.3` | `^18.0.1` | Android 14 channel fix |
| `flutter_riverpod` | `^2.5.1` | `^2.6.1` | Latest stable |
| `riverpod_annotation` | `^2.3.5` | removed | Not used — hand-written providers |
| `riverpod_generator` | `^2.4.3` | removed | Not used |
| SDK lower bound | `>=3.1.0` | `>=3.3.0` | Sealed class switch patterns |

---

## Files modified

| File | Changes |
|------|---------|
| `lib/main.dart` | Combined v1+v2 init, onboarding gate |
| `pubspec.yaml` | Package replacements + version bumps |
| `lib/core/database/local_database.dart` | Removed 2 unused imports, added SMS hash cache |
| `lib/core/models/goal_model.dart` | `.toInt()` on `.clamp()` |
| `lib/core/models/recurring_transaction.dart` | Safe `_addMonths()` helper |
| `lib/core/providers/profile_providers.dart` | Removed unused import, reactive `RecurringNotifier` |
| `lib/shared/theme/app_theme.dart` | `labelBehavior`, all `withOpacity` → `withValues` |
| `lib/shared/widgets/app_widgets.dart` | All `withOpacity` → `withValues` |
| `lib/features/dashboard/dashboard_screen.dart` | All `withOpacity` → `withValues` |
| `lib/features/transactions/add_transaction_sheet.dart` | `withOpacity`, null border |
| `lib/features/transactions/transactions_screen.dart` | All `withOpacity` → `withValues` |
| `lib/features/onboarding/onboarding_flow.dart` | All `withOpacity` → `withValues` |
| `lib/features/sms/sms_models.dart` | **New file** — shared SMS result types |
| `lib/features/sms/sms_parser_v2.dart` | Import fix, removed inline type redeclarations |
| `lib/features/sms/sms_confirm_sheet.dart` | Import fix, removed inline `PartialParseResult`, `withOpacity` |
