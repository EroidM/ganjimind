// lib/core/models/transaction_model_v2_extension.dart
//
// TRANSACTION MODEL CURRENCY EXTENSION
//
// This file documents the TWO NEW FIELDS to add to the existing
// TransactionModel class. They are appended as HiveField(9) and HiveField(10).
//
// WHY APPENDING IS SAFE:
//   Hive serialises fields by their field number, not by position.
//   Adding new fields at higher numbers is backwards compatible — existing
//   stored records simply have null for the new fields (handled by the ?? null
//   default in the adapter read() function).
//   NEVER re-number existing fields. NEVER change existing typeIds.
//
// ─────────────────────────────────────────────────────────────────────────────
// PATCH INSTRUCTIONS FOR transaction_model.dart
// ─────────────────────────────────────────────────────────────────────────────
//
// 1. Add these two fields inside the TransactionModel class body,
//    after @HiveField(8) final String? externalRef:
//
//     @HiveField(9)
//     final String? originalCurrency;
//     // ISO code of the currency the user entered the amount in.
//     // Null means the transaction was entered directly in base currency.
//     // e.g. "USD" if the user typed "50 USD" and it was converted to KES.
//
//     @HiveField(10)
//     final double? originalAmount;
//     // The amount as originally entered in [originalCurrency].
//     // Null if originalCurrency is null.
//     // The `amount` field always holds the BASE currency value regardless.
//
// 2. Add them to the constructor (all nullable, default null):
//     this.originalCurrency,
//     this.originalAmount,
//
// 3. Add them to copyWith():
//     String? originalCurrency,
//     double? originalAmount,
//     ...
//     originalCurrency: originalCurrency ?? this.originalCurrency,
//     originalAmount:   originalAmount   ?? this.originalAmount,
//
// 4. Add them to the Equatable props list:
//     ...existing props..., originalCurrency, originalAmount,
//
// 5. Update transaction_model.g.dart adapter:
//    In write(): add two more writeByte/write pairs after field 8
//      ..writeByte(9)..write(obj.originalCurrency)
//      ..writeByte(10)..write(obj.originalAmount)
//    Update the writeByte count from 9 to 11.
//    In read(): add to the field map read:
//      originalCurrency: f[9]  as String?,
//      originalAmount:   f[10] as double?,
//
// ─────────────────────────────────────────────────────────────────────────────
// DISPLAY CURRENCY RULES (applied in UI layer only, never in engine)
// ─────────────────────────────────────────────────────────────────────────────
//
// When rendering a transaction amount:
//   if (tx.originalCurrency != null && tx.originalAmount != null) {
//     // Show original: "$ 50.00  (KES 6,475.00)"
//     // Primary display = originalCurrency + originalAmount
//     // Secondary display = baseCurrency + amount (smaller, muted)
//   } else {
//     // Show base only: "KES 6,475.00"
//   }
//
// This is a UI concern. The engine always computes balance using `amount`
// (base currency). The display layer reads originalCurrency/originalAmount
// for visual context only.
//
// ─────────────────────────────────────────────────────────────────────────────
// CONVERSION FLOW (in add_transaction_sheet.dart)
// ─────────────────────────────────────────────────────────────────────────────
//
// Step 1: User selects currency (defaults to primaryCurrency)
// Step 2: User enters amount in that currency
// Step 3: If currency != primaryCurrency:
//           rate = currencyConfig.findByCode(selectedCurrency)?.rateToBase
//           if (rate == null) → show error "Currency not configured"
//           if (entry.isStale) → show warning "Rate may be outdated"
//           baseAmount = selectedAmount * rate
//         else:
//           baseAmount = selectedAmount
// Step 4: Call repository.add(
//           amount: baseAmount,                   ← always base
//           originalCurrency: selectedCurrency,   ← only if foreign
//           originalAmount: selectedAmount,        ← only if foreign
//         )
//
// The validation in TransactionRepository.add() only checks `amount` > 0.
// It does not validate originalAmount. The UI is responsible for ensuring
// originalAmount > 0 before calling the repository.

// This file is documentation only — no executable code.
// Apply the patches above to transaction_model.dart and transaction_model.g.dart.
