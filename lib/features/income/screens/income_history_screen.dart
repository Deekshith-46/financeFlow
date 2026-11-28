import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/filter_selector_sheet.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/income_provider.dart';
import '../repositories/income_repository.dart';
import '../widgets/income_icons.dart';
import '../widgets/income_transaction_tile.dart';
import 'add_income_screen.dart';
import 'income_transaction_details_screen.dart';

class IncomeHistoryScreen extends ConsumerStatefulWidget {
  const IncomeHistoryScreen({super.key});

  @override
  ConsumerState<IncomeHistoryScreen> createState() =>
      _IncomeHistoryScreenState();
}

enum _IncomePeriod {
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

enum _IncomeSort { newest, oldest, highest, lowest }

class _IncomeHistoryScreenState extends ConsumerState<IncomeHistoryScreen> {
  static const String _allCategoriesKey = '__all_categories__';
  static const String _allAccountsKey = '__all_accounts__';
  static const String _unassignedKey = '__unassigned__';
  final _searchController = TextEditingController();
  String? _categoryId;
  String? _accountId;
  _IncomePeriod _period = _IncomePeriod.all;
  _IncomeSort _sort = _IncomeSort.newest;
  DateTimeRange? _customRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _setPeriod(_IncomePeriod period) async {
    if (period == _IncomePeriod.custom) {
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
        helpText: 'Filter income dates',
        builder: (context, child) => Dialog(
          insetPadding: const EdgeInsets.all(14),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: child,
          ),
        ),
      );
      if (range == null) {
        return;
      }
      setState(() {
        _period = period;
        _customRange = range;
      });
    } else {
      setState(() => _period = period);
    }
  }

  bool _withinPeriod(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    switch (_period) {
      case _IncomePeriod.all:
        return true;
      case _IncomePeriod.today:
        return day == today;
      case _IncomePeriod.yesterday:
        return day == today.subtract(const Duration(days: 1));
      case _IncomePeriod.last7:
        return !day.isBefore(today.subtract(const Duration(days: 6))) &&
            !day.isAfter(today);
      case _IncomePeriod.last30:
        return !day.isBefore(today.subtract(const Duration(days: 29))) &&
            !day.isAfter(today);
      case _IncomePeriod.thisMonth:
        return date.year == now.year && date.month == now.month;
      case _IncomePeriod.lastMonth:
        final last = DateTime(now.year, now.month - 1);
        return date.year == last.year && date.month == last.month;
      case _IncomePeriod.thisYear:
        return date.year == now.year;
      case _IncomePeriod.custom:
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
    IncomeState state,
    Map<String, AccountModel> accountById,
  ) {
    final query = _searchController.text.trim().toLowerCase();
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
      if (!_withinPeriod(transaction.date)) {
        return false;
      }
      final category = state.categoryById(transaction.categoryId);
      final accName =
          accountById[transaction.accountId]?.accountName ??
          transaction.accountSnapshotName ??
          '';
      return query.isEmpty ||
          transaction.name.toLowerCase().contains(query) ||
          transaction.description.toLowerCase().contains(query) ||
          accName.toLowerCase().contains(query) ||
          (category?.name.toLowerCase().contains(query) ?? false);
    }).toList();
    result.sort((a, b) {
      switch (_sort) {
        case _IncomeSort.newest:
          return b.date.compareTo(a.date);
        case _IncomeSort.oldest:
          return a.date.compareTo(b.date);
        case _IncomeSort.highest:
          return b.amountMinorUnits.compareTo(a.amountMinorUnits);
        case _IncomeSort.lowest:
          return a.amountMinorUnits.compareTo(b.amountMinorUnits);
      }
    });
    return result;
  }

  Future<void> _pickCategory(IncomeState state, Color accent) async {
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
          icon: IncomeIcons.resolve(category.iconCodePoint),
          accent: AppColors.resolveCategoryAccent(category.colorValue),
        ),
    ];
    final picked = await FilterSelectorSheet.show<String>(
      context,
      title: 'Filter by category',
      subtitle: 'Choose an income stream to focus on',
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
    final options = <FilterOption<_IncomePeriod>>[
      for (final period in _IncomePeriod.values)
        FilterOption<_IncomePeriod>(
          value: period,
          label: _periodLabel(period),
          subtitle: period == _IncomePeriod.custom && _customRange != null
              ? '${_customRange!.start.day}/${_customRange!.start.month} - ${_customRange!.end.day}/${_customRange!.end.month}'
              : null,
          icon: _periodIcon(period),
          accent: accent,
        ),
    ];
    final picked = await FilterSelectorSheet.show<_IncomePeriod>(
      context,
      title: 'Date range',
      subtitle: 'Narrow down income by time window',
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
      subtitle: 'Inspect deposits into a specific account',
      headerIcon: Icons.account_balance_rounded,
      themeAccent: accent,
      options: options,
      selectedValue: validAccountId ?? _allAccountsKey,
    );
    if (picked == null || !mounted) return;
    setState(() => _accountId = picked == _allAccountsKey ? null : picked);
  }

  Future<void> _pickSort(Color accent) async {
    final options = <FilterOption<_IncomeSort>>[
      for (final sort in _IncomeSort.values)
        FilterOption<_IncomeSort>(
          value: sort,
          label: _sortLabel(sort),
          icon: _sortIcon(sort),
          accent: accent,
        ),
    ];
    final picked = await FilterSelectorSheet.show<_IncomeSort>(
      context,
      title: 'Sort income',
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final incomeAccent = isDark ? AppColors.darkMint : AppColors.income;
    final asyncState = ref.watch(incomeProvider);
    final accounts = ref.watch(accountProvider).asData?.value.accounts ??
        const <AccountModel>[];
    final accountById = <String, AccountModel>{
      for (final a in accounts) a.id: a,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Income history')),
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
              _period == _IncomePeriod.custom && _customRange != null
              ? '${_customRange!.start.day}/${_customRange!.start.month} - ${_customRange!.end.day}/${_customRange!.end.month}'
              : _periodLabel(_period);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search name, category, description',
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilterSelectorField<String>(
                            label: 'Category',
                            selectedLabel:
                                selectedCategory?.name ?? 'All categories',
                            selectedIcon: selectedCategory == null
                                ? Icons.grid_view_rounded
                                : IncomeIcons.resolve(
                                    selectedCategory.iconCodePoint,
                                  ),
                            accent: selectedCategory == null
                                ? incomeAccent
                                : AppColors.resolveCategoryAccent(
                                    selectedCategory.colorValue,
                                  ),
                            isActive: selectedCategory != null,
                            onTap: () => _pickCategory(state, incomeAccent),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilterSelectorField<_IncomePeriod>(
                            label: 'Date range',
                            selectedLabel: periodLabel,
                            selectedIcon: _periodIcon(_period),
                            accent: incomeAccent,
                            isActive: _period != _IncomePeriod.all,
                            onTap: () => _pickPeriod(incomeAccent),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
                            : (selectedAccount?.displayColor ?? incomeAccent),
                        isActive: validAccountId != null,
                        onTap: () => _pickAccount(
                          accounts,
                          hasUnassigned,
                          validAccountId,
                          incomeAccent,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          '${transactions.length} transaction${transactions.length == 1 ? '' : 's'}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        const Spacer(),
                        FilterSelectorField<_IncomeSort>(
                          label: 'Sort',
                          selectedLabel: _sortLabel(_sort),
                          selectedIcon: _sortIcon(_sort),
                          accent: incomeAccent,
                          isActive: _sort != _IncomeSort.newest,
                          compact: true,
                          onTap: () => _pickSort(incomeAccent),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: transactions.isEmpty
                    ? _EmptyHistory(
                        onReset: () => setState(() {
                          _searchController.clear();
                          _categoryId = null;
                          _accountId = null;
                          _period = _IncomePeriod.all;
                          _customRange = null;
                        }),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(18, 2, 18, 26),
                        itemCount: transactions.length,
                        itemBuilder: (context, index) {
                          final transaction = transactions[index];
                          final category = state.categoryById(
                            transaction.categoryId,
                          );
                          if (category == null) return const SizedBox.shrink();
                          return IncomeTransactionTile(
                            transaction: transaction,
                            category: category,
                            accountName: accountById[transaction.accountId]?.accountName,
                            onTap: () => Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) => IncomeTransactionDetailsScreen(
                                  transaction: transaction,
                                ),
                              ),
                            ),
                            onEdit: () => Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AddIncomeScreen(transaction: transaction),
                              ),
                            ),
                            onDelete: () => _delete(context, transaction),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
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
    if (confirmed == true) {
      await ref.read(incomeProvider.notifier).deleteTransaction(transaction.id);
    }
  }

  String _periodLabel(_IncomePeriod period) => switch (period) {
    _IncomePeriod.all => 'All dates',
    _IncomePeriod.today => 'Today',
    _IncomePeriod.yesterday => 'Yesterday',
    _IncomePeriod.last7 => 'Last 7 days',
    _IncomePeriod.last30 => 'Last 30 days',
    _IncomePeriod.thisMonth => 'This month',
    _IncomePeriod.lastMonth => 'Last month',
    _IncomePeriod.thisYear => 'This year',
    _IncomePeriod.custom =>
      _customRange == null ? 'Custom dates' : 'Custom range',
  };

  String _sortLabel(_IncomeSort sort) => switch (sort) {
    _IncomeSort.newest => 'Newest first',
    _IncomeSort.oldest => 'Oldest first',
    _IncomeSort.highest => 'Highest amount',
    _IncomeSort.lowest => 'Lowest amount',
  };

  IconData _periodIcon(_IncomePeriod period) => switch (period) {
    _IncomePeriod.all => Icons.all_inclusive_rounded,
    _IncomePeriod.today => Icons.today_rounded,
    _IncomePeriod.yesterday => Icons.history_rounded,
    _IncomePeriod.last7 => Icons.date_range_rounded,
    _IncomePeriod.last30 => Icons.calendar_view_month_rounded,
    _IncomePeriod.thisMonth => Icons.calendar_month_rounded,
    _IncomePeriod.lastMonth => Icons.event_repeat_rounded,
    _IncomePeriod.thisYear => Icons.calendar_today_rounded,
    _IncomePeriod.custom => Icons.edit_calendar_rounded,
  };

  IconData _sortIcon(_IncomeSort sort) => switch (sort) {
    _IncomeSort.newest => Icons.schedule_rounded,
    _IncomeSort.oldest => Icons.history_toggle_off_rounded,
    _IncomeSort.highest => Icons.south_rounded,
    _IncomeSort.lowest => Icons.north_rounded,
  };
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onReset});
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 46,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 12),
          Text(
            'No matching income',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Try a different search or date filter.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: onReset, child: const Text('Clear filters')),
        ],
      ),
    ),
  );
}
