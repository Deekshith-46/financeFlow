import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/account_model.dart';
import '../../../shared/widgets/finora_animated_number.dart';
import '../../../shared/widgets/finora_stagger.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../providers/account_provider.dart';
import 'account_details_screen.dart';
import 'add_account_screen.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(accountProvider).when(
      loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 44, color: AppColors.error),
              const SizedBox(height: 14),
              Text('Could not load accounts',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () =>
                    ref.read(accountProvider.notifier).refresh(),
                icon : const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (state) => _AccountsBody(state: state),
    );
  }
}

// ── Main body ─────────────────────────────────────────────────────────────────

class _AccountsBody extends ConsumerStatefulWidget {
  const _AccountsBody({required this.state});
  final AccountState state;

  @override
  ConsumerState<_AccountsBody> createState() => _AccountsBodyState();
}

class _AccountsBodyState extends ConsumerState<_AccountsBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _onAdd() async {
    await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AddAccountScreen()));
    ref.read(accountProvider.notifier).refresh();
  }

  Future<void> _onEdit(AccountModel account) async {
    await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => AddAccountScreen(account: account)));
    ref.read(accountProvider.notifier).refresh();
  }

  Future<void> _onArchive(AccountModel account) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon   : const Icon(Icons.inventory_2_outlined, color: AppColors.warning),
        title  : const Text('Archive account?'),
        content: const Text(
          'The account and its transactions are preserved. '
          'It will no longer appear in active lists.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child    : const Text('Cancel')),
          FilledButton.tonal(
              onPressed: () => Navigator.pop(ctx, true),
              child    : const Text('Archive')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(accountProvider.notifier).archiveAccount(account.id);
  }

  Future<void> _onRestore(AccountModel account) async {
    await ref.read(accountProvider.notifier).restoreAccount(account.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account restored.')));
    }
  }

  Future<void> _onDelete(AccountModel account) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon   : const Icon(Icons.delete_forever_rounded, color: AppColors.error),
        title  : const Text('Delete account?'),
        content: const Text(
          'This permanently removes the account. '
          'Linked transactions are not deleted. '
          'This action cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child    : const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style    : FilledButton.styleFrom(
                  backgroundColor: AppColors.error),
              child: const Text('Delete permanently')),
        ],
      ),
    );
    if (ok != true) return;
    final deleted = await ref.read(accountProvider.notifier).deleteAccount(account.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleted
                ? 'Account deleted.'
                : 'Account has linked transactions and was archived instead to preserve history.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final repo   = ref.read(accountRepositoryProvider);
    final state  = widget.state;

    final currency       = CurrencyFormatter.currentCurrency.$1;
    final totalMinorUnits = repo.totalBalanceMinorUnits(currency: currency);
    final activeCount    = state.active.length;
    final archivedCount  = state.archived.length;
    final migrationEntries = repo.pendingMigrationReport();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          NestedScrollView(
            headerSliverBuilder: (ctx, _) => [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                sliver : SliverList.list(children: [

                  // ── Header ─────────────────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('My Accounts',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.6)),
                            const SizedBox(height: 2),
                            Text('Manage all your money sources.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary)),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip  : 'Add account',
                        onPressed: _onAdd,
                        icon     : const Icon(Icons.add_rounded),
                      ),
                    ],
                  ).animate()
                   .fadeIn(duration: 350.ms)
                   .slideY(begin: -0.04),

                  const SizedBox(height: 20),

                  // ── Total balance card ─────────────────────────────
                  FinoraStaggerItem(
                    index: 0,
                    child: GlassCard(
                      tint: isDark
                          ? AppColors.darkBalanceTint
                          : AppColors.balanceTint,
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total balance ($currency)',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                        color: tokens.textSecondary)),
                                const SizedBox(height: 6),
                                FinoraAnimatedNumber(
                                  value : totalMinorUnits / 100,
                                  style : theme.textTheme.headlineMedium!
                                      .copyWith(fontWeight: FontWeight.w800,
                                          letterSpacing: -1),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$activeCount active account${activeCount == 1 ? '' : 's'}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color: tokens.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 48, height: 48,
                            decoration: BoxDecoration(
                              color       : AppColors.balance.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.account_balance_wallet_rounded,
                              color: AppColors.balance, size: 24,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (migrationEntries.isNotEmpty) ...[
                    GlassCard(
                      tint: isDark
                          ? AppColors.darkSavingsTint
                          : AppColors.savingsTint,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                color: AppColors.warning,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Account balances updated to transaction-based',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Opening balances were backed up without creating fake income. '
                            'Record missing income transactions if you want to restore prior amounts:',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in migrationEntries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '${item.accountName}: '
                                '${CurrencyFormatter.formatMinorUnits(item.previousBalanceMinorUnits, code: item.currency)}'
                                ' -> '
                                '${CurrencyFormatter.formatMinorUnits(item.newBalanceMinorUnits, code: item.currency)}'
                                ' (${item.linkedTransactionCount} linked txns)',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => ref
                                  .read(accountProvider.notifier)
                                  .acknowledgeMigrationReport(),
                              child: const Text('Acknowledge'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ── Tab bar ────────────────────────────────────────
                  FinoraStaggerItem(
                    index: 1,
                    child: TabBar(
                      controller: _tab,
                      tabs: [
                        Tab(text: 'Active ($activeCount)'),
                        Tab(text: 'Archived ($archivedCount)'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),
                ]),
              ),
            ],
            body: TabBarView(
              controller: _tab,
              children: [
                // ── Active accounts ──────────────────────────────────
                _AccountList(
                  accounts : state.active,
                  emptyIcon: Icons.account_balance_wallet_outlined,
                  emptyText: 'No accounts yet.\nTap + to add your first account.',
                  onTap    : (a) => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => AccountDetailsScreen(accountId: a.id))),
                  onEdit   : _onEdit,
                  onArchive: _onArchive,
                  onDelete : _onDelete,
                ),

                // ── Archived accounts ────────────────────────────────
                _AccountList(
                  accounts  : state.archived,
                  emptyIcon : Icons.inventory_2_outlined,
                  emptyText : 'No archived accounts.',
                  onTap     : (a) => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => AccountDetailsScreen(accountId: a.id))),
                  onEdit    : _onEdit,
                  onRestore : _onRestore,
                  onDelete  : _onDelete,
                ),
              ],
            ),
          ),

          // ── FAB ────────────────────────────────────────────────────
          Positioned(
            right: 20, bottom: 14,
            child: GlassButton(
              expand : false, height: 52,
              label  : const Text('Add account'),
              leading: const Icon(Icons.add_rounded),
              onPressed: _onAdd,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Account list ─────────────────────────────────────────────────────────────

class _AccountList extends StatelessWidget {
  const _AccountList({
    required this.accounts,
    required this.emptyIcon,
    required this.emptyText,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onArchive,
    this.onRestore,
  });

  final List<AccountModel>          accounts;
  final IconData                    emptyIcon;
  final String                      emptyText;
  final ValueChanged<AccountModel>  onTap;
  final ValueChanged<AccountModel>  onEdit;
  final ValueChanged<AccountModel>  onDelete;
  final ValueChanged<AccountModel>? onArchive;
  final ValueChanged<AccountModel>? onRestore;

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;

    if (accounts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(emptyIcon, size: 48,
                  color: tokens.textMuted),
              const SizedBox(height: 14),
              Text(emptyText,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: tokens.textSecondary)),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding    : const EdgeInsets.fromLTRB(18, 4, 18, 110),
      itemCount  : accounts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) => FinoraStaggerItem(
        index: i,
        child: _AccountCard(
          account  : accounts[i],
          onTap    : () => onTap(accounts[i]),
          onEdit   : () => onEdit(accounts[i]),
          onArchive: onArchive == null ? null : () => onArchive!(accounts[i]),
          onRestore: onRestore == null ? null : () => onRestore!(accounts[i]),
          onDelete : () => onDelete(accounts[i]),
        ),
      ),
    );
  }
}

// ── Account card ──────────────────────────────────────────────────────────────

class _AccountCard extends ConsumerWidget {
  const _AccountCard({
    required this.account,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onArchive,
    this.onRestore,
  });

  final AccountModel account;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onArchive;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme    = Theme.of(context);
    final tokens   = context.finora;
    final isDark   = theme.brightness == Brightness.dark;
    final repo     = ref.read(accountRepositoryProvider);
    final summary  = repo.balanceSummary(account);
    final tintBase = account.displayColor;

    return GlassCard(
      tint  : tintBase.withValues(alpha: isDark ? 0.08 : 0.10),
      onTap : onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      child: Row(
        children: [
          // Icon badge
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color       : tintBase.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(account.accountType.icon,
                color: tintBase, size: 22),
          ),
          const SizedBox(width: 12),

          // Name + type + masked number
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        account.accountName,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (account.isArchived)
                      Container(
                        margin : const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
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
                const SizedBox(height: 2),
                Text(
                  [
                    account.accountType.label,
                    if (account.institutionName.isNotEmpty)
                      account.institutionName,
                    if (account.maskedAccountNumber != null)
                      account.maskedAccountNumber!,
                  ].join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Balance + menu
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CurrencyFormatter.formatMinorUnits(
                  summary.currentBalanceMinorUnits,
                  compact: true,
                  code: account.currency,
                ),
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                account.currency,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: tokens.textMuted),
              ),
            ],
          ),

          PopupMenuButton<String>(
            padding  : EdgeInsets.zero,
            iconSize : 20,
            tooltip  : 'Account actions',
            onSelected: (v) {
              if (v == 'edit')    onEdit();
              if (v == 'archive') onArchive?.call();
              if (v == 'restore') onRestore?.call();
              if (v == 'delete')  onDelete();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading : Icon(Icons.edit_rounded),
                    title   : Text('Edit'),
                    dense   : true,
                    contentPadding: EdgeInsets.zero,
                  )),
              if (onArchive != null)
                const PopupMenuItem(
                    value: 'archive',
                    child: ListTile(
                      leading : Icon(Icons.inventory_2_outlined),
                      title   : Text('Archive'),
                      dense   : true,
                      contentPadding: EdgeInsets.zero,
                    )),
              if (onRestore != null)
                const PopupMenuItem(
                    value: 'restore',
                    child: ListTile(
                      leading : Icon(Icons.unarchive_rounded),
                      title   : Text('Restore'),
                      dense   : true,
                      contentPadding: EdgeInsets.zero,
                    )),
              const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading : Icon(Icons.delete_outline_rounded,
                        color: AppColors.error),
                    title   : Text('Delete',
                        style: TextStyle(color: AppColors.error)),
                    dense   : true,
                    contentPadding: EdgeInsets.zero,
                  )),
            ],
          ),
        ],
      ),
    );
  }
}
