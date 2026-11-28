import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/category_model.dart';
import '../../../shared/widgets/glass_card.dart';
import 'expense_icons.dart';

class ExpenseCategoryCard extends StatelessWidget {
  const ExpenseCategoryCard({
    required this.category,
    required this.amount,
    required this.count,
    required this.lastTransactionDate,
    required this.onTap,
    super.key,
  });

  final CategoryModel category;
  final double   amount;
  final int      count;
  final DateTime? lastTransactionDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint  = AppColors.resolveCategoryAccent(category.colorValue);

    return GlassCard(
      tint   : tint.withValues(alpha: 0.14),
      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
      radius : AppTheme.radiusCard,
      onTap  : onTap,
      child  : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(ExpenseIcons.resolve(category.iconCodePoint),
                    size: 18, color: tint),
              ),
              const Spacer(),
              if (count > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('$count',
                    style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(category.name,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          FittedBox(
            alignment: Alignment.centerLeft, fit: BoxFit.scaleDown,
            child: Text(CurrencyFormatter.inr(amount, compact: true),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(
            lastTransactionDate == null
              ? '$count transactions'
              : UserDateFormatter.format(lastTransactionDate!),
            maxLines: 1,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
