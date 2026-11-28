import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/account_model.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/finora_animated_number.dart';
import '../../../shared/widgets/finora_stagger.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/income_provider.dart';
import '../repositories/income_repository.dart';
import '../widgets/income_category_editor.dart';
import '../widgets/income_icons.dart';
import '../widgets/income_transaction_tile.dart';
import 'add_income_screen.dart';
import 'income_category_details_screen.dart';
import 'income_history_screen.dart';
import 'income_transaction_details_screen.dart';

class IncomeScreen extends ConsumerWidget {
  const IncomeScreen({super.key});

  Future<void> _addCategory(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSheet(
        child: IncomeCategoryEditor(
          onSave: (name, icon, color) => ref
              .read(incomeProvider.notifier)
              .createCategory(name: name, iconCodePoint: icon, colorValue: color),
        ),
      ),
    );
  }

  Future<void> _editCategory(BuildContext context, WidgetRef ref, CategoryModel category) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSheet(
        child: IncomeCategoryEditor(
          category: category,
          onSave: (name, icon, color) => ref
              .read(incomeProvider.notifier)
              .updateCategory(CategoryModel(
                id: category.id, userId: category.userId,
                name: name, iconCodePoint: icon, colorValue: color,
                createdAt: category.createdAt,
                isDefault: category.isDefault, defaultKey: category.defaultKey,
              )),
        ),
      ),
    );
  }

  Future<void> _deleteCategory(
    BuildContext context, WidgetRef ref, IncomeState state, CategoryModel category,
  ) async {
    if (category.isDefault) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Default categories cannot be deleted.')));
      return;
    }
    final others = state.categories.where((c) => c.id != category.id).toList();
    if (others.isEmpty) return;
    var targetId = others.firstWhere(
      (c) => c.isDefault && c.name == 'Other Income', orElse: () => others.first).id;
    final count = state.transactionsForCategory(category.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          icon: const Icon(Icons.folder_delete_rounded, color: AppColors.primaryCoral),
          title: Text('Delete ${category.name}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(count == 0
                ? 'This category has no transactions.'
                : '$count transaction${count == 1 ? '' : 's'} will be moved, not deleted.'),
              if (count > 0) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: targetId,
                  decoration: const InputDecoration(labelText: 'Move transactions to'),
                  items: [for (final c in others) DropdownMenuItem(value: c.id, child: Text(c.name))],
                  onChanged: (v) => setState(() => targetId = v ?? targetId),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: const Text('Move & delete')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    await ref.read(incomeProvider.notifier).deleteCategoryAndMoveTransactions(
      categoryId: category.id, targetCategoryId: targetId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Category deleted; transactions preserved.')));
    }
  }

  Future<void> _deleteTransaction(
    BuildContext context, WidgetRef ref, TransactionModel tx,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
        title: const Text('Delete income?'),
        content: const Text('Are you sure you want to delete this income transaction?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(incomeProvider.notifier).deleteTransaction(tx.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Income transaction deleted.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(incomeProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _ErrorView(error: e.toString(),
          onRetry: () => ref.read(incomeProvider.notifier).refresh()),
      data: (state) => _IncomeBody(
        state: state,
        onAddCategory: () => _addCategory(context, ref),
        onEditCategory: (c) => _editCategory(context, ref, c),
        onDeleteCategory: (c) => _deleteCategory(context, ref, state, c),
        onDeleteTransaction: (t) => _deleteTransaction(context, ref, t),
        onRefresh: () => ref.read(incomeProvider.notifier).refresh(),
      ),
    );
  }
}

// ── Main body ─────────────────────────────────────────────────────────────────

class _IncomeBody extends ConsumerStatefulWidget {
  const _IncomeBody({
    required this.state,
    required this.onAddCategory,
    required this.onEditCategory,
    required this.onDeleteCategory,
    required this.onDeleteTransaction,
    required this.onRefresh,
  });

  final IncomeState state;
  final VoidCallback onAddCategory;
  final ValueChanged<CategoryModel> onEditCategory;
  final ValueChanged<CategoryModel> onDeleteCategory;
  final ValueChanged<TransactionModel> onDeleteTransaction;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_IncomeBody> createState() => _IncomeBodyState();
}

class _IncomeBodyState extends ConsumerState<_IncomeBody> {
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

    // If the previously selected account was deleted, reset to All accounts.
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

    final monthIncome = filteredTx
            .where((t) => t.date.year == now.year && t.date.month == now.month)
            .fold<int>(0, (s, t) => s + t.amountMinorUnits) /
        100;
    final lifetime =
        filteredTx.fold<int>(0, (s, t) => s + t.amountMinorUnits) / 100;
    final txCount = filteredTx.length;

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

