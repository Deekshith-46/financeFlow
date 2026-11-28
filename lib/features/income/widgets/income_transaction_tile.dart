import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/glass_card.dart';
import 'income_icons.dart';

class IncomeTransactionTile extends StatelessWidget {
  const IncomeTransactionTile({
    required this.transaction,
    required this.category,
    this.accountName,
    this.onTap,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final TransactionModel transaction;
  final CategoryModel    category;
  final String?          accountName;
  final VoidCallback?    onTap;
  final VoidCallback?    onEdit;
  final VoidCallback?    onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint  = Color(category.colorValue);

    return GlassCard(
      tint   : tint.withValues(alpha: 0.10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      radius : AppTheme.radiusCard,
      onTap  : onTap,
      child  : Row(
        children: [
          // Category icon
          Container(
            width : 42, height: 42,
            decoration: BoxDecoration(
              color       : tint.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              IncomeIcons.resolve(category.iconCodePoint),
              color: tint, size: 20,
            ),
          ),
          const SizedBox(width: 12),

          // Name + category·date
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  '${category.name} · ${UserDateFormatter.format(transaction.date)} · ${accountName ?? transaction.accountSnapshotName ?? 'Unassigned'}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Amount
          Text(
            '+${CurrencyFormatter.inr(transaction.amount)}',
            style: theme.textTheme.titleSmall?.copyWith(
              color: AppColors.income, fontWeight: FontWeight.w800),
          ),

          // Actions menu
          if (onEdit != null || onDelete != null)
            PopupMenuButton<String>(
              tooltip  : 'Transaction actions',
              padding  : EdgeInsets.zero,
              iconSize : 20,
              onSelected: (v) {
                if (v == 'edit')   onEdit?.call();
                if (v == 'delete') onDelete?.call();
              },
              itemBuilder: (_) => [
                if (onEdit   != null) const PopupMenuItem(value: 'edit',   child: Text('Edit')),
                if (onDelete != null) const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete', style: TextStyle(color: AppColors.expense)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
