import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_extensions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../features/accounts/providers/account_provider.dart';
import '../../models/account_model.dart';
import 'glass_card.dart';
import 'glass_sheet.dart';

/// Displays a bottom sheet listing all active (non-archived) accounts
/// belonging to the authenticated user. Returns the selected [AccountModel].
///
/// Usage:
/// ```dart
/// final account = await AccountSelectorSheet.show(context);
/// ```
class AccountSelectorSheet extends ConsumerWidget {
  const AccountSelectorSheet._({required this.label});

  final String label;

  /// Opens the sheet and returns the account the user tapped, or null if
  /// they dismissed without selecting.
  static Future<AccountModel?> show(
    BuildContext context, {
    String label = 'Select account',
    AccountModel? current,
  }) => showModalBottomSheet<AccountModel>(
    context           : context,
    isScrollControlled: true,
    useSafeArea       : true,
    backgroundColor   : Colors.transparent,
    builder: (_) => UncontrolledProviderScope(
      container: ProviderScope.containerOf(context, listen: false),
      child: _AccountSelectorSheetContent(
        label  : label,
        current: current,
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => const SizedBox.shrink();
}

class _AccountSelectorSheetContent extends ConsumerWidget {
  const _AccountSelectorSheetContent({required this.label, this.current});

  final String       label;
  final AccountModel? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme    = Theme.of(context);
    final tokens   = context.finora;
    final isDark   = theme.brightness == Brightness.dark;
    final repo     = ref.read(accountRepositoryProvider);

    final activeAccounts = ref
        .watch(accountProvider)
        .asData
        ?.value
        .active   // non-archived, non-deleted
        ?? const <AccountModel>[];

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
      child  : SizedBox(
        // Caps at ~70 % of screen height so it never covers the keyboard.
        height: MediaQuery.sizeOf(context).height * 0.70,
        child : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 14),
              child  : Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip  : 'Close',
                    icon     : const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: tokens.divider),

            // ── Account list ──────────────────────────────────────
            Expanded(
              child: activeAccounts.isEmpty
                  ? _EmptyState(isDark: isDark)
                  : ListView.separated(
                      padding        : const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount      : activeAccounts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder    : (ctx, i) {
                        final account = activeAccounts[i];
                        final summary = repo.balanceSummary(account);
                        final isSelected = current?.id == account.id;
                        final tint = account.displayColor;

                        return GlassCard(
                          tint  : isSelected
                              ? tint.withValues(alpha: isDark ? 0.18 : 0.14)
                              : tint.withValues(alpha: isDark ? 0.06 : 0.07),
                          onTap : () => Navigator.of(context).pop(account),
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          child : Row(
                            children: [
                              // Icon
                              Container(
                                width : 44, height: 44,
                                decoration: BoxDecoration(
                                  color       : tint.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  account.accountType.icon,
                                  color: tint, size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Name + subtitle
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      account.accountName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(fontWeight: FontWeight.w800),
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
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                          color: tokens.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Balance + selected check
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

                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                Icon(Icons.check_circle_rounded,
                                    color: AppColors.income, size: 20),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final tokens = context.finora;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child  : Column(
          mainAxisSize: MainAxisSize.min,
          children    : [
            Icon(Icons.account_balance_wallet_outlined,
                size: 48, color: tokens.textMuted),
            const SizedBox(height: 14),
            Text('No accounts yet.',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              'Add an account from the Accounts tab before recording transactions.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: tokens.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared form field for choosing an account via [AccountSelectorSheet].
class AccountSelectorField extends StatelessWidget {
  const AccountSelectorField({
    required this.account,
    required this.label,
    required this.hasError,
    required this.enabled,
    required this.onTap,
    this.balanceMinorUnits,
    this.snapshotName,
    this.isLegacyUnassigned = false,
    super.key,
  });

  final AccountModel? account;
  final String label;
  final bool hasError;
  final bool enabled;
  final VoidCallback onTap;
  final int? balanceMinorUnits;
  final String? snapshotName;
  final bool isLegacyUnassigned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final tint = account?.displayColor ?? AppColors.balance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasError ? AppColors.error : tokens.border,
                width: hasError ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                if (account != null) ...[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      account!.accountType.icon,
                      color: tint,
                      size: 19,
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
                              child: Text(
                                account!.accountName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (account!.isArchived) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.surface2,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: tokens.border),
                                ),
                                child: Text(
                                  'Archived',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: tokens.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          [
                            account!.accountType.label,
                            if (account!.institutionName.isNotEmpty)
                              account!.institutionName,
                            if (account!.maskedAccountNumber != null)
                              account!.maskedAccountNumber!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (balanceMinorUnits != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      CurrencyFormatter.formatMinorUnits(
                        balanceMinorUnits!,
                        compact: true,
                        code: account!.currency,
                      ),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ] else if (snapshotName != null && snapshotName!.isNotEmpty) ...[
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    color: tokens.textSecondary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          snapshotName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Historical account · tap to reassign',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (isLegacyUnassigned) ...[
                  Icon(
                    Icons.history_rounded,
                    color: tokens.textMuted,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unassigned (legacy)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Tap to associate an account',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    color: hasError ? AppColors.error : tokens.textMuted,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: hasError ? AppColors.error : tokens.textMuted,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: tokens.textMuted, size: 20),
              ],
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              'Select an account.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
