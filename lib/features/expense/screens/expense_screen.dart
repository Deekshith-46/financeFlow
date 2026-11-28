import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/finora_animated_number.dart';
import '../../../shared/widgets/finora_stagger.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/expense_provider.dart';
import '../repositories/expense_repository.dart';
import '../widgets/expense_category_card.dart';
import '../widgets/expense_transaction_tile.dart';
import 'add_expense_screen.dart';
import 'expense_category_details_screen.dart';
import 'expense_transaction_details_screen.dart';
import 'expense_transaction_history_screen.dart';

class ExpenseScreen extends ConsumerWidget {
  const ExpenseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(expenseProvider).when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.error),
              const SizedBox(height: 14),
              Text('Could not load expenses', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => ref.read(expenseProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (state) => _ExpenseBody(
        state: state,
        onRefresh: () => ref.read(expenseProvider.notifier).refresh(),
        onDeleteTransaction: (tx) async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
              title: const Text('Delete expense?'),
              content: const Text('This action cannot be undone.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
              ],
            ),
          );
          if (ok != true) return;
          await ref.read(expenseProvider.notifier).deleteTransaction(tx.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Expense deleted.')));
          }
        },
      ),
    );
  }
}

class _ExpenseBody extends ConsumerStatefulWidget {
  const _ExpenseBody({
    required this.state,
    required this.onRefresh,
    required this.onDeleteTransaction,
  });

  final ExpenseState state;
  final Future<void> Function() onRefresh;
  final ValueChanged<dynamic> onDeleteTransaction;

  @override
  ConsumerState<_ExpenseBody> createState() => _ExpenseBodyState();
}

class _ExpenseBodyState extends ConsumerState<_ExpenseBody> {
  static const String _unassignedKey = '__unassigned__';
  String? _selectedAccountId;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme  = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final now    = DateTime.now();

    final accounts = ref.watch(accountProvider).asData?.value.accounts ??
        const <AccountModel>[];
    final accountById = <String, AccountModel>{
      for (final a in accounts) a.id: a,
    };
    final selectedAccount = _selectedAccountId == null ||
            _selectedAccountId == _unassignedKey
        ? null
        : accountById[_selectedAccountId];