    final width   = MediaQuery.sizeOf(context).width;
    final columns = width >= 900 ? 4 : width >= 600 ? 3 : 2;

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
                                Text('My Income',
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                                const SizedBox(height: 2),
                                Text('Manage your income sources.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary)),
                              ],
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: () => Navigator.of(context).push<bool>(
                              MaterialPageRoute(builder: (_) => const IncomeHistoryScreen())),
                            tooltip: 'Search income history',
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
                                    ? AppColors.darkIncomeTint
                                    : AppColors.incomeTint,
                                checkmarkColor: AppColors.income,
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
                                      ? AppColors.darkIncomeTint
                                      : AppColors.incomeTint,
                                  checkmarkColor: AppColors.income,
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
                                    ? AppColors.darkIncomeTint
                                    : AppColors.incomeTint,
                                checkmarkColor: AppColors.income,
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
                              color: AppColors.income.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.calendar_month_rounded,
                                size: 15, color: AppColors.income),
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
                        tint: isDark ? AppColors.darkIncomeTint : AppColors.incomeTint,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40, height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.income.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.south_west_rounded,
                                      color: AppColors.income, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Total income',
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
                              value: monthIncome,
                              style: theme.textTheme.headlineMedium!.copyWith(
                                fontWeight: FontWeight.w800, letterSpacing: -1),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                _StatChip(
                                  icon: Icons.account_balance_wallet_outlined,
                                  label: 'Lifetime',
                                  value: CurrencyFormatter.inr(lifetime, compact: true),
                                ),
                                const SizedBox(width: 10),
                                _StatChip(
                                  icon: Icons.receipt_long_rounded,
                                  label: 'Transactions',
                                  value: '$txCount',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // ── Account-wise income totals ────────────────────
                    if (accounts.isNotEmpty) ...[
                      FinoraStaggerItem(
                        index: 2,
                        child: Text(
                          'Income by Account',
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
                                              color: AppColors.income,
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
                            child: Text('Income Categories',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          ),
                          TextButton.icon(
                            onPressed: widget.onAddCategory,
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
                                  child: _CategoryCard(
                                    category: cat,
                                    amount: totalForCat(cat.id) / 100,
                                    count: txForCat(cat.id).length,
                                    lastDate: lastDateForCat(cat.id),
                                    onTap: () => Navigator.of(context).push<bool>(
                                      MaterialPageRoute(builder: (_) =>
                                        IncomeCategoryDetailsScreen(categoryId: cat.id))),
                                    onEdit: () => widget.onEditCategory(cat),
                                    onDelete: () => widget.onDeleteCategory(cat),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Recent header ──────────────────────────────────
                    FinoraStaggerItem(
                      index: 4,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Recent Income',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push<bool>(
                              MaterialPageRoute(builder: (_) => const IncomeHistoryScreen())),
                            child: const Text('View all'),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ── Recent transactions ────────────────────────────
                    if (filteredTx.isEmpty)
                      FinoraStaggerItem(
                        index: 5,
                        child: GlassCard(
                          tint: isDark ? AppColors.darkIncomeTint : AppColors.incomeTint,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Container(
                                width: 56, height: 56,
                                decoration: BoxDecoration(
                                  color: AppColors.income.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Icon(Icons.savings_rounded,
                                    color: AppColors.income, size: 28),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _selectedAccountId == null
                                    ? 'No income recorded yet.'
                                    : 'No income for this account.',
                                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              Text('Start tracking your income and take control of your finances.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary)),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () => Navigator.of(context).push<bool>(
                                  MaterialPageRoute(builder: (_) => const AddIncomeScreen())),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Add your first income'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < filteredTx.take(5).length; i++)
                        if (state.categoryById(filteredTx[i].categoryId) != null)
                          FinoraStaggerItem(
                            index: 5 + i,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: IncomeTransactionTile(
                                transaction: filteredTx[i],
                                category: state.categoryById(filteredTx[i].categoryId)!,
                                accountName: accountById[filteredTx[i].accountId]?.accountName,
                                onTap: () => Navigator.of(context).push<bool>(
                                  MaterialPageRoute(builder: (_) =>
                                    IncomeTransactionDetailsScreen(transaction: filteredTx[i]))),
                                onEdit: () => Navigator.of(context).push<bool>(
                                  MaterialPageRoute(builder: (_) =>
                                    AddIncomeScreen(transaction: filteredTx[i]))),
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
            right: 20,
            bottom: 14,
            child: GlassButton(
              expand: false,
              height: 52,
              label: const Text('Add income'),
              leading: const Icon(Icons.add_rounded),
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const AddIncomeScreen())),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Category card ─────────────────────────────────────────────────────────────

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.amount,
    required this.count,
    required this.lastDate,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });
  final CategoryModel category;
  final double   amount;
  final int      count;
  final DateTime? lastDate;
  final VoidCallback onTap, onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint  = Color(category.colorValue);
    return GlassCard(
      tint   : tint.withValues(alpha: 0.14),
      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
      radius : AppTheme.radiusCard,
      onTap  : onTap,
      child  : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(IncomeIcons.resolve(category.iconCodePoint),
                    size: 18, color: tint),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                tooltip: 'Category actions',
                padding: EdgeInsets.zero,
                iconSize: 18,
                onSelected: (v) { if (v == 'edit') onEdit(); if (v == 'delete') onDelete(); },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  if (!category.isDefault)
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(category.name,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          FittedBox(
            alignment: Alignment.centerLeft, fit: BoxFit.scaleDown,
            child: Text(CurrencyFormatter.inr(amount, compact: true),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(
            lastDate == null ? '$count transactions'
              : '$count · ${UserDateFormatter.format(lastDate!)}',
            maxLines: 1,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// ── Stat chip ─────────────────────────────────────────────────────────────────

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String   label, value;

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
            Icon(icon, size: 15, color: tokens.textSecondary),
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

// ── Error view ────────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.error),
          const SizedBox(height: 14),
          Text('Income could not be loaded',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
        ],
      ),
    ),
  );
}
