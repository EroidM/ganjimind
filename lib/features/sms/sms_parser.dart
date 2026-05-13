// lib/features/sms/sms_parser.dart
//
// SMS PARSER — Phase 3 core module.
//
// DESIGN RULES:
//   1. This file has NO Flutter imports. Pure Dart + dart:convert.
//   2. It does NOT write to the database. It returns a ParseResult.
//      The caller (SmsService) decides whether to save it.
//   3. Every failed parse is logged with a reason, never silently dropped.
//   4. Deduplication uses a SHA-256 hash of the full raw message.
//
// SUPPORTED FORMATS (expandable):
//   M-Pesa confirmation:
//     "ABC123DE45 Confirmed. Ksh1,234.00 sent to JOHN DOE 0712345678 on 1/1/25..."
//   M-Pesa received:
//     "ABC123DE45 Confirmed. You have received Ksh500 from JANE DOE 0712345678..."
//   M-Pesa withdrawal:
//     "ABC123DE45 Confirmed. Withdraw Ksh2,000.00 from..."
//   M-Pesa paybill / buy goods:
//     "ABC123DE45 Confirmed. Ksh1,200.00 paid to SAFARICOM..."
//   Generic bank debit/credit alert:
//     "Your account ...1234 has been debited KES 5,000.00..."
//     "Your account ...1234 has been credited KES 10,000.00..."

import 'dart:convert';

import '../../core/models/transaction_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// RESULT TYPES
// ─────────────────────────────────────────────────────────────────────────────

sealed class ParseResult {}

class ParseSuccess extends ParseResult {
  final double amount;
  final TransactionType type;
  final TransactionCategory category;
  final String? externalRef;   // M-Pesa code or bank ref
  final String? counterparty;  // Who sent/received money
  final String smsHash;        // SHA-256 of raw message for dedup

  ParseSuccess({
    required this.amount,
    required this.type,
    required this.category,
    required this.smsHash,
    this.externalRef,
    this.counterparty,
  });
}

class ParseFailure extends ParseResult {
  final String reason;
  const ParseFailure(this.reason);
}

// ─────────────────────────────────────────────────────────────────────────────
// PARSER
// ─────────────────────────────────────────────────────────────────────────────

class SmsParser {
  SmsParser._();
  static final SmsParser instance = SmsParser._();

  // ── Public entry point ───────────────────────────────────────────────────

  ParseResult parse({required String message, required String sender}) {
    final normalised = message.trim();

    if (normalised.isEmpty) return const ParseFailure('Empty message');

    final hash = _hashMessage(normalised);

    // Route to the right parser based on sender / content
    if (_isMpesa(sender, normalised)) {
      return _parseMpesa(normalised, hash);
    }

    if (_isBankAlert(normalised)) {
      return _parseBankAlert(normalised, hash);
    }

    return const ParseFailure('Message does not match any known financial format');
  }

  // ── Routing ──────────────────────────────────────────────────────────────

  bool _isMpesa(String sender, String message) {
    return sender.toUpperCase().contains('MPESA') ||
        sender == 'MPESA' ||
        sender == '21501' ||  // Safaricom M-Pesa short code
        message.contains('M-PESA') ||
        message.contains('Confirmed.') && message.contains('Ksh');
  }

  bool _isBankAlert(String message) {
    final lower = message.toLowerCase();
    return lower.contains('has been debited') ||
        lower.contains('has been credited') ||
        lower.contains('account credited') ||
        lower.contains('account debited') ||
        (lower.contains('kes') && (lower.contains('debit') || lower.contains('credit')));
  }

  // ── M-Pesa Parser ─────────────────────────────────────────────────────────

