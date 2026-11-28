import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../providers/income_provider.dart';
import '../repositories/income_repository.dart';
import '../widgets/income_category_editor.dart';
import '../widgets/category_transaction_list.dart';
import '../widgets/income_glass_card.dart';
import '../widgets/income_icons.dart';
import 'add_income_screen.dart';
import 'income_transaction_details_screen.dart';

class IncomeCategoryDetailsScreen extends ConsumerWidget {
  const IncomeCategoryDetailsScreen({required this.categoryId, super.key});

  final String categoryId;

  Future<void> _editCategory(
    BuildContext context,
    WidgetRef ref,
    CategoryModel category,
  ) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => GlassSheet(
        child: IncomeCategoryEditor(
          category: category,
          onSave: (name, icon, color) => ref
              .read(incomeProvider.notifier)
              .updateCategory(
                CategoryModel(
                  id: category.id,
                  userId: category.userId,
                  name: name,
                  iconCodePoint: icon,
                  colorValue: color,
                  createdAt: category.createdAt,
                  isDefault: category.isDefault,
                  defaultKey: category.defaultKey,
                ),
              ),
        ),
      ),
    );
  }

  Future<void> _deleteCategory(
    BuildContext context,
    WidgetRef ref,
    IncomeState state,
    CategoryModel category,
  ) async {
    if (category.isDefault) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Default categories are protected.')),
      );
      return;
    }
    final otherCategories = state.categories
        .where((item) => item.id != category.id)
        .toList();
    if (otherCategories.isEmpty) return;
    var targetId = otherCategories
        .firstWhere(
          (item) => item.isDefault && item.name == 'Other Income',
          orElse: () => otherCategories.first,
        )
        .id;
    final count = state.transactionsForCategory(category.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          icon: const Icon(
            Icons.folder_delete_rounded,
            color: AppColors.primaryCoral,
          ),
          title: Text('Delete ${category.name}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == 0
                    ? 'This category has no transactions.'
                    : '$count transaction${count == 1 ? '' : 's'} will be moved, not deleted.',
              ),
              if (count > 0) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: targetId,
                  decoration: const InputDecoration(
                    labelText: 'Move transactions to',
                  ),
                  items: [
                    for (final item in otherCategories)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => targetId = value ?? targetId),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Move & delete'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref
        .read(incomeProvider.notifier)
        .deleteCategoryAndMoveTransactions(
          categoryId: category.id,
          targetCategoryId: targetId,
        );
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Category deleted; transaction history preserved.'),
      ),
    );
  }

  Future<void> _editTransaction(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddIncomeScreen(transaction: transaction),
      ),
    );
  }

  Future<void> _deleteTransaction(
    BuildContext context,
    WidgetRef ref,
    TransactionModel transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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
    if (confirmed != true) return;
    await ref.read(incomeProvider.notifier).deleteTransaction(transaction.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(incomeProvider);
    return asyncState.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(error.toString())),
      ),
      data: (state) {
        final category = state.categoryById(categoryId);
        if (category == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Text('This category is no longer available.'),
            ),
          );
        }
        final transactions = state.transactionsForCategory(category.id);
        final total = state.totalForCategory(category.id);
        final average = transactions.isEmpty
            ? 0
            : (total / transactions.length).round();
        final monthly = _lastSixMonths(transactions);
        final tokens = context.finora;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accent = Color(category.colorValue);
        final heroTint = Color.lerp(
          tokens.surface,
          accent,
          isDark ? 0.14 : 0.12,
        )!;
        return Scaffold(
          appBar: AppBar(
            title: Text(category.name),
            actions: [
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _editCategory(context, ref, category);
                  }
                  if (value == 'delete') {
                    _deleteCategory(context, ref, state, category);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit category'),
                  ),
                  if (!category.isDefault)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete category'),
                    ),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => AddIncomeScreen(categoryId: category.id),
              ),
            ),
            backgroundColor: tokens.incomeTint,
            foregroundColor: isDark ? AppColors.darkMint : AppColors.income,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: AppColors.income.withValues(alpha: isDark ? 0.40 : 0.25),
              ),
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add income'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
            children: [
              IncomeGlassCard(
                tint: heroTint,
                padding: const EdgeInsets.all(21),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.18 : 0.14),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        IncomeIcons.resolve(category.iconCodePoint),
                        size: 27,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total received',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: tokens.textSecondary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.inr(total / 100),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: tokens.textPrimary,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: 'Transactions',
                      value: '${transactions.length}',
                      color: tokens.savingsTint,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Metric(
                      label: 'Average',
                      value: CurrencyFormatter.inr(average / 100),
                      color: tokens.balanceTint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'Monthly income',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              IncomeGlassCard(
                padding: const EdgeInsets.fromLTRB(10, 18, 18, 10),
                child: SizedBox(
                  height: 178,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => tokens.surface2,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                              BarTooltipItem(
                            CurrencyFormatter.inr(rod.toY),
                            TextStyle(
                              color: tokens.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (index < 0 || index >= monthly.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 7),
                                child: Text(
                                  monthly[index].$1,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var index = 0; index < monthly.length; index++)
                          BarChartGroupData(
                            x: index,
                            barRods: [
                              BarChartRodData(
                                toY: monthly[index].$2 / 100,
                                width: 18,
                                color: accent.withValues(
                                  alpha: isDark ? 0.85 : 0.90,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ],
                          ),
                      ],
                    ),
                    duration: const Duration(milliseconds: 350),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Transactions',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    '${transactions.length} total',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              CategoryTransactionList(
                category: category,
                transactions: transactions,
                onAdd: () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => AddIncomeScreen(categoryId: category.id),
                  ),
                ),
                onTap: (transaction) => Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => IncomeTransactionDetailsScreen(
                      transaction: transaction,
                    ),
                  ),
                ),
                onEdit: (transaction) => _editTransaction(context, transaction),
                onDelete: (transaction) =>
                    _deleteTransaction(context, ref, transaction),
              ),
            ],
          ),
        );
      },
    );
  }

  List<(String, int)> _lastSixMonths(List<TransactionModel> transactions) {
    final now = DateTime.now();
    return List.generate(6, (index) {
      final month = DateTime(now.year, now.month - 5 + index);
      final total = transactions
          .where(
            (transaction) =>
                transaction.date.year == month.year &&
                transaction.date.month == month.month,
          )
          .fold<int>(
            0,
            (sum, transaction) => sum + transaction.amountMinorUnits,
          );
      return (DateFormat('MMM').format(month), total);
    });
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    return IncomeGlassCard(
      tint: color,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.textSecondary),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
