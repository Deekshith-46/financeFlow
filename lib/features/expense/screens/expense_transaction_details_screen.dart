import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/account_model.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/expense_provider.dart';
import '../widgets/expense_icons.dart';
import 'add_expense_screen.dart';

class ExpenseTransactionDetailsScreen extends ConsumerWidget {
  const ExpenseTransactionDetailsScreen({
    required this.transaction,
    required this.category,
    super.key,
  });

  final TransactionModel transaction;
  final CategoryModel category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountProvider).asData?.value.accounts ?? const <AccountModel>[];
    final linkedAccount = transaction.accountId == null
        ? null
        : accounts.where((a) =>
            a.id == transaction.accountId ||
            (transaction.accountClientId != null &&
                a.stableClientId == transaction.accountClientId)).firstOrNull;
    final accountLabel = linkedAccount != null
        ? (linkedAccount.isArchived
            ? '${linkedAccount.accountName} (Archived)'
            : linkedAccount.accountName)
        : (transaction.accountSnapshotName ?? 'Unassigned (legacy)');
    final tokens = context.finora;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.resolveCategoryAccent(category.colorValue);
    final heroTint = Color.lerp(tokens.surface, accent, isDark ? 0.14 : 0.12)!;
    return Scaffold(
      appBar: AppBar(title: const Text('Expense details')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
          children: [
            GlassCard(
              tint: heroTint,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: isDark ? 0.18 : 0.14),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          ExpenseIcons.resolve(category.iconCodePoint),
                          color: accent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              transaction.name,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              category.name,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: tokens.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Amount',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                      Text(
                        '-${CurrencyFormatter.inr(transaction.amountMinorUnits / 100)}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: isDark ? AppColors.darkRosePink : AppColors.expense,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    label: 'Account',
                    value: accountLabel,
                  ),
                  _InfoRow(
                    label: 'Date',
                    value: UserDateFormatter.format(transaction.date),
                  ),
                  _InfoRow(
                    label: 'Description',
                    value: transaction.description.isEmpty
                        ? 'None'
                        : transaction.description,
                  ),
                  _InfoRow(
                    label: 'Notes',
                    value: transaction.notes.isEmpty
                        ? 'None'
                        : transaction.notes,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: GlassButton(
                    primary: false,
                    label: const Text('Edit'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AddExpenseScreen(
                          categoryId: category.id,
                          transaction: transaction,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GlassButton(
                    gradientColors: isDark
                        ? const [Color(0xFF3E1626), AppColors.darkExpenseTint]
                        : const [AppColors.expenseTint, Color(0xFFFADAE7)],
                    foregroundColor: isDark
                        ? AppColors.darkRosePink
                        : AppColors.expense,
                    borderColor: AppColors.expense.withValues(
                      alpha: isDark ? 0.45 : 0.35,
                    ),
                    shadowColor: AppColors.expense,
                    label: const Text('Delete'),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Delete expense?'),
                          content: const Text(
                            'Are you sure you want to delete this expense transaction?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton.tonal(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref
                            .read(expenseProvider.notifier)
                            .deleteTransaction(transaction.id);
                        if (context.mounted) Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
