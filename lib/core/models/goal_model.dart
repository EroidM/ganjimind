// lib/core/models/goal_model.dart
//
// GOAL MODEL — financial target with automatic progress computation.
//
// Design decisions:
//   - currentAmount is NOT stored. It is always computed from the transaction
//     list filtered by linkedCategory (optional) or by manual top-ups.
//     Storing it would create two sources of truth.
//   - Two goal types are supported:
//       savings: "save KES 50,000 by December" — measured by income surplus
//       spending: "spend less than KES 5,000 on food this month" — a budget cap
//   - deadline is nullable. Goals without deadlines are aspirational/open-ended.
//   - isArchived replaces deletion. Archived goals are hidden from the active
//     list but preserved for history.
//
// INTEGRATION:
//   goalProvider derives progress by reading transactionProvider.
//   No separate counter is stored. The goal model is just the definition.

import 'package:equatable/equatable.dart';
import 'package:hive_ce/hive.dart';

part 'goal_model.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ENUMS
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 11)
enum GoalType {
  @HiveField(0) savings,   // accumulate toward a target
  @HiveField(1) spending,  // keep spending below a cap
}

// ─────────────────────────────────────────────────────────────────────────────
// MODEL
// ─────────────────────────────────────────────────────────────────────────────

@HiveType(typeId: 6)
class GoalModel extends Equatable {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String title;           // e.g. "Emergency fund", "Limit food spend"

  @HiveField(2)
  final double targetAmount;    // The goal value — always > 0

  @HiveField(3)
  final GoalType type;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  final DateTime? deadline;     // Null = no deadline

  @HiveField(6)
  final String? linkedCategory; // Category name string — matches TransactionCategory.name
                                // Null = goal spans all categories

  @HiveField(7)
  final bool isArchived;

  @HiveField(8)
  final String? iconEmoji;      // Optional visual: "🏠", "🚗", "📚" — display only

  const GoalModel({
    required this.id,
    required this.title,
    required this.targetAmount,
    required this.type,
    required this.createdAt,
    this.deadline,
    this.linkedCategory,
    this.isArchived = false,
    this.iconEmoji,
  }) : assert(targetAmount > 0, 'Target must be greater than zero');

  // ── Derived helpers ───────────────────────────────────────────────────────

  /// Progress ratio 0.0..1.0, clamped. Never exceeds 1.0.
  /// [current] is supplied by the provider — computed from transactions.
  double progressRatio(double current) =>
      (current / targetAmount).clamp(0.0, 1.0);

  bool isComplete(double current) => current >= targetAmount;

  /// Days remaining until deadline. Null if no deadline.
  int? get daysRemaining {
    if (deadline == null) return null;
    return deadline!.difference(DateTime.now()).inDays.clamp(0, 99999).toInt(); // [BUG-11]
  }

  bool get isOverdue =>
      deadline != null && DateTime.now().isAfter(deadline!);

  GoalModel copyWith({
    String? title,
    double? targetAmount,
    GoalType? type,
    DateTime? deadline,
    String? linkedCategory,
    bool? isArchived,
    String? iconEmoji,
  }) {
    return GoalModel(
      id:              id,
      title:           title           ?? this.title,
      targetAmount:    targetAmount    ?? this.targetAmount,
      type:            type            ?? this.type,
      createdAt:       createdAt,
      deadline:        deadline        ?? this.deadline,
      linkedCategory:  linkedCategory  ?? this.linkedCategory,
      isArchived:      isArchived      ?? this.isArchived,
      iconEmoji:       iconEmoji       ?? this.iconEmoji,
    );
  }

  @override
  List<Object?> get props => [
    id, title, targetAmount, type, createdAt,
    deadline, linkedCategory, isArchived, iconEmoji,
  ];
}
