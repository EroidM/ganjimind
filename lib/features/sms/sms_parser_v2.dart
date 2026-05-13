// lib/features/sms/sms_parser_v2.dart
//
// SMS PARSER v2 — HARDENED.
//
// This replaces the v1 parser (sms_parser.dart).
// Changes from v1:
//   1. Adds PartialParseResult — when amount is found but type is ambiguous
//   2. More precise regex patterns with named capture groups
//   3. Confidence scoring — type must score > threshold or it's partial
//   4. Handles additional M-Pesa message variants (reversal, airtime, fuliza)
//   5. Balance extraction (stored as notes metadata, never affects balance calc)
//
// PARSE DECISION TREE:
//
//   incoming SMS
//        │
//        ├── isMpesa? ──▶ parseMpesa()
//        │                    │
//        │                    ├── amount found + type confident ──▶ ParseSuccess
//        │                    ├── amount found + type ambiguous ──▶ PartialParseResult
//        │                    └── amount not found ──────────────▶ ParseFailure
//        │
//        ├── isBankAlert? ──▶ parseBankAlert()
//        │                    │
//        │                    ├── amount + credit/debit clear ───▶ ParseSuccess
//        │                    └── amount found, no debit/credit ─▶ PartialParseResult
//        │
//        └── no match ──────────────────────────────────────────▶ ParseFailure
//
// REGEX DESIGN NOTES:
//   All patterns are compiled once at class init (static final).
//   Each pattern uses non-capturing groups (?:...) except for the named
//   capture that extracts the value — keeps match objects clean.
//
//   Amount pattern design:
//     M-Pesa uses "Ksh" prefix. Banks use "KES" or "KSh".
//     Both may have comma separators: 1,234.50
//     Both may omit decimals: 500
//     Negative amounts do not exist in M-Pesa SMS — positive always.
//     Maximum realistic single transaction: 999,999.99
//     Pattern: [KkKK][Ee][Ss][Hh]?\s*([\d,]{1,10}(?:\.\d{1,2})?)
//
//   Transaction code pattern:
//     M-Pesa codes are exactly 10 uppercase alphanumeric characters.
//     They always appear at the START of the message.
//     Pattern: ^([A-Z0-9]{10})\b
//
//   Counterparty name pattern:
//     Names in M-Pesa are UPPERCASE, 2-40 chars, may contain spaces.
//     They appear after "to " or "from " and before a phone number or "on ".
//     Pattern: (?:to|from)\s+([A-Z][A-Z\s]{1,38}?)(?=\s+\d{9,}|\s+on\s)

import '../../core/models/transaction_model.dart';
import 'sms_models.dart'; // [BUG-1] was: sms_confirm_sheet.dart (circular)

// ─────────────────────────────────────────────────────────────────────────────
class SmsParserV2 {
  SmsParserV2._();
  static final SmsParserV2 instance = SmsParserV2._();

  // ── Compiled regex patterns ───────────────────────────────────────────────

  // M-Pesa transaction code: 10 uppercase alphanumeric chars at start
  static final _mpesaCode = RegExp(r'^([A-Z0-9]{10})\b');

  // Amount in M-Pesa format: Ksh1,234.00  ksh500  KSh 2,000
  static final _mpesaAmount = RegExp(
    r'[Kk][Ss][Hh]\s*([\d,]{1,10}(?:\.\d{1,2})?)',
  );

  // Amount in bank format: KES 1,234.00  KES1234  Kes 500.00
  static final _bankAmount = RegExp(
    r'[Kk][Ee][Ss]\s*([\d,]{1,10}(?:\.\d{1,2})?)',
  );

  // Balance after transaction: "New M-PESA balance is Ksh12,345.67"
  static final _mpesaBalance = RegExp(
    r'[Nn]ew\s+M-?PESA\s+balance\s+is\s+[Kk][Ss][Hh]\s*([\d,]+(?:\.\d{1,2})?)',
  );

  // Counterparty: name between "to"/"from" and phone number or "on"
  static final _counterparty = RegExp(
    r'(?:to|from)\s+([A-Z][A-Z\s]{1,38}?)(?=\s+\d{9,}|\s+on\s)',
    caseSensitive: false,
  );