    if (_selectedAccountId != null &&
        _selectedAccountId != _unassignedKey &&
        selectedAccount == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _selectedAccountId = null);
      });
    }

    final hasUnassigned = state.transactions.any((t) => !t.hasAccount);
    final filteredTx = state.transactions.where((t) {
      if (_selectedAccountId == null) return true;
      if (_selectedAccountId == _unassignedKey) return !t.hasAccount;
      return t.accountId == _selectedAccountId ||
          (selectedAccount != null &&
              t.accountClientId == selectedAccount.stableClientId);
    }).toList(growable: false);

    final monthTotal = filteredTx
            .where((t) => t.date.year == now.year && t.date.month == now.month)
            .fold<int>(0, (s, t) => s + t.amountMinorUnits) /
        100;
    final lifetime =
        filteredTx.fold<int>(0, (s, t) => s + t.amountMinorUnits) / 100;
    final txCount = filteredTx.length;
    final avgDaily = txCount == 0
        ? 0.0
        : lifetime /
            DateTime.now().difference(DateTime(now.year, 1, 1)).inDays.clamp(1, 365);

    int totalForCat(String categoryId) => filteredTx
        .where((t) => t.categoryId == categoryId)
        .fold<int>(0, (s, t) => s + t.amountMinorUnits);

    List<TransactionModel> txForCat(String categoryId) => filteredTx
        .where((t) => t.categoryId == categoryId)
        .toList(growable: false);

    DateTime? lastDateForCat(String categoryId) {
      final matches = txForCat(categoryId);
      return matches.isEmpty ? null : matches.first.date;
    }

    final monthBars = List.generate(6, (i) {
      final m   = DateTime(now.year, now.month - 5 + i);
      final val = filteredTx
          .where((t) => t.date.year == m.year && t.date.month == m.month)
          .fold<int>(0, (s, t) => s + t.amountMinorUnits);
      return (DateFormat('MMM').format(m), val / 100);
    });

    final columns = MediaQuery.sizeOf(context).width >= 600 ? 3 : 2;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
                  sliver: SliverList.list(children: [

                    // ── Header ─────────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 14, 0, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('My Expenses',
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                                const SizedBox(height: 2),
                                Text('Track where your money goes.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary)),
                              ],
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const ExpenseTransactionHistoryScreen())),
                            tooltip: 'Search expense history',
                            icon: const Icon(Icons.search_rounded),
                          ),
                        ],
                      ).animate().fadeIn(duration: 350.ms).slideY(begin: -0.04),
                    ),

                    const SizedBox(height: 14),

                    // ── Account filter bar ──────────────────────────────
                    if (accounts.isNotEmpty || hasUnassigned) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: const Text('All accounts'),
                                selected: _selectedAccountId == null,
                                onSelected: (_) =>
                                    setState(() => _selectedAccountId = null),
                                selectedColor: isDark
                                    ? AppColors.darkExpenseTint
                                    : AppColors.expenseTint,
                                checkmarkColor: AppColors.expense,
                              ),
                            ),
                            for (final acc in accounts)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  avatar: Icon(
                                    acc.accountType.icon,
                                    size: 16,
                                    color: acc.displayColor,
                                  ),
                                  label: Text(
                                    acc.isArchived
                                        ? '${acc.accountName} (Archived)'
                                        : acc.accountName,
                                  ),
                                  selected: _selectedAccountId == acc.id,
                                  onSelected: (_) => setState(
                                    () => _selectedAccountId = acc.id,
                                  ),
                                  selectedColor: isDark
                                      ? AppColors.darkExpenseTint
                                      : AppColors.expenseTint,
                                  checkmarkColor: AppColors.expense,
                                ),
                              ),
                            if (hasUnassigned)
                              FilterChip(
                                label: const Text('Unassigned'),
                                selected: _selectedAccountId == _unassignedKey,
                                onSelected: (_) => setState(
                                  () => _selectedAccountId = _unassignedKey,
                                ),
                                selectedColor: isDark
                                    ? AppColors.darkExpenseTint
                                    : AppColors.expenseTint,
                                checkmarkColor: AppColors.expense,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ] else
                      const SizedBox(height: 6),

                    // ── Period row ─────────────────────────────────────
                    FinoraStaggerItem(
                      index: 0,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.expense.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.calendar_month_rounded,
                                size: 15, color: AppColors.expense),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _selectedAccountId == null
                                ? DateFormat('MMMM yyyy').format(now)
                                : _selectedAccountId == _unassignedKey
                                    ? '${DateFormat('MMMM yyyy').format(now)} · Unassigned'
                                    : '${DateFormat('MMMM yyyy').format(now)} · ${selectedAccount?.accountName ?? ''}',
                            style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const Spacer(),
                          Text('$txCount transactions',
                            style: theme.textTheme.labelMedium?.copyWith(color: tokens.textMuted)),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // ── Summary card ───────────────────────────────────
                    FinoraStaggerItem(
                      index: 1,
                      child: GlassCard(
                        tint: isDark ? AppColors.darkExpenseTint : AppColors.expenseTint,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40, height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.expense.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.north_east_rounded,
                                      color: AppColors.expense, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Total expenses',
                                        style: theme.textTheme.labelMedium?.copyWith(
                                          color: tokens.textSecondary)),
                                      Text(
                                        selectedAccount != null
                                            ? selectedAccount.accountName
                                            : _selectedAccountId == _unassignedKey
                                                ? 'Unassigned (legacy)'
                                                : DateFormat('MMMM yyyy').format(now),
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            FinoraAnimatedNumber(
                              value: monthTotal,
                              style: theme.textTheme.headlineMedium!.copyWith(
                                fontWeight: FontWeight.w800, letterSpacing: -1,
                                color: AppColors.expense,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                _StatChip(
                                  icon: Icons.account_balance_wallet_outlined,
                                  label: 'Lifetime',
                                  value: CurrencyFormatter.inr(lifetime, compact: true),
                                  color: AppColors.expense,
                                ),
                                const SizedBox(width: 10),
                                _StatChip(
                                  icon: Icons.trending_down_rounded,
                                  label: 'Daily avg',
                                  value: CurrencyFormatter.inr(avgDaily, compact: true),
                                  color: AppColors.expense,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // ── Account-wise expense totals ───────────────────
                    if (accounts.isNotEmpty) ...[
                      FinoraStaggerItem(
                        index: 2,
                        child: Text(
                          'Expenses by Account',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final acc in accounts)
                              Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: GlassCard(
                                  tint: acc.displayColor.withValues(alpha: 0.10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  onTap: () => setState(
                                    () => _selectedAccountId = acc.id,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        acc.accountName,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        CurrencyFormatter.formatMinorUnits(
                                          state.transactions
                                              .where((t) =>
                                                  t.accountId == acc.id ||
                                                  t.accountClientId ==
                                                      acc.stableClientId)
                                              .fold<int>(
                                                0,
                                                (s, t) =>
                                                    s + t.amountMinorUnits,
                                              ),
                                          compact: true,
                                          code: acc.currency,
                                        ),
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: AppColors.expense,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // ── Categories header ──────────────────────────────
                    FinoraStaggerItem(
                      index: 2,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Expense Categories',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          ),
                          TextButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const AddExpenseScreen())),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text('Add'),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ── Category grid ──────────────────────────────────
                    FinoraStaggerItem(
                      index: 3,
                      child: LayoutBuilder(
                        builder: (ctx, constraints) {
                          const gap = 10.0;
                          final w = (constraints.maxWidth - gap * (columns - 1)) / columns;
                          return Wrap(
                            spacing: gap, runSpacing: gap,
                            children: [
                              for (final cat in state.categories)
                                SizedBox(
                                  width: w,
                                  child: ExpenseCategoryCard(
                                    category: cat,
                                    amount: totalForCat(cat.id) / 100,
                                    count: txForCat(cat.id).length,
                                    lastTransactionDate: lastDateForCat(cat.id),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) =>
                                        ExpenseCategoryDetailsScreen(categoryId: cat.id))),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Monthly trend header ───────────────────────────
                    FinoraStaggerItem(
                      index: 4,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Monthly trend',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          ),
                          Text('Last 6 months',
                            style: theme.textTheme.labelMedium?.copyWith(color: tokens.textMuted)),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // ── Bar chart ──────────────────────────────────────
                    FinoraStaggerItem(
                      index: 5,
                      child: GlassCard(
                        padding: const EdgeInsets.fromLTRB(12, 16, 14, 12),
                        child: SizedBox(
                          height: 160,
                          child: BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              maxY: (monthBars.map((e) => e.$2).fold<double>(0, (m, v) => m > v ? m : v) * 1.25).clamp(1, 999999999),
                              barTouchData: BarTouchData(enabled: false),
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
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
                                        style: theme.textTheme.labelSmall?.copyWith(fontSize: 10)),
                                    ),
                                  ),
                                ),
                              ),
                              barGroups: List.generate(monthBars.length, (i) =>
                                BarChartGroupData(x: i, barRods: [
                                  BarChartRodData(
                                    toY: monthBars[i].$2, width: 14,
                                    color: tokens.chartExpense,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                  ),
                                ]),
                              ),
                            ),
                            duration: AppTheme.medium,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Recent header ──────────────────────────────────
                    FinoraStaggerItem(
                      index: 6,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Recent Expenses',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const ExpenseTransactionHistoryScreen())),
                            child: const Text('View all'),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ── Recent transactions ────────────────────────────
                    if (filteredTx.isEmpty)
                      FinoraStaggerItem(
                        index: 7,
                        child: GlassCard(
                          tint: isDark ? AppColors.darkExpenseTint : AppColors.expenseTint,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Container(
                                width: 56, height: 56,
                                decoration: BoxDecoration(
                                  color: AppColors.expense.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Icon(Icons.receipt_long_rounded,
                                    color: AppColors.expense, size: 28),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _selectedAccountId == null
                                    ? 'No expenses recorded yet.'
                                    : 'No expenses for this account.',
                                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Text('Start tracking your spending and understand where your money goes.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary)),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: isDark
                                      ? const Color(0xFF3E1626)
                                      : AppColors.expenseTint,
                                  foregroundColor: isDark
                                      ? AppColors.darkRosePink
                                      : AppColors.expense,
                                  side: BorderSide(
                                    color: AppColors.expense.withValues(
                                      alpha: isDark ? 0.45 : 0.35,
                                    ),
                                  ),
                                ),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => const AddExpenseScreen())),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Add your first expense'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < filteredTx.take(5).length; i++)
                        if (state.categoryById(filteredTx[i].categoryId) != null)
                          FinoraStaggerItem(
                            index: 7 + i,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: ExpenseTransactionTile(
                                transaction: filteredTx[i],
                                category: state.categoryById(filteredTx[i].categoryId)!,
                                accountName: accountById[filteredTx[i].accountId]?.accountName,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) =>
                                    ExpenseTransactionDetailsScreen(
                                      transaction: filteredTx[i],
                                      category: state.categoryById(filteredTx[i].categoryId)!,
                                    ))),
                                onEdit: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) =>
                                    AddExpenseScreen(transaction: filteredTx[i]))),
                                onDelete: () => widget.onDeleteTransaction(filteredTx[i]),
                              ),
                            ),
                          ),
                  ]),
                ),
              ],
            ),
          ),

          // ── FAB ────────────────────────────────────────────────────
          Positioned(
            right: 20, bottom: 14,
            child: GlassButton(
              expand: false, height: 52,
              gradientColors: isDark
                  ? const [Color(0xFF3E1626), AppColors.darkExpenseTint]
                  : const [AppColors.expenseTint, Color(0xFFFADAE7)],
              foregroundColor: isDark ? AppColors.darkRosePink : AppColors.expense,
              borderColor: AppColors.expense.withValues(alpha: isDark ? 0.45 : 0.35),
              shadowColor: AppColors.expense,
              label: const Text('Add expense'),
              leading: const Icon(Icons.add_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddExpenseScreen())),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Stat chip ─────────────────────────────────────────────────────────────────

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label,
    required this.value, required this.color});
  final IconData icon;
  final String   label, value;
  final Color    color;

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: tokens.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tokens.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                    style: theme.textTheme.labelSmall?.copyWith(color: tokens.textMuted)),
                  Text(value,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
