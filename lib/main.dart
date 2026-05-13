// lib/main.dart
//
// FIXES APPLIED:
//   Combined v1 + v2: both LocalDatabase and ProfileRepository initialised.
//   Onboarding gate reads profile.isOnboardingComplete before routing.
//   SDK constraint raised to >=3.3.0 to match sealed class pattern syntax used.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

import 'core/database/local_database.dart';
import 'core/database/profile_repository.dart';
import 'core/providers/profile_providers.dart';
import 'shared/theme/app_theme.dart';
import 'app_shell.dart';
import 'features/onboarding/onboarding_flow.dart';

final _log = Logger(printer: PrettyPrinter(methodCount: 0));

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Step 1: Transaction database — registers Hive typeIds 0-3
  try {
    await LocalDatabase.init();
    _log.i('LocalDatabase initialised');
  } catch (e, s) {
    _log.e('CRITICAL: LocalDatabase init failed', error: e, stackTrace: s);
    rethrow;
  }

  // Step 2: Profile database — registers Hive typeIds 4-12
  // Must come AFTER LocalDatabase so typeId sequence is correct.
  try {
    await ProfileRepository.init();
    _log.i('ProfileRepository initialised');
  } catch (e, s) {
    _log.e('CRITICAL: ProfileRepository init failed', error: e, stackTrace: s);
    rethrow;
  }

  runApp(const ProviderScope(child: GanjimindApp()));
}

class GanjimindApp extends ConsumerWidget {
  const GanjimindApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isComplete = ref.read(profileRepositoryProvider).isOnboardingComplete;
    return MaterialApp(
      title:                      'Ganjimind',
      debugShowCheckedModeBanner: false,
      theme:                      AppTheme.dark,
      themeMode:                  ThemeMode.dark,
      home: isComplete ? const AppShell() : const OnboardingFlow(),
    );
  }
}