  // Bank account last 4 digits
  static final _bankAccountTail = RegExp(r'[Aa]ccount\s+[.*x]*(\d{4})');

  // ── Public entry point ────────────────────────────────────────────────────

  ParseResult parse({required String message, required String sender}) {
    final msg = message.trim();
    if (msg.isEmpty) return const ParseFailure('Empty message');

    final hash = _hashMessage(msg);

    if (_isMpesa(sender, msg))   return _parseMpesa(msg, hash);
    if (_isBankAlert(sender, msg)) return _parseBankAlert(msg, hash);

    return const ParseFailure('No matching financial format');
  }

  // ── Format detection ──────────────────────────────────────────────────────

  bool _isMpesa(String sender, String msg) {
    return sender == 'MPESA' ||
        sender == '21501' ||
        sender.toUpperCase().contains('MPESA') ||
        (msg.contains('Confirmed.') && _mpesaAmount.hasMatch(msg));
  }

  bool _isBankAlert(String sender, String msg) {
    final lower = msg.toLowerCase();
    return lower.contains('has been debited') ||
        lower.contains('has been credited') ||
        lower.contains('account debited') ||
        lower.contains('account credited') ||
        (_bankAmount.hasMatch(msg) &&
            (lower.contains('debit') || lower.contains('credit')));
  }

  // ── M-Pesa parsing ────────────────────────────────────────────────────────

  ParseResult _parseMpesa(String msg, String hash) {
    // Step 1: Extract transaction code
    final txCode = _mpesaCode.firstMatch(msg)?.group(1);

    // Step 2: Extract amount — REQUIRED
    final amountMatch = _mpesaAmount.firstMatch(msg);
    if (amountMatch == null) {
      return const ParseFailure('M-Pesa: no amount found');
    }
    final amountStr = amountMatch.group(1)!.replaceAll(',', '');
    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      return ParseFailure('M-Pesa: unparseable amount "$amountStr"');
    }

    // Step 3: Extract balance after (optional metadata)
    final balanceMatch = _mpesaBalance.firstMatch(msg);
    final balanceAfter = balanceMatch != null
        ? balanceMatch.group(1)?.replaceAll(',', '')
        : null;

    // Step 4: Extract counterparty (optional)
    final counterparty = _counterparty.firstMatch(msg)?.group(1)?.trim();

    // Step 5: Determine transaction type via confidence scoring
    final lower = msg.toLowerCase();
    final (type, category, confident) = _classifyMpesa(lower);

    if (!confident) {
      // Amount found but direction unclear — request user confirmation
      return ParsePartial(PartialParseResult(
        amount:       amount,
        smsHash:      hash,
        externalRef:  txCode,
        counterparty: counterparty,
        rawMessage:   msg,
      ));
    }

