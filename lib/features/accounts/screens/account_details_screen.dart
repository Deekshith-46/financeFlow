import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/finora_animated_number.dart';
import '../../../shared/widgets/finora_stagger.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../expense/screens/add_expense_screen.dart';
import '../../expense/screens/expense_transaction_details_screen.dart';
import '../../income/screens/add_income_screen.dart';
import '../../income/screens/income_transaction_details_screen.dart';
import '../../expense/providers/expense_provider.dart';
import '../../income/providers/income_provider.dart';
import '../providers/account_provider.dart';
import 'add_account_screen.dart';

class AccountDetailsScreen extends ConsumerStatefulWidget {
  const AccountDetailsScreen({required this.accountId, super.key});
  final String accountId;

  @override
  ConsumerState<AccountDetailsScreen> createState() =>
      _AccountDetailsScreenState();
}

class _AccountDetailsScreenState
    extends ConsumerState<AccountDetailsScreen> {
  static const int _pageSize = 20;

  // ── Filter state ──────────────────────────────────────────────────────────
  String _typeFilter  = 'all';    // 'all' | 'income' | 'expense'
  String _searchQuery = '';
  String _sort        = 'date_desc'; // 'date_desc' | 'date_asc' | 'amount_desc' | 'amount_asc'
  DateTime? _from;
  DateTime? _to;
  int _visibleCount   = _pageSize;

  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  bool _belongsToAccount(TransactionModel t, AccountModel account) =>
      t.accountId == account.id ||
      (t.accountClientId != null && t.accountClientId == account.stableClientId);

  List<TransactionModel> _filter(
    List<TransactionModel> all,
    AccountModel account,
    Map<String, String> categoryNames,
  ) {
    final fromDay = _from == null
        ? null
        : DateTime(_from!.year, _from!.month, _from!.day);
    final toExclusive = _to == null
        ? null
        : DateTime(_to!.year, _to!.month, _to!.day + 1);

    var list = all.where((t) {
      if (!_belongsToAccount(t, account)) return false;
      if (t.deletedAt != null) return false;
      if (_typeFilter == 'income'  && t.type.toLowerCase() != 'income')  return false;
      if (_typeFilter == 'expense' && t.type.toLowerCase() != 'expense') return false;
      if (fromDay != null && t.date.isBefore(fromDay)) return false;
      if (toExclusive != null && !t.date.isBefore(toExclusive)) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final catName = (categoryNames[t.categoryId] ?? '').toLowerCase();
        if (!t.name.toLowerCase().contains(q) &&
            !t.description.toLowerCase().contains(q) &&
            !t.notes.toLowerCase().contains(q) &&
            !catName.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (_sort) {
      case 'date_asc'   : list.sort((a, b) =>  a.date.compareTo(b.date));
      case 'amount_desc': list.sort((a, b) =>  b.amountMinorUnits.compareTo(a.amountMinorUnits));
      case 'amount_asc' : list.sort((a, b) =>  a.amountMinorUnits.compareTo(b.amountMinorUnits));
      default           : list.sort((a, b) =>  b.date.compareTo(a.date));
    }
    return list;
  }

  Future<void> _pickDateRange() async {
    final range = await showDateRangePicker(
      context   : context,
      firstDate : DateTime(2000),
      lastDate  : DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
    );
    if (range != null) {
      setState(() {
        _from = range.start;
        _to = range.end;
        _visibleCount = _pageSize;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme   = Theme.of(context);
    final tokens  = context.finora;
    final isDark  = theme.brightness == Brightness.dark;

    final accountAsync = ref.watch(accountProvider);
    final accountState = accountAsync.asData?.value;
    if (accountState == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final account = accountState.accounts
        .where((a) => a.id == widget.accountId)
        .firstOrNull;

    if (account == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: const Center(child: Text('Account not found.')),
      );
    }

    final repo    = ref.read(accountRepositoryProvider);
    final summary = repo.balanceSummary(account);

    // All linked transactions from both income + expense providers.
    final incomeState  = ref.watch(incomeProvider).asData?.value;
    final expenseState = ref.watch(expenseProvider).asData?.value;
    final categoryNames = <String, String>{
      for (final c in [...?incomeState?.categories, ...?expenseState?.categories])
        c.id: c.name,
    };
    final allTxns = <TransactionModel>[
      ...?incomeState?.transactions,
      ...?expenseState?.transactions,
    ];
    final filtered = _filter(allTxns, account, categoryNames);
    final paged = filtered.take(_visibleCount).toList(growable: false);

    final tint = account.displayColor;
    final now  = DateTime.now();

    // 6-month bar data for chart.
    final monthBars = List.generate(6, (i) {
      final m = DateTime(now.year, now.month - 5 + i);
      final inc = allTxns
          .where((t) =>
              _belongsToAccount(t, account) &&
              t.type.toLowerCase() == 'income' &&
              t.date.year  == m.year &&
              t.date.month == m.month)
          .fold<int>(0, (s, t) => s + t.amountMinorUnits);
      final exp = allTxns
          .where((t) =>
              _belongsToAccount(t, account) &&
              t.type.toLowerCase() == 'expense' &&
              t.date.year  == m.year &&
              t.date.month == m.month)
          .fold<int>(0, (s, t) => s + t.amountMinorUnits);
      return (DateFormat('MMM').format(m), inc / 100, exp / 100);
    });

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title  : Text(account.accountName),
        actions: [
          IconButton(
            tooltip  : 'Edit account',
            icon     : const Icon(Icons.edit_rounded),
            onPressed: () async {
              await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                    builder: (_) => AddAccountScreen(account: account)));
              ref.read(accountProvider.notifier).refresh();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
        children: [

          // ── Identity card ────────────────────────────────────────────
          FinoraStaggerItem(
            index: 0,
            child: GlassCard(
              tint   : tint.withValues(alpha: isDark ? 0.10 : 0.12),
              padding: const EdgeInsets.all(20),
              child  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 50, height: 50,
                        decoration: BoxDecoration(
                          color       : tint.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(account.accountType.icon,
                            color: tint, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(account.accountName,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                            Text(
                              [
                                account.accountType.label,
                                if (account.institutionName.isNotEmpty)
                                  account.institutionName,
                                if (account.maskedAccountNumber != null)
                                  account.maskedAccountNumber!,
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (account.isArchived)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color       : tokens.surface2,
                            borderRadius: BorderRadius.circular(20),
                            border      : Border.all(color: tokens.border),
                          ),
                          child: Text('Archived',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(color: tokens.textMuted)),
                        ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  _BalanceStat(
                    label          : 'Current balance',
                    valueMinorUnits: summary.currentBalanceMinorUnits,
                    currencyCode   : account.currency,
                    color: summary.currentBalanceMinorUnits >= 0
                        ? AppColors.balance
                        : AppColors.error,
                    large: true,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Calculated from transactions: Income − Expenses + Transfers in − Transfers out',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: tokens.textMuted),
                  ),

                  const SizedBox(height: 14),
                  Divider(color: tokens.divider),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: _BalanceStat(
                          label          : 'Total income',
                          valueMinorUnits: summary.totalIncomeMinorUnits,
                          currencyCode   : account.currency,
                          color          : AppColors.income,
                          icon           : Icons.south_west_rounded,
                        ),
                      ),
                      Expanded(
                        child: _BalanceStat(
                          label          : 'Total expenses',
                          valueMinorUnits: summary.totalExpenseMinorUnits,
                          currencyCode   : account.currency,
                          color          : AppColors.expense,
                          icon           : Icons.north_east_rounded,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _BalanceStat(
                          label          : 'Transfers received',
                          valueMinorUnits: summary.transfersInMinorUnits,
                          currencyCode   : account.currency,
                          color          : tokens.textSecondary,
                          icon           : Icons.call_received_rounded,
                        ),
                      ),
                      Expanded(
                        child: _BalanceStat(
                          label          : 'Transfers sent',
                          valueMinorUnits: summary.transfersOutMinorUnits,
                          currencyCode   : account.currency,
                          color          : tokens.textSecondary,
                          icon           : Icons.call_made_rounded,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: _InfoChip(
                          icon : Icons.receipt_long_rounded,
                          label: 'Transactions',
                          value: '${summary.transactionCount}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _InfoChip(
                          icon : Icons.calendar_today_rounded,
                          label: 'Created',
                          value: UserDateFormatter.format(account.createdAt),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── Monthly chart ────────────────────────────────────────────
          FinoraStaggerItem(
            index: 1,
            child: Row(
              children: [
                Expanded(
                  child: Text('Monthly activity',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                ),
                Text('Last 6 months',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: tokens.textMuted)),
              ],
            ),
          ),

          const SizedBox(height: 10),

          FinoraStaggerItem(
            index: 2,
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(12, 16, 14, 12),
              child: Column(
                children: [
                  SizedBox(
                    height: 150,
                    child: summary.transactionCount == 0
                        ? Center(
                            child: Text(
                              'No linked transactions yet.',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: tokens.textMuted),
                            ),
                          )
                        : BarChart(
                            BarChartData(
                              alignment   : BarChartAlignment.spaceAround,
                              barTouchData: BarTouchData(enabled: false),
                              gridData    : FlGridData(
                                show: true, drawVerticalLine: false,
                                getDrawingHorizontalLine: (_) => FlLine(
                                  color: tokens.border.withValues(alpha: 0.5),
                                  strokeWidth: 1, dashArray: [4, 4],
                                ),
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                leftTitles  : const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles : const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                topTitles   : const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true, reservedSize: 22,
                                    getTitlesWidget: (val, _) => Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(monthBars[val.toInt()].$1,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(fontSize: 10)),
                                    ),
                                  ),
                                ),
                              ),
                              barGroups: List.generate(monthBars.length, (i) =>
                                BarChartGroupData(
                                  x: i, barsSpace: 4,
                                  barRods: [
                                    BarChartRodData(
                                      toY         : monthBars[i].$2,
                                      width       : 9,
                                      color       : tint.withValues(alpha: 0.80),
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                                    ),
                                    BarChartRodData(
                                      toY         : monthBars[i].$3,
                                      width       : 9,
                                      color       : AppColors.expense.withValues(alpha: 0.70),
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            duration: AppTheme.medium,
                          ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    _ChartLegend(color: tint, label: 'Income'),
                    const SizedBox(width: 16),
                    _ChartLegend(color: AppColors.expense, label: 'Expenses'),
                  ]),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── Account details ──────────────────────────────────────────
          FinoraStaggerItem(
            index: 3,
            child: Text('Account details',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),

          const SizedBox(height: 10),

          FinoraStaggerItem(
            index: 4,
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                children: [
                  _DetailRow(label: 'Account type',
                      value: account.accountType.label),
                  if (account.institutionName.isNotEmpty)
                    _DetailRow(label: 'Institution',
                        value: account.institutionName),
                  if (account.maskedAccountNumber != null)
                    _DetailRow(label: 'Account number',
                        value: account.maskedAccountNumber!),
                  _DetailRow(label: 'Currency', value: account.currency),
                  _DetailRow(label: 'Created',
                      value: UserDateFormatter.format(account.createdAt)),
                  if (account.description.isNotEmpty)
                    _DetailRow(label: 'Description',
                        value: account.description),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── Transaction history header ────────────────────────────────
          FinoraStaggerItem(
            index: 5,
            child: Row(
              children: [
                Expanded(
                  child: Text('Transaction history',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                ),
                Text('${filtered.length} records',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: tokens.textMuted)),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // ── Search ────────────────────────────────────────────────────
          FinoraStaggerItem(
            index: 6,
            child: TextField(
              controller: _searchCtrl,
              onChanged : (v) => setState(() {
                _searchQuery = v;
                _visibleCount = _pageSize;
              }),
              decoration: InputDecoration(
                hintText    : 'Search name, category, notes…',
                prefixIcon  : const Icon(Icons.search_rounded),
                suffixIcon  : _searchQuery.isNotEmpty
                    ? IconButton(
                        icon     : const Icon(Icons.clear_rounded),
                        tooltip  : 'Clear',
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {
                            _searchQuery = '';
                            _visibleCount = _pageSize;
                          });
                        },
                      )
                    : null,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ── Filter chips ──────────────────────────────────────────────
          FinoraStaggerItem(
            index: 7,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  // Type filter
                  for (final (val, lbl) in [
                    ('all',     'All'),
                    ('income',  'Income'),
                    ('expense', 'Expenses'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label   : Text(lbl),
                        selected: _typeFilter == val,
                        onSelected: (_) => setState(() {
                          _typeFilter = val;
                          _visibleCount = _pageSize;
                        }),
                        selectedColor: isDark
                            ? AppColors.darkBalanceTint
                            : AppColors.balanceTint,
                        checkmarkColor: AppColors.balance,
                      ),
                    ),

                  const SizedBox(width: 4),

                  // Date range
                  ActionChip(
                    avatar: Icon(Icons.date_range_rounded,
                        size: 16,
                        color: (_from != null || _to != null)
                            ? AppColors.balance : tokens.textSecondary),
                    label: Text(
                      (_from != null || _to != null)
                          ? '${_from != null ? DateFormat('dd MMM').format(_from!) : '…'} – ${_to != null ? DateFormat('dd MMM').format(_to!) : '…'}'
                          : 'Date range',
                    ),
                    onPressed: _pickDateRange,
                  ),

                  if (_from != null || _to != null) ...[
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar : const Icon(Icons.close_rounded, size: 14),
                      label  : const Text('Clear dates'),
                      onPressed: () => setState(() {
                        _from = null;
                        _to = null;
                        _visibleCount = _pageSize;
                      }),
                    ),
                  ],

                  const SizedBox(width: 10),

                  // Sort
                  PopupMenuButton<String>(
                    tooltip     : 'Sort',
                    initialValue: _sort,
                    onSelected  : (v) => setState(() {
                      _sort = v;
                      _visibleCount = _pageSize;
                    }),
                    child: Chip(
                      avatar: const Icon(Icons.sort_rounded, size: 16),
                      label : const Text('Sort'),
                    ),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'date_desc',   child: Text('Newest first')),
                      PopupMenuItem(value: 'date_asc',    child: Text('Oldest first')),
                      PopupMenuItem(value: 'amount_desc', child: Text('Highest amount')),
                      PopupMenuItem(value: 'amount_asc',  child: Text('Lowest amount')),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // ── Transactions ─────────────────────────────────────────────
          if (filtered.isEmpty)
            FinoraStaggerItem(
              index: 8,
              child: GlassCard(
                tint   : isDark ? AppColors.darkBalanceTint : AppColors.balanceTint,
                padding: const EdgeInsets.all(24),
                child  : Column(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 40, color: tokens.textMuted),
                    const SizedBox(height: 10),
                    Text(
                      allTxns.any((t) => t.accountId == widget.accountId)
                          ? 'No transactions match your filters.'
                          : 'No transactions linked to this account.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: tokens.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            for (var i = 0; i < paged.length; i++)
              FinoraStaggerItem(
                index: (8 + i).clamp(8, 12),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child  : _TransactionTile(
                    tx          : paged[i],
                    categoryName: categoryNames[paged[i].categoryId] ?? 'Uncategorised',
                    currencyCode: account.currency,
                    tint        : tint,
                    onTap       : () => _openDetails(paged[i]),
                    onEdit      : () => _openEdit(paged[i]),
                  ),
                ),
              ),
            if (filtered.length > paged.length)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _visibleCount += _pageSize),
                  icon : const Icon(Icons.expand_more_rounded),
                  label: Text(
                    'Load more (${filtered.length - paged.length} remaining)',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _openDetails(TransactionModel tx) {
    final isIncome = tx.type.toLowerCase() == 'income';
    final expenseState = ref.read(expenseProvider).asData?.value;

    if (isIncome) {
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => IncomeTransactionDetailsScreen(transaction: tx)));
    } else {
      final cat = expenseState?.categoryById(tx.categoryId);
      if (cat == null) return;
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ExpenseTransactionDetailsScreen(
              transaction: tx, category: cat)));
    }
  }

  void _openEdit(TransactionModel tx) {
    final isIncome = tx.type.toLowerCase() == 'income';
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => isIncome
          ? AddIncomeScreen(transaction: tx)
          : AddExpenseScreen(transaction: tx),
    ));
  }
}

// ── Balance stat ──────────────────────────────────────────────────────────────

class _BalanceStat extends StatelessWidget {
  const _BalanceStat({
    required this.label,
    required this.valueMinorUnits,
    required this.color,
    this.currencyCode,
    this.icon,
    this.large = false,
  });

  final String   label;
  final int      valueMinorUnits;
  final Color    color;
  final String?  currencyCode;
  final IconData? icon;
  final bool     large;

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;
    final formatted = CurrencyFormatter.formatMinorUnits(
      valueMinorUnits,
      compact: !large,
      code: currencyCode,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: tokens.textMuted),
              const SizedBox(width: 4),
            ],
            Text(label, style: theme.textTheme.labelSmall
                ?.copyWith(color: tokens.textSecondary)),
          ],
        ),
        const SizedBox(height: 2),
        if (currencyCode == null || currencyCode == CurrencyFormatter.currencyCode)
          FinoraAnimatedNumber(
            value  : valueMinorUnits / 100,
            compact: true,
            style  : (large ? theme.textTheme.titleLarge : theme.textTheme.titleSmall)!
                .copyWith(fontWeight: FontWeight.w800, color: color),
          )
        else
          Text(
            formatted,
            style: (large ? theme.textTheme.titleLarge : theme.textTheme.titleSmall)!
                .copyWith(fontWeight: FontWeight.w800, color: color),
          ),
      ],
    );
  }
}

// ── Info chip ─────────────────────────────────────────────────────────────────

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String   label, value;

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color : tokens.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: tokens.textSecondary),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall
                    ?.copyWith(color: tokens.textMuted)),
                Text(value,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Detail row ────────────────────────────────────────────────────────────────

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: theme.textTheme.bodySmall
                ?.copyWith(color: tokens.textSecondary)),
          ),
          Expanded(
            flex: 3,
            child: Text(value,
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

// ── Transaction tile ──────────────────────────────────────────────────────────

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.tx,
    required this.categoryName,
    required this.currencyCode,
    required this.tint,
    required this.onTap,
    required this.onEdit,
  });
  final TransactionModel tx;
  final String           categoryName;
  final String           currencyCode;
  final Color            tint;
  final VoidCallback     onTap;
  final VoidCallback     onEdit;

  @override
  Widget build(BuildContext context) {
    final theme    = Theme.of(context);
    final tokens   = context.finora;
    final isIncome = tx.type.toLowerCase() == 'income';
    final typeColor = isIncome ? AppColors.income : AppColors.expense;

    return GlassCard(
      tint  : tint.withValues(alpha: 0.08),
      onTap : onTap,
      padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
      child : Row(
        children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: typeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
              size : 18,
              color: typeColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(tx.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: typeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isIncome ? 'Income' : 'Expense',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: typeColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '$categoryName · ${UserDateFormatter.format(tx.date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isIncome ? '+' : '-'}${CurrencyFormatter.formatMinorUnits(tx.amountMinorUnits, code: currencyCode)}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color     : typeColor,
            ),
          ),
          PopupMenuButton<String>(
            padding  : EdgeInsets.zero,
            iconSize : 18,
            onSelected: (v) { if (v == 'edit') onEdit(); },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Chart legend ──────────────────────────────────────────────────────────────

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});
  final Color  color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 8, height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}
