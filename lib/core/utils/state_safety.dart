// lib/core/utils/state_safety.dart
//
// STATE SAFETY — prevents race conditions across all three input sources.
//
// PROBLEM STATEMENT:
//   Three systems can write transactions simultaneously:
//     1. Manual input (user taps FAB)
//     2. SMS parser (incoming message while user is editing)
//     3. AI suggestions (Phase 4)
//
//   Without coordination, two writes can interleave at the Hive level.
//   Hive is NOT thread-safe for concurrent writes to the same box.
//   Dart is single-threaded BUT async operations yield between awaits,
//   meaning two async write paths can interleave between their own awaits.
//
// SOLUTION:
//   SmsQueue: Serialises all SMS-originated writes through a single-item
//             async queue. SMS messages are processed one at a time.
//
//   EditLock: A simple boolean guard. While the user has a transaction open
//             in the edit form, SMS writes are held in the queue. They drain
//             immediately when the form closes.
//
//   AtomicTransactionOp: Wraps any write through TransactionRepository in a
//             mutex-style guard. Uses a Completer chain so concurrent callers
//             queue behind the in-progress write.
//
// CONFLICT RESOLUTION STRATEGY:
//   Last-writer-wins is NOT acceptable for financial data.
//   Instead:
//     - Manual edits ALWAYS win over SMS writes for the same transaction ID
//       (SMS cannot update an existing transaction — it only creates new ones)
//     - If an SMS arrives with a hash matching an existing transaction,
//       it is rejected by the existing smsHashExists() check
//     - AI suggestions are queued until confirmed — they never write directly
//
// USAGE:
//   SMS service: SmsQueue.instance.enqueue(() => repository.add(...))
//   Edit form:   EditLock.instance.acquire() on open, .release() on close
//   All writes:  AtomicTransactionOp.run(() => repository.add/update/delete)

import 'dart:async';
import 'package:logger/logger.dart';

// ─────────────────────────────────────────────────────────────────────────────
// EDIT LOCK
// ─────────────────────────────────────────────────────────────────────────────

/// A simple advisory lock held while the user has a transaction edit form open.
/// SMS writes check this before processing; if locked they park in SmsQueue.
class EditLock {
  EditLock._();
  static final EditLock instance = EditLock._();

  bool _locked = false;
  bool get isLocked => _locked;

  /// Call when the add/edit form opens.
  void acquire() {
    _locked = true;
  }

  /// Call when the form closes (success OR cancel).
  void release() {
    _locked = false;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SMS QUEUE
// ─────────────────────────────────────────────────────────────────────────────

/// Serialises all SMS-originated write operations.
///
/// Why a queue and not a mutex?
///   A mutex blocks the current isolate. Dart has no blocking primitives.
///   A queue processes items one at a time by chaining Futures — the next
///   item starts only when the previous one completes.
///
/// Why hold during EditLock?
///   The user should never see a transaction appear mid-edit that shifts their
///   balance display. The queue holds SMS writes until the form closes.
///   The hold duration is bounded by the user's form interaction — typically
///   seconds. There is no risk of the queue growing unbounded.
class SmsQueue {
  SmsQueue._();
  static final SmsQueue instance = SmsQueue._();

  final Logger _log = Logger(printer: PrettyPrinter(methodCount: 0));
  Future<void> _chain = Future.value(); // The current tail of the queue

  /// Enqueues a write operation. Returns a Future that resolves when
  /// the operation has completed (not when it's been enqueued).
  Future<T> enqueue<T>(Future<T> Function() operation) {
    // Append to the chain: wait for previous to complete, then run this one.
    final completer = Completer<T>();

    _chain = _chain.then((_) async {
      // If user has a form open, wait until it closes before processing
      while (EditLock.instance.isLocked) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      try {
        final result = await operation();
        completer.complete(result);
      } catch (e, stack) {
        _log.e('SmsQueue operation failed', error: e, stackTrace: stack);
        completer.completeError(e, stack);
      }
    });

    return completer.future;
  }

  /// Current queue depth (approximate — for debug/monitoring only).
  /// Not precise because items complete asynchronously.
  int _depth = 0;
  int get depth => _depth;
}

// ─────────────────────────────────────────────────────────────────────────────
// ATOMIC TRANSACTION OP
// ─────────────────────────────────────────────────────────────────────────────

/// Ensures that any single write to the transaction engine completes before
/// another can start. This is the innermost guard — applied at the repository
/// call site, not at the feature level.
///
/// Implementation: a simple Future chain (same pattern as SmsQueue).
/// All three input sources funnel through this before touching Hive.
class AtomicTransactionOp {
  AtomicTransactionOp._();
  static final AtomicTransactionOp instance = AtomicTransactionOp._();

  Future<void> _tail = Future.value();

  /// Run [operation] atomically. Waits for any in-progress operation
  /// to finish first, then runs exclusively.
  Future<T> run<T>(Future<T> Function() operation) {
    final completer = Completer<T>();

    _tail = _tail.then((_) async {
      try {
        final result = await operation();
        completer.complete(result);
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });

    return completer.future;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// INTEGRATION GUIDE (comments only — no executable code below)
// ─────────────────────────────────────────────────────────────────────────────

// ── In add_transaction_sheet.dart ─────────────────────────────────────────
//
// @override
// void initState() {
//   super.initState();
//   EditLock.instance.acquire();   // lock when form opens
// }
//
// @override
// void dispose() {
//   EditLock.instance.release();   // unlock when form closes (any outcome)
//   super.dispose();
// }

// ── In TransactionRepository.add() ────────────────────────────────────────
//
// Wrap the existing implementation:
//
// Future<RepositoryResult<TransactionModel>> add({...}) {
//   return AtomicTransactionOp.instance.run(() async {
//     // ... existing validation and _db.addTransaction() call ...
//   });
// }
//
// Same for update() and delete().

// ── In SmsService (Phase 3) ───────────────────────────────────────────────
//
// void _onSmsReceived(SmsMessage msg) {
//   SmsQueue.instance.enqueue(() async {
//     final result = SmsParser.instance.parse(
//       message: msg.body ?? '',
//       sender:  msg.address ?? '',
//     );
//     if (result is ParseSuccess) {
//       await _repository.add(
//         amount:  result.amount,
//         type:    result.type,
//         source:  TransactionSource.sms,
//         smsHash: result.smsHash,
//         ...
//       );
//     }
//   });
// }

// ── For AI (Phase 4) ──────────────────────────────────────────────────────
//
// AI NEVER calls repository directly.
// It returns a SuggestedTransaction object.
// The user sees a confirmation sheet (SmsConfirmSheet pattern).
// Only after tapping "Save" does the UI call the notifier.
// No lock or queue needed — user confirmation IS the serialisation.