    return ParseSuccess(
      amount:       amount,
      type:         type,
      category:     category,
      externalRef:  txCode,
      counterparty: counterparty,
      balanceAfter: balanceAfter,
      smsHash:      hash,
    );
  }

  /// Classifies M-Pesa messages by scanning for high-confidence keywords.
  ///
  /// Returns (type, category, isConfident).
  /// isConfident = false means the caller should show a confirmation dialog.
  ///
  /// KEYWORD HIERARCHY (highest priority first):
  ///   "you have received"     → income, confident
  ///   "received ksh"          → income, confident
  ///   "withdraw"              → expense, confident
  ///   "paid to"               → expense, confident
  ///   "pay bill"              → expense, confident
  ///   "buy goods"             → expense, confident
  ///   "sent to"               → expense, confident
  ///   "reversed"              → skip (reversal, log separately)
  ///   "airtime"               → expense, confident
  ///   "fuliza"                → expense (M-Pesa overdraft), confident
  ///   "confirmed. ksh"        → ambiguous without direction keyword → NOT confident
  (TransactionType, TransactionCategory, bool) _classifyMpesa(String lower) {
    // Income signals
    if (lower.contains('you have received') ||
        lower.contains('received ksh') ||
        lower.contains('received ksh')) {
      return (TransactionType.income, TransactionCategory.other, true);
    }

    // Skip reversals — they net to zero, creating a transaction would be wrong
    if (lower.contains('has been reversed')) {
      return (TransactionType.expense, TransactionCategory.other, false);
    }

    // Withdrawal
    if (lower.contains('withdraw')) {
      return (TransactionType.expense, TransactionCategory.other, true);
    }

    // Paybill / Buy goods / Sent — expense
    if (lower.contains('paid to') || lower.contains('pay bill')) {
      return (TransactionType.expense, _inferCategory(lower), true);
    }
    if (lower.contains('buy goods')) {
      return (TransactionType.expense, TransactionCategory.shopping, true);
    }
    if (lower.contains('sent to')) {
      return (TransactionType.expense, TransactionCategory.other, true);
    }

    // Airtime
    if (lower.contains('airtime')) {
      return (TransactionType.expense, TransactionCategory.utilities, true);
    }

    // Fuliza (M-Pesa overdraft repayment or advance)
    if (lower.contains('fuliza')) {
      return (TransactionType.expense, TransactionCategory.other, true);
    }

    // Cannot confidently determine direction
    return (TransactionType.expense, TransactionCategory.other, false);
  }

  // ── Bank alert parsing ────────────────────────────────────────────────────

  ParseResult _parseBankAlert(String msg, String hash) {
    final lower = msg.toLowerCase();

    final amountMatch = _bankAmount.firstMatch(msg);
    if (amountMatch == null) {
      return const ParseFailure('Bank: no KES amount found');
    }
    final amountStr = amountMatch.group(1)!.replaceAll(',', '');
    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      return ParseFailure('Bank: invalid amount "$amountStr"');
    }

    final accountTail = _bankAccountTail.firstMatch(msg)?.group(1);
    final isCredit = lower.contains('credited') || lower.contains('credit');
    final isDebit  = lower.contains('debited')  || lower.contains('debit');

    if (!isCredit && !isDebit) {
      // Amount found but no clear direction
      return ParsePartial(PartialParseResult(
        amount:      amount,
        smsHash:     hash,
        rawMessage:  msg,
        externalRef: accountTail != null ? 'Acct ...${accountTail}' : null,
      ));
    }

    final type = isCredit ? TransactionType.income : TransactionType.expense;

    return ParseSuccess(
      amount:      amount,
      type:        type,
      category:    TransactionCategory.other,
      smsHash:     hash,
      externalRef: accountTail != null ? 'Acct ...${accountTail}' : null,
    );
  }

  // ── Category inference from payee name ───────────────────────────────────

  TransactionCategory _inferCategory(String lower) {
    if (lower.contains('kplc') || lower.contains('kenya power') ||
        lower.contains('nairobi water') || lower.contains('safaricom') ||
        lower.contains('airtel') || lower.contains('telkom')) {
      return TransactionCategory.utilities;
    }
    if (lower.contains('uber') || lower.contains('bolt') ||
        lower.contains('matatu') || lower.contains('ntsa') ||
        lower.contains('kenya railways')) {
      return TransactionCategory.transport;
    }
    if (lower.contains('school') || lower.contains('college') ||
        lower.contains('university') || lower.contains('knec')) {
      return TransactionCategory.education;
    }
    if (lower.contains('hospital') || lower.contains('pharmacy') ||
        lower.contains('clinic') || lower.contains('nhif')) {
      return TransactionCategory.health;
    }
    if (lower.contains('supermarket') || lower.contains('naivas') ||
        lower.contains('quickmart') || lower.contains('carrefour') ||
        lower.contains('cleanshelf')) {
      return TransactionCategory.shopping;
    }
    if (lower.contains('netflix') || lower.contains('showmax') ||
        lower.contains('dstv') || lower.contains('youtube')) {
      return TransactionCategory.entertainment;
    }
    return TransactionCategory.other;
  }

  // ── Hash (same algorithm as v1 for compatibility) ─────────────────────────

  String _hashMessage(String message) {
    final bytes = message.codeUnits;
    int hash = 5381;
    for (final byte in bytes) {
      hash = ((hash << 5) + hash) + byte;
      hash = hash & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
