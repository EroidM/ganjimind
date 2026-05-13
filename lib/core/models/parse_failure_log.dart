// lib/core/models/parse_failure_log.dart
//
// When the SMS parser receives a message it cannot confidently parse,
// it logs the attempt here instead of silently discarding it.
// This data is visible in a developer/debug screen and helps improve
// the parser over time.

class ParseFailureLog {
  final String id;
  final String rawMessage;       // The original SMS text
  final String sender;           // SMS sender address
  final DateTime receivedAt;
  final String failureReason;    // Human-readable reason (e.g. "no amount found")

  const ParseFailureLog({
    required this.id,
    required this.rawMessage,
    required this.sender,
    required this.receivedAt,
    required this.failureReason,
  });

  @override
  String toString() => 'ParseFailure($sender @ $receivedAt: $failureReason)';
}
