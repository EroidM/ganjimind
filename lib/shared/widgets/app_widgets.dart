// lib/shared/widgets/app_widgets.dart
//
// SHARED WIDGET LIBRARY.
//
// Rules:
//   - All colors come from AppColors, never hardcoded
//   - All spacing from AppSpacing
//   - All text styles from AppTextStyles
//   - No business logic — pure presentation

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import '../../core/models/transaction_model.dart';
import '../../core/utils/formatters.dart';

// ─────────────────────────────────────────────────────────────────────────────
// APP CARD
// ─────────────────────────────────────────────────────────────────────────────

/// Base card used everywhere. All visual cards in the app should use this.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding ?? const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: color ?? AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border, width: 0.5),
        ),
        child: child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AMOUNT DISPLAY
// ─────────────────────────────────────────────────────────────────────────────

/// Displays a monetary amount with the correct color and sign.
class AmountDisplay extends StatelessWidget {
  const AmountDisplay({
    super.key,
    required this.amount,
    required this.type,
    this.style,
    this.showSign = true,
  });

  final double amount;
  final TransactionType type;
  final TextStyle? style;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    final isIncome = type == TransactionType.income;
    final color    = isIncome ? AppColors.income : AppColors.expense;
    final text     = showSign
        ? Formatters.signedCurrency(amount, isIncome: isIncome)
        : Formatters.currency(amount);

    return Text(
      text,
      style: (style ?? AppTextStyles.amountSmall).copyWith(color: color),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CATEGORY CHIP
// ─────────────────────────────────────────────────────────────────────────────

class CategoryChip extends StatelessWidget {
  const CategoryChip({super.key, required this.category});

  final TransactionCategory category;

  static const _icons = <TransactionCategory, IconData>{
    TransactionCategory.food:          Icons.restaurant_rounded,
    TransactionCategory.transport:     Icons.directions_car_rounded,
    TransactionCategory.utilities:     Icons.flash_on_rounded,
    TransactionCategory.entertainment: Icons.sports_esports_rounded,
    TransactionCategory.health:        Icons.favorite_rounded,
    TransactionCategory.education:     Icons.school_rounded,
    TransactionCategory.shopping:      Icons.shopping_bag_rounded,
    TransactionCategory.savings:       Icons.savings_rounded,
    TransactionCategory.salary:        Icons.work_rounded,
    TransactionCategory.business:      Icons.business_center_rounded,
    TransactionCategory.rent:          Icons.home_rounded,
    TransactionCategory.other:         Icons.more_horiz_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icons[category] ?? Icons.more_horiz, size: 12, color: AppColors.brandLight),
          const SizedBox(width: 4),
          Text(category.name, style: AppTextStyles.label.copyWith(fontSize: 11)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SOURCE BADGE
// ─────────────────────────────────────────────────────────────────────────────

class SourceBadge extends StatelessWidget {
  const SourceBadge({super.key, required this.source});

  final TransactionSource source;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (source) {
      TransactionSource.manual => ('Manual', AppColors.textMuted),
      TransactionSource.sms    => ('SMS',    AppColors.brandLight),
      TransactionSource.ai     => ('AI',     const Color(0xFF7B61FF)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
      ),
      child: Text(label, style: AppTextStyles.label.copyWith(color: color, fontSize: 10)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TRANSACTION LIST TILE
// ─────────────────────────────────────────────────────────────────────────────

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    this.onTap,
    this.onDelete,
  });

  final TransactionModel transaction;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final color    = isIncome ? AppColors.income : AppColors.expense;
    final bgColor  = isIncome ? AppColors.incomeLight : AppColors.expenseLight;

    return Dismissible(
      key: Key(transaction.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.expense.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.expense, size: 20),
      ),
      confirmDismiss: (_) async {
        if (onDelete == null) return false;
        onDelete!();
        return false; // We handle deletion ourselves via the notifier
      },
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border, width: 0.5),
          ),
          child: Row(
            children: [
              // Icon bubble
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bgColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              // Text column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CategoryChip(category: transaction.category),
                        const SizedBox(width: 6),
                        SourceBadge(source: transaction.source),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      transaction.notes ?? transaction.categoryLabel,
                      style: AppTextStyles.body.copyWith(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      Formatters.relativeDate(transaction.timestamp) +
                          ' · ' + Formatters.time(transaction.timestamp),
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              // Amount
              AmountDisplay(
                amount: transaction.amount,
                type:   transaction.type,
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.05, end: 0);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SECTION HEADER
// ─────────────────────────────────────────────────────────────────────────────

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: AppTextStyles.titleMedium.copyWith(color: AppColors.textSecondary)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LOADING INDICATOR
// ─────────────────────────────────────────────────────────────────────────────

class AppLoader extends StatelessWidget {
  const AppLoader({super.key, this.size = 24});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: const AlwaysStoppedAnimation(AppColors.brand),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// EMPTY STATE
// ─────────────────────────────────────────────────────────────────────────────

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: AppColors.textMuted),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: AppTextStyles.titleLarge.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle, style: AppTextStyles.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
