import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/filter_selector_sheet.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/expense_provider.dart';
import '../repositories/expense_repository.dart';
import '../widgets/expense_icons.dart';
import '../widgets/expense_transaction_tile.dart';
import 'add_expense_screen.dart';

class ExpenseTransactionHistoryScreen extends ConsumerStatefulWidget {
  const ExpenseTransactionHistoryScreen({super.key});

  @override
  ConsumerState<ExpenseTransactionHistoryScreen> createState() =>
      _ExpenseTransactionHistoryScreenState();
}

enum _ExpensePeriod {
  all,
  today,
  yesterday,
  last7,
  last30,
  thisMonth,
  lastMonth,
  thisYear,
  custom,
}

enum _ExpenseSort { newest, oldest, highest, lowest }

class _ExpenseTransactionHistoryScreenState
    extends ConsumerState<ExpenseTransactionHistoryScreen> {
  static const String _allCategoriesKey = '__all_categories__';
  static const String _allAccountsKey = '__all_accounts__';
  static const String _unassignedKey = '__unassigned__';
  final _searchController = TextEditingController();
  String? _categoryId;
  String? _accountId;
  _ExpensePeriod _period = _ExpensePeriod.all;
  _ExpenseSort _sort = _ExpenseSort.newest;
  DateTimeRange? _customRange;
  final _minController = TextEditingController();
  final _maxController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  Future<void> _setPeriod(_ExpensePeriod period) async {
    if (period == _ExpensePeriod.custom) {
      final today = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: today,
        initialDateRange:
            _customRange ??
            DateTimeRange(
              start: DateTime(today.year, today.month, 1),
              end: today,
            ),
      );
      if (range == null) return;
      setState(() {
        _period = period;
        _customRange = range;
      });
      return;
    }
    setState(() => _period = period);
  }

  bool _withinPeriod(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    switch (_period) {
      case _ExpensePeriod.all:
        return true;
      case _ExpensePeriod.today:
        return day == today;
      case _ExpensePeriod.yesterday:
        return day == today.subtract(const Duration(days: 1));
      case _ExpensePeriod.last7:
        return !day.isBefore(today.subtract(const Duration(days: 6))) &&
            !day.isAfter(today);
      case _ExpensePeriod.last30:
        return !day.isBefore(today.subtract(const Duration(days: 29))) &&
            !day.isAfter(today);
      case _ExpensePeriod.thisMonth:
        return date.year == now.year && date.month == now.month;
      case _ExpensePeriod.lastMonth:
        final last = DateTime(now.year, now.month - 1);
        return date.year == last.year && date.month == last.month;
      case _ExpensePeriod.thisYear:
        return date.year == now.year;
      case _ExpensePeriod.custom:
        final range = _customRange;
        if (range == null) return true;
        final start = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final endExclusive = DateTime(
          range.end.year,
          range.end.month,
          range.end.day + 1,
        );
        return !day.isBefore(start) && day.isBefore(endExclusive);
    }
  }

  List<TransactionModel> _filter(
    ExpenseState state,
    Map<String, AccountModel> accountById,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    final min = double.tryParse(_minController.text) ?? 0;
    final max = double.tryParse(_maxController.text);
    final selectedAccount = _accountId == null || _accountId == _unassignedKey
        ? null
        : accountById[_accountId];

    final result = state.transactions.where((transaction) {
      if (_categoryId != null && transaction.categoryId != _categoryId) {
        return false;
      }
      if (_accountId == _unassignedKey && transaction.hasAccount) {
        return false;
      }
      if (_accountId != null &&
          _accountId != _unassignedKey &&
          transaction.accountId != _accountId &&
          (selectedAccount == null ||
              transaction.accountClientId != selectedAccount.stableClientId)) {
        return false;
      }
      if (!_withinPeriod(transaction.date)) return false;
      if (transaction.amountMinorUnits / 100 < min) return false;
      if (max != null && transaction.amountMinorUnits / 100 > max) return false;

      final category = state.categoryById(transaction.categoryId);
      final accName =
          accountById[transaction.accountId]?.accountName ??
          transaction.accountSnapshotName ??
          '';
      return query.isEmpty ||
          transaction.name.toLowerCase().contains(query) ||
          transaction.description.toLowerCase().contains(query) ||
          transaction.notes.toLowerCase().contains(query) ||
          accName.toLowerCase().contains(query) ||
          (category?.name.toLowerCase().contains(query) ?? false);
    }).toList();

    result.sort((a, b) {
      switch (_sort) {
        case _ExpenseSort.newest:
          return b.date.compareTo(a.date);
        case _ExpenseSort.oldest:
          return a.date.compareTo(b.date);
        case _ExpenseSort.highest:
          return b.amountMinorUnits.compareTo(a.amountMinorUnits);
        case _ExpenseSort.lowest:
          return a.amountMinorUnits.compareTo(b.amountMinorUnits);
      }
    });

    return result;
  }

  Future<void> _pickCategory(ExpenseState state, Color accent) async {
    final options = <FilterOption<String>>[
      FilterOption<String>(
        value: _allCategoriesKey,
        label: 'All categories',
        subtitle: '${state.categories.length} categories',
        icon: Icons.grid_view_rounded,
        accent: accent,
      ),
      for (final category in state.categories)
        FilterOption<String>(
          value: category.id,
          label: category.name,
          icon: ExpenseIcons.resolve(category.iconCodePoint),
          accent: AppColors.resolveCategoryAccent(category.colorValue),
        ),
    ];
    final picked = await FilterSelectorSheet.show<String>(
      context,
      title: 'Filter by category',
      subtitle: 'Choose an expense category to inspect',
      headerIcon: Icons.category_rounded,
      themeAccent: accent,
      options: options,
      selectedValue: _categoryId ?? _allCategoriesKey,
      bentoGrid: true,
    );
    if (picked == null || !mounted) return;
    setState(() => _categoryId = picked == _allCategoriesKey ? null : picked);
  }

  Future<void> _pickPeriod(Color accent) async {
    final options = <FilterOption<_ExpensePeriod>>[
      for (final period in _ExpensePeriod.values)
        FilterOption<_ExpensePeriod>(
          value: period,
          label: _label(period),
          subtitle: period == _ExpensePeriod.custom && _customRange != null
              ? '${_customRange!.start.day}/${_customRange!.start.month} - ${_customRange!.end.day}/${_customRange!.end.month}'
              : null,
          icon: _periodIcon(period),
          accent: accent,
        ),
    ];
    final picked = await FilterSelectorSheet.show<_ExpensePeriod>(
      context,
      title: 'Date range',
      subtitle: 'Filter expenses by time period',
      headerIcon: Icons.calendar_month_rounded,
      themeAccent: accent,
      options: options,
      selectedValue: _period,
    );
    if (picked != null && mounted) {
      await _setPeriod(picked);
    }
  }

  Future<void> _pickAccount(
    List<AccountModel> accounts,
    bool hasUnassigned,
    String? validAccountId,
    Color accent,
  ) async {
    final options = <FilterOption<String>>[
      FilterOption<String>(
        value: _allAccountsKey,
        label: 'All accounts',
        subtitle: 'Include every active and archived account',
        icon: Icons.account_balance_wallet_rounded,
        accent: accent,
      ),
      for (final acc in accounts)
        FilterOption<String>(
          value: acc.id,
          label: acc.isArchived
              ? '${acc.accountName} (Archived)'
              : acc.accountName,
          subtitle: acc.isArchived
              ? 'Archived • ${acc.accountType.label}'
              : (acc.maskedAccountNumber != null
                    ? '${acc.accountType.label} • ${acc.maskedAccountNumber}'
                    : acc.accountType.label),
          icon: acc.accountType.icon,
          accent: acc.displayColor,
        ),
      if (hasUnassigned)
        FilterOption<String>(
          value: _unassignedKey,
          label: 'Unassigned (legacy)',
          subtitle: 'Transactions recorded without an account',
          icon: Icons.history_rounded,
          accent: AppColors.secondaryText,
        ),
    ];
    final picked = await FilterSelectorSheet.show<String>(
      context,
      title: 'Filter by account',
      subtitle: 'Inspect spending paid from an account',
      headerIcon: Icons.account_balance_rounded,
      themeAccent: accent,
      options: options,
      selectedValue: validAccountId ?? _allAccountsKey,
    );
    if (picked == null || !mounted) return;
    setState(() => _accountId = picked == _allAccountsKey ? null : picked);
  }

  Future<void> _pickSort(Color accent) async {
    final options = <FilterOption<_ExpenseSort>>[
      for (final sort in _ExpenseSort.values)
        FilterOption<_ExpenseSort>(
          value: sort,
          label: _sortLabel(sort),
          icon: _sortIcon(sort),
          accent: accent,
        ),
    ];
    final picked = await FilterSelectorSheet.show<_ExpenseSort>(
      context,
      title: 'Sort expenses',
      subtitle: 'Order matching transactions',
      headerIcon: Icons.swap_vert_rounded,
      themeAccent: accent,
      options: options,
      selectedValue: _sort,
    );
    if (picked != null && mounted) {
      setState(() => _sort = picked);
    }
  }

  IconData _periodIcon(_ExpensePeriod period) => switch (period) {
    _ExpensePeriod.all => Icons.all_inclusive_rounded,
    _ExpensePeriod.today => Icons.today_rounded,
    _ExpensePeriod.yesterday => Icons.history_rounded,
    _ExpensePeriod.last7 => Icons.date_range_rounded,
    _ExpensePeriod.last30 => Icons.calendar_view_month_rounded,
    _ExpensePeriod.thisMonth => Icons.calendar_month_rounded,
    _ExpensePeriod.lastMonth => Icons.event_repeat_rounded,
    _ExpensePeriod.thisYear => Icons.calendar_today_rounded,
    _ExpensePeriod.custom => Icons.edit_calendar_rounded,
  };

  IconData _sortIcon(_ExpenseSort sort) => switch (sort) {
    _ExpenseSort.newest => Icons.schedule_rounded,
    _ExpenseSort.oldest => Icons.history_toggle_off_rounded,
    _ExpenseSort.highest => Icons.south_rounded,
    _ExpenseSort.lowest => Icons.north_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final expenseAccent = isDark ? AppColors.darkRosePink : AppColors.expense;
    final asyncState = ref.watch(expenseProvider);
    final accounts = ref.watch(accountProvider).asData?.value.accounts ??
        const <AccountModel>[];
    final accountById = <String, AccountModel>{
      for (final a in accounts) a.id: a,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Expense history')),
      body: asyncState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (state) {
          final transactions = _filter(state, accountById);
          final hasUnassigned = state.transactions.any((t) => !t.hasAccount);
          final validAccountId =
              _accountId == _unassignedKey ||
                  accounts.any((a) => a.id == _accountId)
              ? _accountId
              : null;
          final selectedCategory = _categoryId == null
              ? null
              : state.categoryById(_categoryId!);
          final selectedAccount =
              validAccountId == null || validAccountId == _unassignedKey
              ? null
              : accountById[validAccountId];
          final periodLabel =
              _period == _ExpensePeriod.custom && _customRange != null
              ? '${_customRange!.start.day}/${_customRange!.start.month} - ${_customRange!.end.day}/${_customRange!.end.month}'
              : _label(_period);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search by name, category, notes',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilterSelectorField<String>(
                      label: 'Category',
                      selectedLabel:
                          selectedCategory?.name ?? 'All categories',
                      selectedIcon: selectedCategory == null
                          ? Icons.grid_view_rounded
                          : ExpenseIcons.resolve(
                              selectedCategory.iconCodePoint,
                            ),
                      accent: selectedCategory == null
                          ? expenseAccent
                          : AppColors.resolveCategoryAccent(
                              selectedCategory.colorValue,
                            ),
                      isActive: selectedCategory != null,
                      onTap: () => _pickCategory(state, expenseAccent),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilterSelectorField<_ExpensePeriod>(
                      label: 'Date',
                      selectedLabel: periodLabel,
                      selectedIcon: _periodIcon(_period),
                      accent: expenseAccent,
                      isActive: _period != _ExpensePeriod.all,
                      onTap: () => _pickPeriod(expenseAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (accounts.isNotEmpty || hasUnassigned) ...[
                FilterSelectorField<String>(
                  label: 'Account',
                  selectedLabel: validAccountId == _unassignedKey
                      ? 'Unassigned (legacy)'
                      : selectedAccount == null
                      ? 'All accounts'
                      : (selectedAccount.isArchived
                            ? '${selectedAccount.accountName} (Archived)'
                            : selectedAccount.accountName),
                  selectedIcon: validAccountId == _unassignedKey
                      ? Icons.history_rounded
                      : (selectedAccount?.accountType.icon ??
                            Icons.account_balance_wallet_rounded),
                  accent: validAccountId == _unassignedKey
                      ? AppColors.secondaryText
                      : (selectedAccount?.displayColor ?? expenseAccent),
                  isActive: validAccountId != null,
                  onTap: () => _pickAccount(
                    accounts,
                    hasUnassigned,
                    validAccountId,
                    expenseAccent,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Min amount',
                        prefixText: '${CurrencyFormatter.currentCurrency.$3} ',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _maxController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Max amount',
                        prefixText: '${CurrencyFormatter.currentCurrency.$3} ',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilterSelectorField<_ExpenseSort>(
                label: 'Sort by',
                selectedLabel: _sortLabel(_sort),
                selectedIcon: _sortIcon(_sort),
                accent: expenseAccent,
                isActive: _sort != _ExpenseSort.newest,
                onTap: () => _pickSort(expenseAccent),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        _searchController.clear();
                        _minController.clear();
                        _maxController.clear();
                        _categoryId = null;
                        _accountId = null;
                        _period = _ExpensePeriod.all;
                        _sort = _ExpenseSort.newest;
                        _customRange = null;
                        setState(() {});
                      },
                      child: const Text('Clear filters'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.darkExpenseTint
                            : AppColors.expenseTint,
                        foregroundColor: expenseAccent,
                        side: BorderSide(
                          color: expenseAccent.withValues(alpha: 0.25),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddExpenseScreen(),
                        ),
                      ),
                      child: const Text('Add expense'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (transactions.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                  child: const Center(
                    child: Text('No matching expenses found.'),
                  ),
                )
              else
                for (final transaction in transactions)
                  if (state.categoryById(transaction.categoryId) != null)
                    ExpenseTransactionTile(
                      transaction: transaction,
                      category: state.categoryById(transaction.categoryId)!,
                      accountName: accountById[transaction.accountId]?.accountName,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(
                            categoryId: transaction.categoryId,
                            transaction: transaction,
                          ),
                        ),
                      ),
                      onEdit: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(
                            categoryId: transaction.categoryId,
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
          );
        },
      ),
    );
  }

  String _label(_ExpensePeriod period) => switch (period) {
    _ExpensePeriod.all => 'All',
    _ExpensePeriod.today => 'Today',
    _ExpensePeriod.yesterday => 'Yesterday',
    _ExpensePeriod.last7 => 'Last 7 days',
    _ExpensePeriod.last30 => 'Last 30 days',
    _ExpensePeriod.thisMonth => 'This month',
    _ExpensePeriod.lastMonth => 'Last month',
    _ExpensePeriod.thisYear => 'This year',
    _ExpensePeriod.custom => 'Custom range',
  };

  String _sortLabel(_ExpenseSort sort) => switch (sort) {
    _ExpenseSort.newest => 'Newest first',
    _ExpenseSort.oldest => 'Oldest first',
    _ExpenseSort.highest => 'Highest amount',
    _ExpenseSort.lowest => 'Lowest amount',
  };
}