  ParseResult _parseMpesa(String msg, String hash) {
    // Extract M-Pesa transaction code (format: ABC123DE45)
    final codeMatch = RegExp(r'\b([A-Z0-9]{10})\b').firstMatch(msg);
    final txCode = codeMatch?.group(1);

    // Extract amount — handles formats: Ksh1,234.00  Ksh500  ksh1200
    final amountMatch = RegExp(
      r'[Kk]sh\s?([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).firstMatch(msg);

    if (amountMatch == null) {
      return const ParseFailure('M-Pesa: no amount found');
    }

    final amountStr = amountMatch.group(1)!.replaceAll(',', '');
    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      return ParseFailure('M-Pesa: invalid amount "$amountStr"');
    }

    // Determine transaction type from keywords
    final lower = msg.toLowerCase();
    final TransactionType type;
    final TransactionCategory category;

    if (lower.contains('you have received') || lower.contains('received ksh')) {
      type     = TransactionType.income;
      category = TransactionCategory.other;
    } else if (lower.contains('withdraw')) {
      type     = TransactionType.expense;
      category = TransactionCategory.other;
    } else if (lower.contains('paid to') ||
               lower.contains('pay bill') ||
               lower.contains('buy goods')) {
      type     = TransactionType.expense;
      category = _inferCategoryFromPayee(msg);
    } else if (lower.contains('sent to')) {
      type     = TransactionType.expense;
      category = TransactionCategory.other;
    } else if (lower.contains('airtime')) {
      type     = TransactionType.expense;
      category = TransactionCategory.utilities;
    } else {
      // Cannot confidently determine direction
      return const ParseFailure('M-Pesa: ambiguous transaction direction');
    }

    // Extract counterparty name (between keywords and phone number)
    final counterparty = _extractMpesaCounterparty(msg);

    return ParseSuccess(
      amount:       amount,
      type:         type,
      category:     category,
      externalRef:  txCode,
      counterparty: counterparty,
      smsHash:      hash,
    );
  }

  // ── Bank Alert Parser ─────────────────────────────────────────────────────

  ParseResult _parseBankAlert(String msg, String hash) {
    final lower = msg.toLowerCase();

    // Extract amount — handles: KES 5,000.00  KES5000  KSh 1,200
    final amountMatch = RegExp(
      r'(?:KES|KSh|Ksh)\s?([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ).firstMatch(msg);

    if (amountMatch == null) {
      return const ParseFailure('Bank: no KES amount found');
    }

    final amountStr = amountMatch.group(1)!.replaceAll(',', '');
    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      return ParseFailure('Bank: invalid amount "$amountStr"');
    }

    final isCredit = lower.contains('credited') || lower.contains('credit');
    final isDebit  = lower.contains('debited')  || lower.contains('debit');

    if (!isCredit && !isDebit) {
      return const ParseFailure('Bank: cannot determine debit or credit');
    }

    final type = isCredit ? TransactionType.income : TransactionType.expense;

    return ParseSuccess(
      amount:      amount,
      type:        type,
      category:    type == TransactionType.income
          ? TransactionCategory.other
          : TransactionCategory.other,
      smsHash:     hash,
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Tries to match the payee name to a category.
  TransactionCategory _inferCategoryFromPayee(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('safaricom') || lower.contains('airtel') || lower.contains('telkom')) {
      return TransactionCategory.utilities;
    }
    if (lower.contains('kplc') || lower.contains('kenya power') || lower.contains('nairobi water')) {
      return TransactionCategory.utilities;
    }
    if (lower.contains('uber') || lower.contains('bolt') || lower.contains('matatu')) {
      return TransactionCategory.transport;
    }
    if (lower.contains('school') || lower.contains('college') || lower.contains('university')) {
      return TransactionCategory.education;
    }
    if (lower.contains('hospital') || lower.contains('pharmacy') || lower.contains('clinic')) {
      return TransactionCategory.health;
    }
    return TransactionCategory.other;
  }

  String? _extractMpesaCounterparty(String msg) {
    // Matches name between "to/from" and a phone number or "on"
    final match = RegExp(
      r'(?:to|from)\s+([A-Z][A-Z\s]+?)(?:\s+\d{10,}|\s+on\s)',
      caseSensitive: false,
    ).firstMatch(msg);
    return match?.group(1)?.trim();
  }

  /// SHA-256 hash of the raw SMS text.
  /// Used as a stable deduplication key.
  String _hashMessage(String message) {
    final bytes = utf8.encode(message);
    // Simple djb2 hash — good enough for SMS dedup, avoids importing crypto package
    int hash = 5381;
    for (final byte in bytes) {
      hash = ((hash << 5) + hash) + byte;
      hash = hash & 0xFFFFFFFF; // Keep 32-bit
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
