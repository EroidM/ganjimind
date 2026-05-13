// lib/features/onboarding/onboarding_flow.dart
//
// ONBOARDING FLOW — 8-step setup wizard.
//
// Architecture rules:
//   - Each step is a separate widget class in this file.
//   - Each step saves data immediately when the user taps "Continue".
//     No buffering — if the user kills the app mid-flow, progress is preserved.
//   - Steps communicate ONLY via ProfileNotifier. No local state passes between steps.
//   - Skipping is allowed on steps 4, 5, 6 — never on 2, 3, 8 (core data).
//   - On completion, the flow calls Navigator.pushReplacement → AppShell.
//     main.dart does NOT re-evaluate the gate after first run; it's a one-time gate.
//
// STEP MAP:
//   0 — Welcome
//   1 — Currency setup
//   2 — User profile
//   3 — Recurring income
//   4 — Recurring expenses
//   5 — Financial goals
//   6 — Notification preferences
//   7 — Permissions (SMS + Notifications)

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'; // Riverpod 3.x: StateProvider lives here
import 'package:flutter_animate/flutter_animate.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/models/user_profile.dart';
import '../../core/models/recurring_transaction.dart';
import '../../core/models/goal_model.dart';
import '../../core/models/currency_config.dart';
import '../../core/models/transaction_model.dart';
import '../../core/providers/profile_providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../app_shell.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PROGRESS PROVIDER (local to onboarding)
// ─────────────────────────────────────────────────────────────────────────────

final _onboardingStepProvider = StateProvider<int>((ref) => 0);

// ─────────────────────────────────────────────────────────────────────────────
// ROOT FLOW WIDGET
// ─────────────────────────────────────────────────────────────────────────────

class OnboardingFlow extends ConsumerWidget {
  const OnboardingFlow({super.key});

  static const _steps = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(_onboardingStepProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Progress bar
            _ProgressBar(current: step, total: _steps),
            // Step content
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0.04, 0),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(step),
                  child: _stepWidget(step, ref, context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepWidget(int step, WidgetRef ref, BuildContext context) {
    void advance() => ref.read(_onboardingStepProvider.notifier).state = step + 1;
    void finish()  => Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AppShell()),
    );

    return switch (step) {
      0 => _WelcomeStep(onNext: advance),
      1 => _CurrencyStep(onNext: advance),
      2 => _ProfileStep(onNext: advance),
      3 => _RecurringIncomeStep(onNext: advance),
      4 => _RecurringExpenseStep(onNext: advance),
      5 => _GoalsStep(onNext: advance),
      6 => _NotificationPrefStep(onNext: advance),
      7 => _PermissionsStep(onDone: finish),
      _ => _WelcomeStep(onNext: advance),
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PROGRESS BAR
// ─────────────────────────────────────────────────────────────────────────────

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.current, required this.total});
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: List.generate(total, (i) {
          final filled = i <= current;
          return Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: filled ? AppColors.brand : AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED STEP SCAFFOLD
// ─────────────────────────────────────────────────────────────────────────────

class _StepScaffold extends StatelessWidget {
  const _StepScaffold({
    required this.title,
    required this.subtitle,
    required this.body,
    required this.cta,
    this.onSkip,
    this.isLoading = false,
  });

  final String title;
  final String subtitle;
  final Widget body;
  final String cta;
  final VoidCallback? onSkip;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.md),
          Text(title, style: AppTextStyles.headlineLarge)
              .animate().fadeIn(duration: 200.ms),
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle, style: AppTextStyles.body.copyWith(color: AppColors.textSecondary))
              .animate().fadeIn(delay: 50.ms),
          const SizedBox(height: AppSpacing.lg),
          Expanded(child: body),
          const SizedBox(height: AppSpacing.md),
          if (onSkip != null)
            TextButton(
              onPressed: onSkip,
              child: Text('Skip for now',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted)),
            ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: isLoading ? null : () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md)),
                elevation: 0,
              ),
              child: isLoading
                  ? const AppLoader(size: 20)
                  : Text(cta, style: AppTextStyles.titleMedium.copyWith(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 0: WELCOME
// ─────────────────────────────────────────────────────────────────────────────

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({required this.onNext});
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Logo
          Center(
            child: Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                color: AppColors.brand.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.brand.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.account_balance_wallet_rounded,
                  color: AppColors.brandLight, size: 38),
            ),
          ).animate().scale(duration: 400.ms, curve: Curves.elasticOut),
          const SizedBox(height: AppSpacing.lg),
          Text('Welcome to\nGanjimind',
              style: AppTextStyles.displayLarge,
              textAlign: TextAlign.center)
              .animate().fadeIn(delay: 200.ms),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your AI-powered finance tracker.\nLet\'s set up your account in under 2 minutes.',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ).animate().fadeIn(delay: 300.ms),
          const SizedBox(height: AppSpacing.xxl),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md)),
                elevation: 0,
              ),
              child: Text('Get started',
                  style: AppTextStyles.titleMedium.copyWith(color: Colors.white)),
            ),
          ).animate().fadeIn(delay: 400.ms),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 1: CURRENCY SETUP
