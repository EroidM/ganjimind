// lib/features/goals/goals_screen.dart
// Placeholder for Phase 5 — financial goals and notifications

import 'package:flutter/material.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Goals', style: AppTextStyles.headlineLarge),
              const SizedBox(height: AppSpacing.lg),
              const EmptyState(
                icon: Icons.flag_rounded,
                title: 'Financial Goals — Coming in Phase 5',
                subtitle: 'Set savings targets, track progress, and get notified.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
