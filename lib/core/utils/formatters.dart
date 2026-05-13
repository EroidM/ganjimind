// lib/core/utils/formatters.dart
//
// All number and date formatting lives here.
// Import this wherever you display money or dates — never format inline.

import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  // ── Currency ──────────────────────────────────────────────────────────────

  static final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'en_KE',
    symbol: 'KES ',
    decimalDigits: 2,
  );

  static final NumberFormat _compactFormat = NumberFormat.compactCurrency(
    locale: 'en_KE',
    symbol: 'KES ',
    decimalDigits: 1,
  );

  /// Full currency: "KES 12,450.00"
  static String currency(double amount) => _currencyFormat.format(amount);

  /// Compact currency for small spaces: "KES 12.5K"
  static String currencyCompact(double amount) =>
      amount >= 1000 ? _compactFormat.format(amount) : currency(amount);

  /// Signed amount string: "+KES 500.00" or "-KES 200.00"
  static String signedCurrency(double amount, {required bool isIncome}) {
    final prefix = isIncome ? '+' : '-';
    return '$prefix${currency(amount.abs())}';
  }

  // ── Dates ─────────────────────────────────────────────────────────────────

  static final DateFormat _dateFormat     = DateFormat('d MMM yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('d MMM yyyy, h:mm a');
  static final DateFormat _timeFormat     = DateFormat('h:mm a');
  static final DateFormat _monthYear      = DateFormat('MMMM yyyy');
  static final DateFormat _dayMonth       = DateFormat('d MMM');

  static String date(DateTime dt)     => _dateFormat.format(dt);
  static String dateTime(DateTime dt) => _dateTimeFormat.format(dt);
  static String time(DateTime dt)     => _timeFormat.format(dt);
  static String monthYear(DateTime dt)=> _monthYear.format(dt);
  static String dayMonth(DateTime dt) => _dayMonth.format(dt);

  /// Smart relative label: "Today", "Yesterday", or "14 Jan"
  static String relativeDate(DateTime dt) {
    final now   = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day   = DateTime(dt.year, dt.month, dt.day);

    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return dayMonth(dt);
  }
}
