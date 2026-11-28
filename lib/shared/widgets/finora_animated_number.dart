import 'package:flutter/material.dart';

import '../../core/utils/currency_formatter.dart';

/// Counts from 0 to [value] on first build; re-runs whenever [value] changes.
class FinoraAnimatedNumber extends StatelessWidget {
  const FinoraAnimatedNumber({
    required this.value,
    required this.style,
    this.compact = false,
    this.duration = const Duration(milliseconds: 650),
    this.curve = Curves.easeOutCubic,
    super.key,
  });

  final double    value;
  final TextStyle style;
  final bool      compact;
  final Duration  duration;
  final Curve     curve;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key      : ValueKey(value),
    tween    : Tween(begin: 0.0, end: value),
    duration : duration,
    curve    : curve,
    builder  : (_, v, _) => Text(
      CurrencyFormatter.inr(v, compact: compact),
      style: style,
    ),
  );
}
