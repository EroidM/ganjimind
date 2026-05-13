// lib/core/models/currency_config.dart
//
// CURRENCY CONFIG — rules for how amounts are stored and displayed.
//
// Design decisions:
//   - The transaction engine ALWAYS stores amounts in the base currency (KES by
//     default). This is the "baseAmount" rule.
//   - When a transaction is entered in a foreign currency (e.g. USD), the UI
//     accepts the foreign amount + exchange rate, converts to base, and stores
//     the base amount. The original currency and rate are metadata on the
//     TransactionModel (added in the model extension below).
//   - CurrencyConfig holds the list of supported currencies and their last-known
//     rates. Rates are updated manually or via an optional API call (Phase 5).
//   - There is no live rate fetching in the transaction engine. If a rate is
//     stale, the user is warned but the transaction still proceeds with the
//     stored rate. Accuracy > automation.
//
// MULTI-CURRENCY EXTENSION TO TransactionModel:
//   Add these two fields to TransactionModel (HiveField 9 and 10):
//     @HiveField(9)  final String?  originalCurrency;   // null = base currency
//     @HiveField(10) final double?  originalAmount;     // null = same as amount
//   The existing `amount` field always holds the BASE currency value.
//   These new fields hold the pre-conversion value for display.
//
// PREVENTION OF INCONSISTENCIES:
//   Rule 1: amount (base) is ALWAYS set before saving. Never null.
//   Rule 2: originalCurrency is only set if different from primaryCurrency.
//   Rule 3: Exchange rates are captured at transaction creation. They do not
//            update retroactively — the stored rate is the historical record.

import 'package:equatable/equatable.dart';
import 'package:hive_ce/hive.dart';

part 'currency_config.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CURRENCY ENTRY (individual currency record)
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 12)
class CurrencyEntry extends Equatable {
  @HiveField(0)
  final String code;          // ISO 4217: "KES", "USD", "EUR"

  @HiveField(1)
  final String symbol;        // "$", "€", "KSh"

  @HiveField(2)
  final String name;          // "US Dollar", "Kenyan Shilling"

  @HiveField(3)
  final double rateToBase;    // 1 unit of this currency = rateToBase base units
                              // e.g. if base is KES and USD rate is 129.5:
                              // 1 USD = 129.5 KES → rateToBase = 129.5

  @HiveField(4)
  final DateTime rateUpdatedAt;

  const CurrencyEntry({
    required this.code,
    required this.symbol,
    required this.name,
    required this.rateToBase,
    required this.rateUpdatedAt,
  }) : assert(rateToBase > 0, 'Exchange rate must be positive');

  /// Convert an amount IN THIS CURRENCY to base currency.
  double toBase(double foreignAmount) => foreignAmount * rateToBase;

  /// Convert a base currency amount TO THIS CURRENCY.
  double fromBase(double baseAmount) => baseAmount / rateToBase;

  /// True if the rate is older than 24 hours.
  bool get isStale =>
      DateTime.now().difference(rateUpdatedAt).inHours > 24;

  CurrencyEntry copyWith({double? rateToBase, DateTime? rateUpdatedAt}) {
    return CurrencyEntry(
      code:           code,
      symbol:         symbol,
      name:           name,
      rateToBase:     rateToBase     ?? this.rateToBase,
      rateUpdatedAt:  rateUpdatedAt  ?? this.rateUpdatedAt,
    );
  }

  @override
  List<Object?> get props => [code, symbol, name, rateToBase, rateUpdatedAt];
}

// ─────────────────────────────────────────────────────────────────────────────
// CURRENCY CONFIG (the full config stored by the user)
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 7)
class CurrencyConfig extends Equatable {
  @HiveField(0)
  final String baseCurrencyCode;   // User's primary currency — "KES"

  @HiveField(1)
  final List<CurrencyEntry> currencies; // All configured currencies

  const CurrencyConfig({
    this.baseCurrencyCode = 'KES',
    this.currencies = const [],
  });

  /// Lookup a currency by code. Returns null if not configured.
  CurrencyEntry? findByCode(String code) {
    try {
      return currencies.firstWhere((c) => c.code == code);
    } catch (_) {
      return null;
    }
  }

  /// The base currency entry itself (rate 1.0 to itself).
  CurrencyEntry get baseCurrency => CurrencyEntry(
    code:          baseCurrencyCode,
    symbol:        _symbolForCode(baseCurrencyCode),
    name:          _nameForCode(baseCurrencyCode),
    rateToBase:    1.0,
    rateUpdatedAt: DateTime.now(),
  );

  /// Convert [amount] in [fromCode] to base currency.
  /// Returns [amount] unchanged if [fromCode] == baseCurrencyCode.
  double convertToBase(double amount, String fromCode) {
    if (fromCode == baseCurrencyCode) return amount;
    final entry = findByCode(fromCode);
    if (entry == null) return amount; // Unknown currency — pass through, log separately
    return entry.toBase(amount);
  }

  CurrencyConfig copyWith({
    String? baseCurrencyCode,
    List<CurrencyEntry>? currencies,
  }) {
    return CurrencyConfig(
      baseCurrencyCode: baseCurrencyCode ?? this.baseCurrencyCode,
      currencies:       currencies       ?? this.currencies,
    );
  }

  @override
  List<Object?> get props => [baseCurrencyCode, currencies];

  // ── Static helpers ────────────────────────────────────────────────────────

  static String _symbolForCode(String code) => switch (code) {
    'KES' => 'KSh',
    'USD' => '\$',
    'EUR' => '€',
    'GBP' => '£',
    'UGX' => 'USh',
    'TZS' => 'TSh',
    _     => code,
  };

  static String _nameForCode(String code) => switch (code) {
    'KES' => 'Kenyan Shilling',
    'USD' => 'US Dollar',
    'EUR' => 'Euro',
    'GBP' => 'British Pound',
    'UGX' => 'Ugandan Shilling',
    'TZS' => 'Tanzanian Shilling',
    _     => code,
  };

  /// Preset currencies available during onboarding setup.
  static List<CurrencyEntry> get presets => [
    CurrencyEntry(code: 'USD', symbol: '\$',  name: 'US Dollar',           rateToBase: 129.5, rateUpdatedAt: DateTime.now()),
    CurrencyEntry(code: 'EUR', symbol: '€',   name: 'Euro',                rateToBase: 140.2, rateUpdatedAt: DateTime.now()),
    CurrencyEntry(code: 'GBP', symbol: '£',   name: 'British Pound',       rateToBase: 165.0, rateUpdatedAt: DateTime.now()),
    CurrencyEntry(code: 'UGX', symbol: 'USh', name: 'Ugandan Shilling',    rateToBase: 0.034, rateUpdatedAt: DateTime.now()),
    CurrencyEntry(code: 'TZS', symbol: 'TSh', name: 'Tanzanian Shilling',  rateToBase: 0.052, rateUpdatedAt: DateTime.now()),
  ];
}
