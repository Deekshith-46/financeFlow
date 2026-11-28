import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/glass_card.dart';
import 'expense_icons.dart';

class ExpenseTransactionTile extends StatelessWidget {
  const ExpenseTransactionTile({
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
    final tint  = AppColors.resolveCategoryAccent(category.colorValue);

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
              ExpenseIcons.resolve(category.iconCodePoint),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '-${CurrencyFormatter.inr(transaction.amountMinorUnits / 100)}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppColors.expense, fontWeight: FontWeight.w800),
              ),
              if (transaction.description.isNotEmpty || transaction.notes.isNotEmpty)
                const Icon(Icons.notes_rounded, size: 14, color: AppColors.expense),
            ],
          ),

          // Actions menu
          if (onEdit != null || onDelete != null)
            PopupMenuButton<String>(
              padding  : EdgeInsets.zero,
              iconSize : 20,
              onSelected: (v) {
                if (v == 'edit')   onEdit?.call();
                if (v == 'delete') onDelete?.call();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit',   child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete',
                    style: TextStyle(color: AppColors.expense))),
              ],
            ),
        ],
      ),
    );
  }
}
