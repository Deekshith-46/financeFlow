import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import 'income_glass_card.dart';
import 'income_transaction_tile.dart';

class CategoryTransactionList extends StatefulWidget {
  const CategoryTransactionList({
    required this.category,
    required this.transactions,
    required this.onAdd,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final CategoryModel category;
  final List<TransactionModel> transactions;
  final VoidCallback onAdd;
  final ValueChanged<TransactionModel> onTap;
  final ValueChanged<TransactionModel> onEdit;
  final ValueChanged<TransactionModel> onDelete;

  @override
  State<CategoryTransactionList> createState() =>
      _CategoryTransactionListState();
}

class _CategoryTransactionListState extends State<CategoryTransactionList> {
  final _searchController = TextEditingController();
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _selectDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange:
          _dateRange ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'Filter category income',
    );
    if (range != null) setState(() => _dateRange = range);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final query = _searchController.text.trim().toLowerCase();
    final range = _dateRange;
    final filtered = widget.transactions.where((transaction) {
      final matchesSearch =
          query.isEmpty ||
          transaction.name.toLowerCase().contains(query) ||
          transaction.description.toLowerCase().contains(query);
      if (!matchesSearch) return false;
      if (range == null) return true;
      final start = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      final end = DateTime(range.end.year, range.end.month, range.end.day + 1);
      return !transaction.date.isBefore(start) &&
          transaction.date.isBefore(end);
    }).toList();

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search this category',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: range == null ? 'Filter by dates' : 'Change date filter',
              onPressed: _selectDates,
              icon: const Icon(Icons.calendar_month_rounded),
            ),
            if (range != null)
              IconButton(
                tooltip: 'Clear date filter',
                onPressed: () => setState(() => _dateRange = null),
                icon: const Icon(Icons.filter_alt_off_rounded),
              ),
          ],
        ),
        if (range != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Text(
                '${MaterialLocalizations.of(context).formatMediumDate(range.start)} – ${MaterialLocalizations.of(context).formatMediumDate(range.end)}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          IncomeGlassCard(
            child: Column(
              children: [
                Icon(
                  Icons.savings_outlined,
                  size: 34,
                  color: tokens.textSecondary,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.transactions.isEmpty
                      ? 'No income in this category yet.'
                      : 'No transactions match these filters.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
                if (widget.transactions.isEmpty) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor:
                          isDark ? AppColors.darkMint : AppColors.income,
                    ),
                    onPressed: widget.onAdd,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add income'),
                  ),
                ],
              ],
            ),
          )
        else
          for (final transaction in filtered)
            IncomeTransactionTile(
              transaction: transaction,
              category: widget.category,
              onTap: () => widget.onTap(transaction),
              onEdit: () => widget.onEdit(transaction),
              onDelete: () => widget.onDelete(transaction),
            ),
      ],
    );
  }
}
