// lib/features/sms/sms_models.dart
//
// [BUG-1] Shared SMS result types extracted here to break the circular
// dependency between sms_parser_v2.dart and sms_confirm_sheet.dart.
//
// Import chain before fix (circular):
//   sms_parser_v2 → sms_confirm_sheet → sms_parser (v1)
//
// Import chain after fix (clean):
//   sms_parser_v2    → sms_models  (no UI, no Flutter)
//   sms_confirm_sheet → sms_models (no parser logic)

import '../../core/models/transaction_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PARSE RESULT HIERARCHY
// ─────────────────────────────────────────────────────────────────────────────

sealed class ParseResult {}

/// Both amount AND direction extracted confidently. Safe to save without UI.
class ParseSuccess extends ParseResult {
  final double amount;
  final TransactionType type;
  final TransactionCategory category;
  final String? externalRef;
  final String? counterparty;
  final String? balanceAfter;
  final String smsHash;

  ParseSuccess({
    required this.amount,
    required this.type,
    required this.category,
    required this.smsHash,
    this.externalRef,
    this.counterparty,
    this.balanceAfter,
  });
}

/// Amount found but direction is ambiguous. Must show SmsConfirmSheet first.
class ParsePartial extends ParseResult {
  final PartialParseResult data;
  const ParsePartial(this.data);
}

/// Nothing usable found. Log the reason. Show no UI to the user.
class ParseFailure extends ParseResult {
  final String reason;
  const ParseFailure(this.reason);
}

// ─────────────────────────────────────────────────────────────────────────────
// PARTIAL PARSE RESULT
// ─────────────────────────────────────────────────────────────────────────────

/// What the parser extracted when it could not determine direction.
/// Passed to SmsConfirmSheet so the user can complete the missing fields.
class PartialParseResult {
  final double amount;
  final String smsHash;
  final String? externalRef;
  final String? counterparty;
  final String rawMessage;

  const PartialParseResult({
    required this.amount,
    required this.smsHash,
    required this.rawMessage,
    this.externalRef,
    this.counterparty,
  });
}
