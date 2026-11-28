import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Finora brand mark — solid gradient wallet icon.
class FinanceFlowMark extends StatelessWidget {
  const FinanceFlowMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width : size,
    height: size,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin  : Alignment.topLeft,
        end    : Alignment.bottomRight,
        colors : [Color(0xFFFF8C6B), AppColors.primaryCoral],
      ),
      borderRadius: BorderRadius.circular(size * 0.30),
      boxShadow: [
        BoxShadow(
          color      : AppColors.primaryCoral.withValues(alpha: 0.28),
          blurRadius : size * 0.5,
          offset     : Offset(0, size * 0.14),
          spreadRadius: -4,
        ),
      ],
    ),
    child: Icon(
      Icons.account_balance_wallet_rounded,
      color: Colors.white,
      size : size * 0.50,
    ),
  );
}