// ─────────────────────────────────────────────────────────────────────────────

class _CurrencyStep extends ConsumerStatefulWidget {
  const _CurrencyStep({required this.onNext});
  final VoidCallback onNext;

  @override
  ConsumerState<_CurrencyStep> createState() => _CurrencyStepState();
}

class _CurrencyStepState extends ConsumerState<_CurrencyStep> {
  String _primary = 'KES';
  final Set<String> _secondary = {};
  static const _available = ['KES', 'USD', 'EUR', 'GBP', 'UGX', 'TZS'];

  Future<void> _save() async {
    await ref.read(profileNotifierProvider.notifier).saveCurrencyStep(
      primaryCurrency:     _primary,
      secondaryCurrencies: _secondary.toList(),
    );
    // Also save the currency config with preset rates
    final presets = CurrencyConfig.presets
        .where((c) => _secondary.contains(c.code))
        .toList();
    await ref.read(currencyNotifierProvider.notifier).save(
      CurrencyConfig(baseCurrencyCode: _primary, currencies: presets),
    );
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title:    'Your currencies',
      subtitle: 'Choose your main currency. Add others you transact in.',
      cta:      'Continue',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Primary currency', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _available.map((c) => _CurrencyChip(
              code: c,
              selected: _primary == c,
              isPrimary: true,
              onTap: () => setState(() => _primary = c),
            )).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Secondary currencies (optional)', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _available.where((c) => c != _primary).map((c) =>
              _CurrencyChip(
                code: c,
                selected: _secondary.contains(c),
                isPrimary: false,
                onTap: () => setState(() {
                  _secondary.contains(c) ? _secondary.remove(c) : _secondary.add(c);
                }),
              ),
            ).toList(),
          ),
        ],
      ),
    );
  }
}

