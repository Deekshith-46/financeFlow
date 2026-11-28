import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/auth/screens/login_screen.dart';
import '../../../shared/widgets/financeflow_mark.dart';
import 'financeflow_home_screen.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key, this.initializationError});

  final Object? initializationError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (initializationError != null) {
      return _StartupError(message: initializationError.toString());
    }

    final authentication = ref.watch(authProvider);
    return authentication.when(
      loading: () => const _StartupScreen(),
      error: (error, _) => _StartupError(message: error.toString()),
      data: (user) =>
          user == null ? const LoginScreen() : const FinanceFlowHomeScreen(),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FinanceFlowMark(size: 66),
          SizedBox(height: 22),
          SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ],
      ),
    ),
  );
}

class _StartupError extends ConsumerWidget {
  const _StartupError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.storage_rounded, size: 44, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              'Could not open local account storage',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => ref.invalidate(authProvider),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    ),
  );
}
