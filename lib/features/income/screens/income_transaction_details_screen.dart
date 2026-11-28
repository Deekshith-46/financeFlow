import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/income_provider.dart';
import '../widgets/income_glass_card.dart';
import '../widgets/income_icons.dart';
import 'add_income_screen.dart';

class IncomeTransactionDetailsScreen extends ConsumerWidget {
  const IncomeTransactionDetailsScreen({required this.transaction, super.key});

  final TransactionModel transaction;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
        title: const Text('Delete income?'),
        content: const Text(
          'Are you sure you want to delete this income transaction?',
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
    if (confirmed != true || !context.mounted) return;
    await ref.read(incomeProvider.notifier).deleteTransaction(transaction.id);
    if (!context.mounted) return;
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Income transaction deleted.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(incomeProvider).asData?.value;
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
    final category = state?.categoryById(transaction.categoryId);
    final accent = category == null
        ? AppColors.income
        : Color(category.colorValue);
    final heroTint = Color.lerp(tokens.surface, accent, isDark ? 0.14 : 0.12)!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Income details'),
        actions: [
          IconButton(
            tooltip: 'Edit income',
            onPressed: () async {
              final result = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => AddIncomeScreen(transaction: transaction),
                ),
              );
              if (result == true && context.mounted) {
                Navigator.of(context).pop(true);
              }
            },
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete income',
            onPressed: () => _delete(context, ref),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
        children: [
          IncomeGlassCard(
            tint: heroTint,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor:
                          accent.withValues(alpha: isDark ? 0.18 : 0.14),
                      child: Icon(
                        category == null
                            ? Icons.south_west_rounded
                            : IncomeIcons.resolve(category.iconCodePoint),
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Text(
                      category?.name ?? 'Income',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Text(
                  CurrencyFormatter.inr(transaction.amount),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  transaction.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
          _DetailRow(
            icon: Icons.account_balance_wallet_rounded,
            label: 'Account',
            value: accountLabel,
          ),
          _DetailRow(
            icon: Icons.calendar_month_rounded,
            label: 'Date',
            value: UserDateFormatter.format(transaction.date),
          ),
          if (transaction.description.isNotEmpty)
            _DetailRow(
              icon: Icons.notes_rounded,
              label: 'Description',
              value: transaction.description,
            ),
          if (transaction.notes.isNotEmpty)
            _DetailRow(
              icon: Icons.bookmark_border_rounded,
              label: 'Private notes',
              value: transaction.notes,
            ),
          _DetailRow(
            icon: Icons.schedule_rounded,
            label: 'Created',
            value:
                '${UserDateFormatter.format(transaction.createdAt.toLocal())}, ${DateFormat('h:mm a').format(transaction.createdAt.toLocal())}',
          ),
          _DetailRow(
            icon: Icons.update_rounded,
            label: 'Last updated',
            value:
                '${UserDateFormatter.format(transaction.updatedAt.toLocal())}, ${DateFormat('h:mm a').format(transaction.updatedAt.toLocal())}',
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: IncomeGlassCard(
      radius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.finora.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: context.finora.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
