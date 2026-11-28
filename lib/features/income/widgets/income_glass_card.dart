import 'package:flutter/material.dart';

import '../../../shared/widgets/glass_card.dart';

/// Backward-compatible income card — delegates to the shared solid GlassCard.
class IncomeGlassCard extends StatelessWidget {
  const IncomeGlassCard({
    required this.child,
    this.tint,
    this.padding = const EdgeInsets.all(18),
    this.radius = 20,
    this.onTap,
    super.key,
  });

  final Widget             child;
  final Color?             tint;
  final EdgeInsetsGeometry padding;
  final double             radius;
  final VoidCallback?      onTap;

  @override
  Widget build(BuildContext context) => GlassCard(
    tint   : tint,
    padding: padding,
    radius : radius,
    onTap  : onTap,
    child  : child,
  );
}
