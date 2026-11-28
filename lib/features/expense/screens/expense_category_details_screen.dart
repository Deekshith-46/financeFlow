import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../income/widgets/income_glass_card.dart';
import '../providers/expense_provider.dart';
import '../widgets/expense_icons.dart';
import '../widgets/expense_transaction_tile.dart';
import 'add_expense_screen.dart';

class ExpenseCategoryDetailsScreen extends ConsumerWidget {
  const ExpenseCategoryDetailsScreen({required this.categoryId, super.key});

  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(expenseProvider);
    return asyncState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text(error.toString())),
      data: (state) {
        final category = state.categoryById(categoryId);
        if (category == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Category')),
            body: const Center(child: Text('Category not found.')),
          );
        }
        final transactions = state.transactionsForCategory(categoryId);
        final total =
            transactions.fold<int>(0, (sum, t) => sum + t.amountMinorUnits) /
            100;
        final avg = transactions.isEmpty ? 0.0 : total / transactions.length;
        final monthSeries = List.generate(6, (index) {
          final month = DateTime(
            DateTime.now().year,
            DateTime.now().month - 5 + index,
          );
          final value = transactions
              .where(
                (t) => t.date.year == month.year && t.date.month == month.month,
              )
              .fold<int>(0, (sum, t) => sum + t.amountMinorUnits);
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: value / 100,
                color: AppColors.resolveCategoryAccent(category.colorValue)
                    .withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.85 : 0.90),
                width: 10,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(7),
                  topRight: Radius.circular(7),
                ),
              ),
            ],
          );
        });

        final tokens = context.finora;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accent = AppColors.resolveCategoryAccent(category.colorValue);
        final heroTint = Color.lerp(
          tokens.surface,
          accent,
          isDark ? 0.14 : 0.12,
        )!;
        return Scaffold(
          appBar: AppBar(title: Text(category.name)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AddExpenseScreen(categoryId: category.id),
              ),
            ),
            backgroundColor: tokens.expenseTint,
            foregroundColor: isDark ? AppColors.darkRosePink : AppColors.expense,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: AppColors.expense.withValues(alpha: isDark ? 0.40 : 0.25),
              ),
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add expense'),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                IncomeGlassCard(
                  tint: heroTint,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: isDark ? 0.18 : 0.14),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Icon(
                              ExpenseIcons.resolve(category.iconCodePoint),
                              color: accent,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  category.name,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${transactions.length} transactions',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: 'Total',
                              value: CurrencyFormatter.inr(total),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatTile(
                              label: 'Average',
                              value: CurrencyFormatter.inr(avg),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _StatTile(
                        label: 'Last transaction',
                        value: transactions.isEmpty
                            ? 'No data'
                            : UserDateFormatter.format(transactions.first.date),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Monthly spending',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 170,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface
                          .withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: BarChart(
                        BarChartData(
                          barGroups: monthSeries,
                          maxY:
                              monthSeries.fold<double>(
                                0,
                                (max, item) => max > item.barRods.first.toY
                                    ? max
                                    : item.barRods.first.toY,
                              ) *
                              1.2,
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (value, meta) {
                                  final label = DateFormat('MMM').format(
                                    DateTime(
                                      DateTime.now().year,
                                      DateTime.now().month - 5 + value.toInt(),
                                    ),
                                  );
                                  return Text(
                                    label.substring(0, 3),
                                    style: const TextStyle(fontSize: 10),
                                  );
                                },
                                reservedSize: 22,
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          gridData: FlGridData(show: false),
                          barTouchData: BarTouchData(enabled: false),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Transactions',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (transactions.isEmpty)
                  IncomeGlassCard(
                    tint: tokens.expenseTint,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.receipt_long_rounded,
                          size: 38,
                          color: AppColors.expense,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No expenses in this category yet.',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        GlassButton(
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
                          label: const Text('Add expense'),
                          leading: const Icon(Icons.add_rounded),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  AddExpenseScreen(categoryId: category.id),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final transaction in transactions)
                    ExpenseTransactionTile(
                      transaction: transaction,
                      category: category,
                      onTap: () {},
                      onEdit: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(
                            categoryId: category.id,
                            transaction: transaction,
                          ),
                        ),
                      ),
                      onDelete: () async {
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
                        }
                      },
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.surface2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