class _CurrencyChip extends StatelessWidget {
  const _CurrencyChip({
    required this.code,
    required this.selected,
    required this.isPrimary,
    required this.onTap,
  });
  final String code;
  final bool selected;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color:  selected ? AppColors.brand.withValues(alpha: 0.15) : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.border,
            width: selected ? 1.5 : 0.5,
          ),
        ),
        child: Text(code,
          style: AppTextStyles.titleMedium.copyWith(
            color: selected ? AppColors.brandLight : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 2: USER PROFILE
// ─────────────────────────────────────────────────────────────────────────────

class _ProfileStep extends ConsumerStatefulWidget {
  const _ProfileStep({required this.onNext});
  final VoidCallback onNext;

  @override
  ConsumerState<_ProfileStep> createState() => _ProfileStepState();
}

class _ProfileStepState extends ConsumerState<_ProfileStep> {
  final _nameCtrl = TextEditingController();
  final _occCtrl  = TextEditingController();
  IncomeFrequency _freq = IncomeFrequency.monthly;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _occCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    await ref.read(profileNotifierProvider.notifier).saveProfileStep(
      displayName:     _nameCtrl.text.trim(),
      occupation:      _occCtrl.text.trim(),
      incomeFrequency: _freq,
    );
    setState(() => _saving = false);
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title:     'About you',
      subtitle:  'This helps us tailor insights to your lifestyle.',
      cta:       'Continue',
      isLoading: _saving,
      body: Column(
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Your name',
              prefixIcon: Icon(Icons.person_outline_rounded, color: AppColors.brand),
            ),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _occCtrl,
            decoration: const InputDecoration(
              labelText: 'Occupation (optional)',
              prefixIcon: Icon(Icons.work_outline_rounded, color: AppColors.brand),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('How often do you receive income?', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.sm),
          ...IncomeFrequency.values.map((f) => RadioListTile<IncomeFrequency>(
            value: f,
            groupValue: _freq,
            onChanged: (v) => setState(() => _freq = v!),
            title: Text(_freqLabel(f), style: AppTextStyles.body),
            activeColor: AppColors.brand,
            contentPadding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
          )),
        ],
      ),
    );
  }

  String _freqLabel(IncomeFrequency f) => switch (f) {
    IncomeFrequency.monthly   => 'Monthly',
    IncomeFrequency.weekly    => 'Weekly',
    IncomeFrequency.biweekly  => 'Every two weeks',
    IncomeFrequency.irregular => 'Irregular / freelance',
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 3: RECURRING INCOME
// ─────────────────────────────────────────────────────────────────────────────

class _RecurringIncomeStep extends ConsumerStatefulWidget {
  const _RecurringIncomeStep({required this.onNext});
  final VoidCallback onNext;

  @override
  ConsumerState<_RecurringIncomeStep> createState() => _RecurringIncomeStepState();
}

class _RecurringIncomeStepState extends ConsumerState<_RecurringIncomeStep> {
  final _labelCtrl  = TextEditingController();
  final _amountCtrl = TextEditingController();
  RecurrenceFrequency _freq = RecurrenceFrequency.monthly;
  final List<String> _added = [];

  @override
  void dispose() {
    _labelCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    final label  = _labelCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (label.isEmpty || amount == null || amount <= 0) return;

    await ProfileRepository.instance.addRecurring(
      label:     label,
      amount:    amount,
      type:      TransactionType.income,
      category:  TransactionCategory.salary,
      frequency: _freq,
      startDate: DateTime.now(),
    );
    setState(() {
      _added.add('$label — KES ${amount.toStringAsFixed(0)}');
      _labelCtrl.clear();
      _amountCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title:    'Recurring income',
      subtitle: 'Add salary, rent income, or any regular payment you receive.',
      cta:      'Continue',
      onSkip:   () async {
        await ref.read(profileNotifierProvider.notifier).skipStep(3);
        widget.onNext();
      },
      body: Column(
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: _labelCtrl,
                decoration: const InputDecoration(labelText: 'Label e.g. Salary'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 120,
              child: TextField(
                controller: _amountCtrl,
                decoration: const InputDecoration(labelText: 'Amount'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
          ]),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<RecurrenceFrequency>(
            value: _freq,
            decoration: const InputDecoration(labelText: 'Frequency'),
            dropdownColor: AppColors.surfaceHigh,
            items: RecurrenceFrequency.values.map((f) =>
              DropdownMenuItem(value: f, child: Text(f.name))).toList(),
            onChanged: (v) => setState(() => _freq = v!),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _addItem,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add income source'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.brand,
                side: const BorderSide(color: AppColors.brand),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
          ),
          if (_added.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ..._added.map((a) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Icon(Icons.check_circle_outline_rounded,
                    size: 14, color: AppColors.income),
                const SizedBox(width: 8),
                Text(a, style: AppTextStyles.bodySmall),
              ]),
            )),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 4: RECURRING EXPENSES
// Mirrors step 3 with expense type — abbreviated for brevity
// ─────────────────────────────────────────────────────────────────────────────

class _RecurringExpenseStep extends ConsumerStatefulWidget {
  const _RecurringExpenseStep({required this.onNext});
  final VoidCallback onNext;

  @override
  ConsumerState<_RecurringExpenseStep> createState() => _RecurringExpenseStepState();
}

class _RecurringExpenseStepState extends ConsumerState<_RecurringExpenseStep> {
  final _labelCtrl  = TextEditingController();
  final _amountCtrl = TextEditingController();
  RecurrenceFrequency _freq = RecurrenceFrequency.monthly;
  TransactionCategory _cat  = TransactionCategory.rent;
  final List<String> _added = [];

  @override
  void dispose() { _labelCtrl.dispose(); _amountCtrl.dispose(); super.dispose(); }

  Future<void> _addItem() async {
    final label  = _labelCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (label.isEmpty || amount == null || amount <= 0) return;
    await ProfileRepository.instance.addRecurring(
      label: label, amount: amount,
      type: TransactionType.expense, category: _cat,
      frequency: _freq, startDate: DateTime.now(),
    );
    setState(() {
      _added.add('$label — KES ${amount.toStringAsFixed(0)}');
      _labelCtrl.clear(); _amountCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title:    'Recurring expenses',
      subtitle: 'Add rent, subscriptions, or regular bills.',
      cta:      'Continue',
      onSkip:   () async {
        await ref.read(profileNotifierProvider.notifier).skipStep(4);
        widget.onNext();
      },
      body: Column(
        children: [
          Row(children: [
            Expanded(child: TextField(controller: _labelCtrl,
                decoration: const InputDecoration(labelText: 'Label e.g. Rent'))),
            const SizedBox(width: 8),
            SizedBox(width: 120, child: TextField(controller: _amountCtrl,
                decoration: const InputDecoration(labelText: 'Amount'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true))),
          ]),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<TransactionCategory>(
            value: _cat,
            decoration: const InputDecoration(labelText: 'Category'),
            dropdownColor: AppColors.surfaceHigh,
            items: TransactionCategory.values.map((c) =>
              DropdownMenuItem(value: c, child: Text(c.name))).toList(),
            onChanged: (v) => setState(() => _cat = v!),
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<RecurrenceFrequency>(
            value: _freq,
            decoration: const InputDecoration(labelText: 'Frequency'),
            dropdownColor: AppColors.surfaceHigh,
            items: RecurrenceFrequency.values.map((f) =>
              DropdownMenuItem(value: f, child: Text(f.name))).toList(),
            onChanged: (v) => setState(() => _freq = v!),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _addItem,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add expense'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.expense,
                side: const BorderSide(color: AppColors.expense),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
          ),
          if (_added.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ..._added.map((a) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Icon(Icons.check_circle_outline_rounded,
                    size: 14, color: AppColors.income),
                const SizedBox(width: 8),
                Text(a, style: AppTextStyles.bodySmall),
              ]),
            )),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 5: FINANCIAL GOALS
// ─────────────────────────────────────────────────────────────────────────────

class _GoalsStep extends ConsumerStatefulWidget {
  const _GoalsStep({required this.onNext});
  final VoidCallback onNext;

  @override
  ConsumerState<_GoalsStep> createState() => _GoalsStepState();
}

class _GoalsStepState extends ConsumerState<_GoalsStep> {
  final _titleCtrl  = TextEditingController();
  final _amountCtrl = TextEditingController();
  GoalType _type    = GoalType.savings;
  final List<String> _added = [];

  @override
  void dispose() { _titleCtrl.dispose(); _amountCtrl.dispose(); super.dispose(); }

  Future<void> _addGoal() async {
    final title  = _titleCtrl.text.trim();
    final target = double.tryParse(_amountCtrl.text.trim());
    if (title.isEmpty || target == null || target <= 0) return;
    await ref.read(goalNotifierProvider.notifier).addGoal(
      title: title, targetAmount: target, type: _type,
    );
    setState(() {
      _added.add('$title — KES ${target.toStringAsFixed(0)}');
      _titleCtrl.clear(); _amountCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title:    'Financial goals',
      subtitle: 'Set a savings target or a spending cap. You can add more later.',
      cta:      'Continue',
      onSkip:   () async {
        await ref.read(profileNotifierProvider.notifier).skipStep(5);
        widget.onNext();
      },
      body: Column(
        children: [
          Row(children: [
            Expanded(child: TextField(controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Goal name'))),
            const SizedBox(width: 8),
            SizedBox(width: 120, child: TextField(controller: _amountCtrl,
                decoration: const InputDecoration(labelText: 'Target (KES)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true))),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Row(children: [
            Expanded(child: _TypeToggle(
              label: 'Save toward',
              selected: _type == GoalType.savings,
              onTap: () => setState(() => _type = GoalType.savings),
            )),
            const SizedBox(width: 8),
            Expanded(child: _TypeToggle(
              label: 'Spend cap',
              selected: _type == GoalType.spending,
              onTap: () => setState(() => _type = GoalType.spending),
            )),
          ]),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _addGoal,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add goal'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.brandLight,
                side: const BorderSide(color: AppColors.brand),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
          ),
          ..._added.map((a) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              const Icon(Icons.flag_rounded, size: 14, color: AppColors.brandLight),
              const SizedBox(width: 8),
              Text(a, style: AppTextStyles.bodySmall),
            ]),
          )),
        ],
      ),
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle({required this.label, required this.selected, required this.onTap});
  final String label; final bool selected; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.brand.withValues(alpha: 0.15) : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: selected ? AppColors.brand : AppColors.border,
              width: selected ? 1.5 : 0.5),
        ),
        child: Text(label, style: AppTextStyles.titleMedium.copyWith(
            color: selected ? AppColors.brandLight : AppColors.textSecondary)),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 6: NOTIFICATION PREFERENCES
// ─────────────────────────────────────────────────────────────────────────────

class _NotificationPrefStep extends ConsumerWidget {
  const _NotificationPrefStep({required this.onNext});
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(profileNotifierProvider).notificationLevel;

    return _StepScaffold(
      title:    'Notifications',
      subtitle: 'Control when Ganjimind alerts you.',
      cta:      'Continue',
      body: Column(
        children: NotificationLevel.values.map((level) {
          final (title, desc) = switch (level) {
            NotificationLevel.all       => ('All alerts', 'Every transaction, goal milestones'),
            NotificationLevel.goalsOnly => ('Goals only', 'Only when you hit or miss a target'),
            NotificationLevel.none      => ('Silent', 'No notifications'),
          };
          return _OptionTile(
            title:    title,
            subtitle: desc,
            selected: current == level,
            onTap: () => ref.read(profileNotifierProvider.notifier)
                .saveNotificationStep(level),
          );
        }).toList(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 7: PERMISSIONS
// ─────────────────────────────────────────────────────────────────────────────

class _PermissionsStep extends ConsumerStatefulWidget {
  const _PermissionsStep({required this.onDone});
  final VoidCallback onDone;

  @override
  ConsumerState<_PermissionsStep> createState() => _PermissionsStepState();
}

class _PermissionsStepState extends ConsumerState<_PermissionsStep> {
  bool _smsGranted   = false;
  bool _notifGranted = false;
  bool _saving       = false;

  Future<void> _requestSms() async {
    final status = await Permission.sms.request();
    setState(() => _smsGranted = status.isGranted);
  }

  Future<void> _requestNotif() async {
    final status = await Permission.notification.request();
    setState(() => _notifGranted = status.isGranted);
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    await ref.read(profileNotifierProvider.notifier).savePermissionsStep(
      smsGranted:   _smsGranted,
      notifGranted: _notifGranted,
    );
    setState(() => _saving = false);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title:     'Permissions',
      subtitle:  'Grant access to enable automatic SMS tracking.',
      cta:       'Finish setup',
      isLoading: _saving,
      body: Column(
        children: [
          _PermissionTile(
            icon:    Icons.sms_outlined,
            title:   'SMS access',
            desc:    'Auto-detects M-Pesa and bank transactions.',
            granted: _smsGranted,
            onTap:   _requestSms,
          ),
          const SizedBox(height: AppSpacing.sm),
          _PermissionTile(
            icon:    Icons.notifications_outlined,
            title:   'Notifications',
            desc:    'Goal alerts and budget reminders.',
            granted: _notifGranted,
            onTap:   _requestNotif,
          ),
          const Spacer(),
          if (!_smsGranted)
            Text(
              'You can grant SMS access later in Settings.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED SUB-WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.title, required this.subtitle,
    required this.selected, required this.onTap,
  });
  final String title, subtitle; final bool selected; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color:  selected ? AppColors.brand.withValues(alpha: 0.1) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.border,
            width: selected ? 1.5 : 0.5,
          ),
        ),
        child: Row(children: [
          if (selected)
            const Icon(Icons.radio_button_checked_rounded,
                color: AppColors.brand, size: 18)
          else
            const Icon(Icons.radio_button_unchecked_rounded,
                color: AppColors.textMuted, size: 18),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTextStyles.titleMedium),
            Text(subtitle, style: AppTextStyles.bodySmall),
          ]),
        ]),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon, required this.title, required this.desc,
    required this.granted, required this.onTap,
  });
  final IconData icon; final String title, desc;
  final bool granted; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(
            color: (granted ? AppColors.income : AppColors.brand).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Icon(icon,
              color: granted ? AppColors.income : AppColors.brand, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTextStyles.titleMedium),
            Text(desc,  style: AppTextStyles.bodySmall),
          ],
        )),
        if (granted)
          const Icon(Icons.check_circle_rounded,
              color: AppColors.income, size: 20)
        else
          TextButton(
            onPressed: onTap,
            child: Text('Allow',
                style: AppTextStyles.titleMedium.copyWith(color: AppColors.brandLight)),
          ),
      ]),
    );
  }
}
