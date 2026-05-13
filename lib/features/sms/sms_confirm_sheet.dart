// lib/features/sms/sms_confirm_sheet.dart
//
// SMS CONFIRM SHEET — shown when the parser produces a partial result.
//
// RULE (from spec): No transaction is created unless BOTH amount AND type
// are confidently extracted, OR the user confirms via this sheet.
//
// THREE SCENARIOS:
//   1. Full parse (amount + type confident) → silent save, no sheet shown
//   2. Partial parse (amount confident, type ambiguous) → sheet shown,
//      user selects income/expense and confirms
//   3. Parse failure (no amount found) → logged, nothing shown to user
//      (silently discarded with a failure log entry)
//
// This sheet is triggered by SmsService, NOT by the UI layer.
// It is shown as a persistent notification-style bottom sheet that the user
// can interact with on their own time — it does not block the app.
//
// INTEGRATION:
//   SmsService calls SmsConfirmSheet.show(context, partialResult)
//   On confirm: calls TransactionNotifier.addTransaction(...)
//   On dismiss: logs to ParseFailureLog, no transaction created

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/transaction_model.dart';
import '../../core/providers/transaction_providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../core/utils/formatters.dart';
import 'sms_models.dart'; // [BUG-4] was: sms_parser.dart (unused v1 import)

// ─────────────────────────────────────────────────────────────────────────────
// PARTIAL PARSE RESULT
// ─────────────────────────────────────────────────────────────────────────────

/// Returned by SmsParser when amount was found but type was not.
/// This is distinct from ParseSuccess (fully confident) and
/// ParseFailure (nothing usable found).

// ─────────────────────────────────────────────────────────────────────────────
// CONFIRM SHEET
// ─────────────────────────────────────────────────────────────────────────────

class SmsConfirmSheet extends ConsumerStatefulWidget {
  const SmsConfirmSheet({super.key, required this.partial});

  final PartialParseResult partial;

  /// Shows the sheet. Returns true if the user confirmed, false if dismissed.
  static Future<bool> show(BuildContext context, PartialParseResult partial) async {
    final result = await showModalBottomSheet<bool>(
      context:           context,
      isScrollControlled: true,
      backgroundColor:   Colors.transparent,
      isDismissible:     true,
      builder: (_) => SmsConfirmSheet(partial: partial),
    );
    return result ?? false;
  }

  @override
  ConsumerState<SmsConfirmSheet> createState() => _SmsConfirmSheetState();
}

class _SmsConfirmSheetState extends ConsumerState<SmsConfirmSheet> {
  TransactionType     _type     = TransactionType.expense;
  TransactionCategory _category = TransactionCategory.other;
  bool _saving = false;

  Future<void> _confirm() async {
    setState(() => _saving = true);

    final error = await ref.read(transactionNotifierProvider.notifier).addTransaction(
      amount:      widget.partial.amount,
      type:        _type,
      category:    _category,
      source:      TransactionSource.sms,
      smsHash:     widget.partial.smsHash,
      externalRef: widget.partial.externalRef,
      notes:       widget.partial.counterparty != null
                     ? 'From: ${widget.partial.counterparty}'
                     : null,
    );

    setState(() => _saving = false);

    if (mounted) Navigator.of(context).pop(error == null);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md, AppSpacing.md, AppSpacing.md,
        AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Header
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.brandLight.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: const Icon(Icons.sms_rounded, color: AppColors.brandLight, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SMS transaction detected',
                    style: AppTextStyles.titleLarge),
                Text('Confirm the details before saving.',
                    style: AppTextStyles.bodySmall),
              ],
            )),
          ]),
          const SizedBox(height: AppSpacing.md),

          // Amount display
          AppCard(
            color: AppColors.surfaceHigh,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Amount', style: AppTextStyles.label),
                Text(
                  Formatters.currency(widget.partial.amount),
                  style: AppTextStyles.amountSmall.copyWith(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
          if (widget.partial.counterparty != null) ...[
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              color: AppColors.surfaceHigh,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Counterparty', style: AppTextStyles.label),
                  Text(widget.partial.counterparty!,
                      style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),

          // Raw message snippet (first 100 chars)
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border, width: 0.5),
            ),
            child: Text(
              widget.partial.rawMessage.length > 120
                  ? '${widget.partial.rawMessage.substring(0, 120)}…'
                  : widget.partial.rawMessage,
              style: AppTextStyles.bodySmall.copyWith(
                fontFamily: 'monospace',
                color: AppColors.textMuted,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Type selector
          Text('Transaction type', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Row(children: [
            _TypeBtn(
              label: 'Expense',
              icon:  Icons.arrow_upward_rounded,
              color: AppColors.expense,
              selected: _type == TransactionType.expense,
              onTap: () => setState(() => _type = TransactionType.expense),
            ),
            const SizedBox(width: AppSpacing.sm),
            _TypeBtn(
              label: 'Income',
              icon:  Icons.arrow_downward_rounded,
              color: AppColors.income,
              selected: _type == TransactionType.income,
              onTap: () => setState(() => _type = TransactionType.income),
            ),
          ]),
          const SizedBox(height: AppSpacing.sm),

          // Category picker
          DropdownButtonFormField<TransactionCategory>(
            value: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            dropdownColor: AppColors.surfaceHigh,
            style: AppTextStyles.body,
            items: TransactionCategory.values.map((c) =>
                DropdownMenuItem(value: c, child: Text(c.name))).toList(),
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: AppSpacing.md),

          // Actions
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
                child: const Text('Discard'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _saving ? null : _confirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md)),
                  elevation: 0,
                ),
                child: _saving
                    ? const AppLoader(size: 18)
                    : Text('Save transaction',
                        style: AppTextStyles.titleMedium.copyWith(color: Colors.white)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _TypeBtn extends StatelessWidget {
  const _TypeBtn({
    required this.label, required this.icon, required this.color,
    required this.selected, required this.onTap,
  });
  final String label; final IconData icon;
  final Color color; final bool selected; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.5) : AppColors.border,
              width: selected ? 1.5 : 0.5,
            ),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 15, color: selected ? color : AppColors.textMuted),
            const SizedBox(width: 6),
            Text(label, style: AppTextStyles.titleMedium.copyWith(
                color: selected ? color : AppColors.textMuted)),
          ]),
        ),
      ),
    );
  }
}
