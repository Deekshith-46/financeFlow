import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/constants/app_strings.dart';
import '../../../shared/widgets/financeflow_mark.dart';

class AuthHeader extends StatelessWidget {
  const AuthHeader({required this.heading, required this.subtitle, super.key});

  final String heading;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FinanceFlowMark(size: 60),
        const SizedBox(height: 17),
        Text(
          AppStrings.appName,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 34),
        Text(
          heading,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          subtitle,
          style: textTheme.bodyLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06);
  }
}
