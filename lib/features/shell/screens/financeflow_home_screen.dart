import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/providers/theme_mode_provider.dart';
import '../../../core/services/database_service.dart';
import '../../../main.dart' show FinoraAppLockScope;
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../features/analytics/screens/analytics_screen.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/auth/screens/login_screen.dart';
import '../../../features/expense/providers/expense_provider.dart';
import '../../../features/expense/screens/expense_screen.dart';
import '../../../features/expense/screens/expense_transaction_details_screen.dart';
import '../../../features/income/providers/income_provider.dart';
import '../../../features/income/screens/income_screen.dart';
import '../../../features/income/screens/income_transaction_details_screen.dart';
import '../../../features/income/widgets/income_icons.dart';
import '../../../features/accounts/providers/account_provider.dart';
import '../../../features/accounts/screens/account_details_screen.dart';
import '../../../features/accounts/screens/accounts_screen.dart';
import '../../../features/profile/providers/app_lock_provider.dart';
import '../../../features/profile/screens/profile_screens.dart';
import '../../../features/sync/providers/sync_provider.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/financeflow_mark.dart';
import '../../../shared/widgets/finora_animated_number.dart';
import '../../../shared/widgets/finora_stagger.dart';
import '../../../shared/widgets/glass_card.dart';

class FinanceFlowHomeScreen extends ConsumerStatefulWidget {
  const FinanceFlowHomeScreen({super.key, this.initializationError});
  final Object? initializationError;

  @override
  ConsumerState<FinanceFlowHomeScreen> createState() =>
      _FinanceFlowHomeScreenState();
}

class _FinanceFlowHomeScreenState extends ConsumerState<FinanceFlowHomeScreen>
    with WidgetsBindingObserver {
  int     _selectedIndex    = 0;
  String? _checkedLockUserId;
  String? _activeUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (DatabaseService.isInitialized) {
      ref.read(syncCoordinatorProvider).startConnectivityMonitoring();
    }
    _restoreAppLock();
  }

  Future<void> _restoreAppLock() async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    _checkedLockUserId = userId;
    await ref.read(appLockProvider.notifier).syncForUser(userId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (DatabaseService.isInitialized) {
        ref.read(syncCoordinatorProvider).onResume();
      }
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(appLockProvider.notifier).onAppBackgrounded();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onNavTap(int index) {
    if (index == _selectedIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    final user    = session.asData?.value;

    if (user == null) {
      if (_activeUserId != null) {
        _activeUserId = null;
        if (DatabaseService.isInitialized) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(syncCoordinatorProvider).setActiveUser(null);
          });
        }
      }
      return session.isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : const LoginScreen();
    }

    if (_activeUserId != user.id) {
      _activeUserId  = user.id;
      _selectedIndex = 0;
      if (DatabaseService.isInitialized && user.cloudAccount) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final sync = ref.read(syncCoordinatorProvider);
            sync.startConnectivityMonitoring();
            sync.setActiveUser(user.id);
          }
        });
      }
      CurrencyFormatter.configure(code: user.currencyCode, locale: user.numberFormat);
      UserDateFormatter.configure(user.dateFormat);
      final savedMode = ThemeMode.values.firstWhere(
        (m) => m.name == user.themeMode,
        orElse: () => ThemeMode.system,
      );
      if (ref.read(themeModeProvider) != savedMode) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.read(themeModeProvider.notifier).setThemeMode(savedMode);
        });
      }
    }

    if (_checkedLockUserId != user.id) {
      _checkedLockUserId = user.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreAppLock());
    }

    final pages = <Widget>[
      _DashboardTab(user: user),
      const IncomeScreen(),
      const ExpenseScreen(),
      const AccountsScreen(),
      ProfileScreen(onLogout: _logout),
    ];

    final showLocalOverlay =
        !FinoraAppLockScope.isWrapped(context) &&
        ref.watch(appLockProvider).isLocked;

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(index: _selectedIndex, children: pages),
          if (showLocalOverlay)
            Positioned.fill(
              child: AppLockOverlay(
                userId    : user.id,
                onUnlocked: () {},
                onLogout  : _logout,
              ),
            ),
        ],
      ),
      bottomNavigationBar: showLocalOverlay
          ? null
          : _SolidNavBar(selectedIndex: _selectedIndex, onTap: _onNavTap),
    );
  }

  Future<void> _logout() async {
    try {
      await ref.read(appLockProvider.notifier).syncForUser(null);
      if (DatabaseService.isInitialized) {
        ref.read(syncCoordinatorProvider).setActiveUser(null);
      }
      await ref.read(authProvider.notifier).logout();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not sign out: $error')));
    }
  }
}

// ── Solid Navigation Bar ──────────────────────────────────────────────────────

class _SolidNavBar extends StatelessWidget {
  const _SolidNavBar({required this.selectedIndex, required this.onTap});

  final int              selectedIndex;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.space_dashboard_rounded, Icons.space_dashboard_outlined, 'Dashboard'),
    (Icons.south_west_rounded,      Icons.south_west_rounded,       'Income'),
    (Icons.north_east_rounded,      Icons.north_east_rounded,       'Expenses'),
    (Icons.account_balance_wallet_rounded, Icons.account_balance_wallet_outlined, 'Accounts'),
    (Icons.person_rounded,          Icons.person_outline_rounded,   'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    final isDark  = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Container(
        height    : 66,
        decoration: BoxDecoration(
          color       : tokens.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusNav),
          border      : Border.all(color: tokens.border),
          boxShadow   : [
            BoxShadow(
              color      : tokens.cardShadowColor
                  .withValues(alpha: tokens.cardShadowOpacity * 2),
              blurRadius : 20,
              offset     : const Offset(0, -4),
              spreadRadius: -2,
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: _NavItem(
                  icon       : _items[i].$1,
                  outlineIcon: _items[i].$2,
                  label      : _items[i].$3,
                  selected   : selectedIndex == i,
                  isDark     : isDark,
                  onTap      : () => onTap(i),
                ),
              ),
          ],
        ),
      ),
    ).animate()
     .slideY(begin: 0.5, end: 0, duration: AppTheme.medium, curve: AppTheme.bounceCurve)
     .fadeIn(duration: AppTheme.short);
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.outlineIcon,
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final IconData     icon;
  final IconData     outlineIcon;
  final String       label;
  final bool         selected;
  final bool         isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor   = isDark ? AppColors.darkPeach     : AppColors.primaryCoral;
    final inactiveColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final pillColor     = isDark
        ? AppColors.darkPeach.withValues(alpha: 0.14)
        : AppColors.tintPeach;

    return Semantics(
      button  : true,
      selected: selected,
      label   : label,
      child   : GestureDetector(
        onTap    : onTap,
        behavior : HitTestBehavior.opaque,
        child    : AnimatedContainer(
          duration  : AppTheme.short,
          curve     : AppTheme.entryCurve,
          margin    : const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          padding   : const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color       : selected ? pillColor : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: AppTheme.short,
                child   : Icon(
                  selected ? icon : outlineIcon,
                  key  : ValueKey(selected),
                  size : 22,
                  color: selected ? activeColor : inactiveColor,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: AppTheme.short,
                style   : TextStyle(
                  color     : selected ? activeColor : inactiveColor,
                  fontSize  : 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontFamily: 'Manrope',
                ),
                child: Text(label, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Dashboard Tab ─────────────────────────────────────────────────────────────

class _DashboardTab extends ConsumerStatefulWidget {
  const _DashboardTab({required this.user});
  final UserModel user;

  @override
  ConsumerState<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends ConsumerState<_DashboardTab> {
  bool _includeArchivedAccounts = false;

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final user    = widget.user;
    final theme   = Theme.of(context);
    final tokens  = context.finora;
    final isDark  = theme.brightness == Brightness.dark;
    final now     = DateTime.now();
    final income  = ref.watch(incomeProvider).asData?.value;
    final expense = ref.watch(expenseProvider).asData?.value;
    final accountState = ref.watch(accountProvider).asData?.value;

    final allAccounts = accountState?.accounts ?? const <AccountModel>[];
    final activeAccounts = accountState?.active ?? const <AccountModel>[];
    final archivedAccounts = accountState?.archived ?? const <AccountModel>[];
    final accountById = <String, AccountModel>{
      for (final a in allAccounts) a.id: a,
    };
    final visibleAccounts = _includeArchivedAccounts
        ? allAccounts
        : activeAccounts;

    final primaryCurrency = CurrencyFormatter.currencyCode;
    final accountRepo = allAccounts.isEmpty
        ? null
        : ref.read(accountRepositoryProvider);

    final monthlyIncome     = (income?.monthlyTotal()  ?? 0) / 100;
    final lifetimeMinor     = income?.totalMinorUnits   ?? 0;
    final totalExpMinor     = expense?.totalMinorUnits  ?? 0;
    final monthlyExpenses   = expense?.monthlyTotal()   ?? 0;

    // Combined available balance comes from active account balances
    // (opening + income + transfersIn - expenses - transfersOut + adjustments)
    // in compatible currency; archived accounts are excluded by default.
    final int availableBalanceMinor;
    if (accountRepo != null && allAccounts.isNotEmpty) {
      var sum = 0;
      for (final acc in visibleAccounts) {
        if (acc.currency.toUpperCase() == primaryCurrency.toUpperCase()) {
          sum += accountRepo.balanceSummary(acc).currentBalanceMinorUnits;
        }
      }
      availableBalanceMinor = sum;
    } else {
      availableBalanceMinor = lifetimeMinor - totalExpMinor;
    }
    final availableBalance = availableBalanceMinor / 100;
    final monthlySavings   = ((income?.monthlyTotal() ?? 0) - monthlyExpenses) / 100;

    // Other compatible currency balances (never mixed into primaryCurrency sum).
    final otherCurrencyTotals = <String, int>{};
    if (accountRepo != null) {
      for (final acc in visibleAccounts) {
        final code = acc.currency.toUpperCase();
        if (code == primaryCurrency.toUpperCase()) continue;
        otherCurrencyTotals[code] = (otherCurrencyTotals[code] ?? 0) +
            accountRepo.balanceSummary(acc).currentBalanceMinorUnits;
      }
    }

    final recentTransactions = <TransactionModel>[
      ...?income?.transactions,
      ...?expense?.transactions,
    ]..sort((a, b) => b.date.compareTo(a.date));

    // 6-month bar data
    final monthBars = List.generate(6, (i) {
      final m   = DateTime(now.year, now.month - 5 + i);
      final inc = income?.transactions
          .where((t) => t.date.year == m.year && t.date.month == m.month)
          .fold<int>(0, (s, t) => s + t.amountMinorUnits) ?? 0;
      final exp = (expense?.transactions ?? const [])
          .where((t) => t.date.year == m.year && t.date.month == m.month)
          .fold<int>(0, (s, t) => s + t.amountMinorUnits);
      return (DateFormat('MMM').format(m), inc / 100, exp / 100);
    });

    // Metric card configs: title, value, icon, light tint, dark tint, icon color
    final metrics = [
      ('Income · ${DateFormat('MMM').format(now)}',  monthlyIncome,
        Icons.south_west_rounded,    AppColors.incomeTint,  AppColors.darkIncomeTint,  AppColors.income),
      ('Available balance',          availableBalance,
        Icons.account_balance_wallet_rounded, AppColors.balanceTint, AppColors.darkBalanceTint, AppColors.balance),
      ('Total expenses',             totalExpMinor / 100,
        Icons.north_east_rounded,    AppColors.expenseTint, AppColors.darkExpenseTint, AppColors.expense),
      ('Monthly savings',            monthlySavings,
        Icons.savings_rounded,       AppColors.savingsTint, AppColors.darkSavingsTint, AppColors.savings),
    ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
        children: [
          // ── App bar row ────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 0),
            child: Row(
              children: [
                const FinanceFlowMark(size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_greeting,',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                      Text(
                        user.displayName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                ProfileAvatar(user: user, radius: 20),
              ],
            ).animate().fadeIn(duration: 350.ms).slideY(begin: -0.04),
          ),

          const SizedBox(height: 24),

          // ── Hero heading ───────────────────────────────────────────
          FinoraStaggerItem(
            index: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your money,',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight  : FontWeight.w800,
                    letterSpacing: -0.8,
                    height      : 1.1,
                  ),
                ),
                ShaderMask(
                  shaderCallback: (b) => const LinearGradient(
                    colors: [Color(0xFFFF8C6B), AppColors.primaryCoral],
                  ).createShader(b),
                  child: Text(
                    'in focus.',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight  : FontWeight.w800,
                      letterSpacing: -0.8,
                      height      : 1.1,
                      color       : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  UserDateFormatter.format(now),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── 2×2 metric grid ───────────────────────────────────────
          FinoraStaggerItem(
            index: 1,
            child: Column(
              children: [
                Row(children: [
                  Expanded(child: _MetricCard(
                    title    : metrics[0].$1, value: metrics[0].$2,
                    icon     : metrics[0].$3,
                    tint     : isDark ? metrics[0].$5 : metrics[0].$4,
                    iconColor: metrics[0].$6,
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: _MetricCard(
                    title    : metrics[1].$1, value: metrics[1].$2,
                    icon     : metrics[1].$3,
                    tint     : isDark ? metrics[1].$5 : metrics[1].$4,
                    iconColor: metrics[1].$6,
                  )),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _MetricCard(
                    title    : metrics[2].$1, value: metrics[2].$2,
                    icon     : metrics[2].$3,
                    tint     : isDark ? metrics[2].$5 : metrics[2].$4,
                    iconColor: metrics[2].$6,
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: _MetricCard(
                    title    : metrics[3].$1, value: metrics[3].$2,
                    icon     : metrics[3].$3,
                    tint     : isDark ? metrics[3].$5 : metrics[3].$4,
                    iconColor: metrics[3].$6,
                  )),
                ]),
              ],
            ),
          ),

          if (otherCurrencyTotals.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in otherCurrencyTotals.entries)
                  Chip(
                    avatar: const Icon(Icons.currency_exchange_rounded, size: 15),
                    label: Text(
                      '${entry.key}: ${CurrencyFormatter.formatMinorUnits(entry.value, code: entry.key)}',
                    ),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 12),

          // ── Insights banner ────────────────────────────────────────
          FinoraStaggerItem(
            index: 2,
            child: GlassCard(
              onTap  : () => Navigator.of(context).push(_slideRoute(const AnalyticsScreen())),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              tint   : isDark ? AppColors.darkSavingsTint : AppColors.savingsTint,
              child  : Row(
                children: [
                  Container(
                    padding    : const EdgeInsets.all(8),
                    decoration : BoxDecoration(
                      color       : AppColors.savings.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.insights_rounded, color: AppColors.savings, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Financial Insights',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                        Text('Trends, distributions & reports',
                            style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary)),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 14, color: tokens.textMuted),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── Chart header ───────────────────────────────────────────
          FinoraStaggerItem(
            index: 3,
            child: Row(
              children: [
                Text('Income vs Expenses',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('Last 6 months',
                    style: theme.textTheme.labelSmall?.copyWith(color: tokens.textMuted)),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // ── Bar chart ──────────────────────────────────────────────
          FinoraStaggerItem(
            index: 4,
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(12, 16, 14, 12),
              child  : Column(
                children: [
                  SizedBox(
                    height: 180,
                    child : BarChart(
                      BarChartData(
                        alignment  : BarChartAlignment.spaceAround,
                        borderData : FlBorderData(show: false),
                        gridData   : FlGridData(
                          show             : true,
                          drawVerticalLine : false,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color      : tokens.border.withValues(alpha: 0.6),
                            strokeWidth: 1,
                            dashArray  : [4, 4],
                          ),
                        ),
                        titlesData: FlTitlesData(
                          topTitles  : const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles : const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final i = val.toInt();
                                if (i < 0 || i >= monthBars.length) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child  : Text(monthBars[i].$1,
                                      style: theme.textTheme.labelSmall?.copyWith(fontSize: 10)),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          for (var i = 0; i < monthBars.length; i++)
                            BarChartGroupData(
                              x       : i,
                              barsSpace: 4,
                              barRods : [
                                BarChartRodData(
                                  toY         : monthBars[i].$2,
                                  width       : 9,
                                  color       : tokens.chartIncome,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                                ),
                                BarChartRodData(
                                  toY         : monthBars[i].$3,
                                  width       : 9,
                                  color       : tokens.chartExpense,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                                ),
                              ],
                            ),
                        ],
                      ),
                      duration: AppTheme.medium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _LegendDot(color: tokens.chartIncome,  label: 'Income'),
                      const SizedBox(width: 16),
                      _LegendDot(color: tokens.chartExpense, label: 'Expenses'),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── Income distribution header ─────────────────────────────
          FinoraStaggerItem(
            index: 5,
            child: Row(
              children: [
                Expanded(
                  child: Text('Income distribution',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                ),
                Text('${income?.transactions.length ?? 0} records',
                    style: theme.textTheme.labelMedium?.copyWith(color: tokens.textMuted)),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // ── Income distribution rows ───────────────────────────────
          if (income == null ||
              income.categories.every((c) => income.totalForCategory(c.id) == 0))
            FinoraStaggerItem(
              index: 6,
              child: GlassCard(
                tint : isDark ? AppColors.darkBalanceTint : AppColors.balanceTint,
                child: Row(
                  children: [
                    Container(
                      padding    : const EdgeInsets.all(9),
                      decoration : BoxDecoration(
                        color       : AppColors.balance.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.pie_chart_outline_rounded,
                          color: AppColors.balance, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Income sources will appear here as you record transactions.',
                        style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            for (var i = 0;
                i < income.categories
                    .where((c) => income.totalForCategory(c.id) > 0)
                    .take(4)
                    .length;
                i++)
              FinoraStaggerItem(
                index: 6 + i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child  : _DistributionRow(
                    category: income.categories
                        .where((c) => income.totalForCategory(c.id) > 0)
                        .take(4)
                        .elementAt(i),
                    amount  : income.totalForCategory(
                              income.categories
                                  .where((c) => income.totalForCategory(c.id) > 0)
                                  .take(4)
                                  .elementAt(i)
                                  .id,
                            ) / 100,
                    total   : income.totalMinorUnits / 100,
                  ),
                ),
              ),
          ],

          const SizedBox(height: 22),

          // ── Accounts overview ──────────────────────────────────────
          FinoraStaggerItem(
            index: 10,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Accounts overview',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (archivedAccounts.isNotEmpty)
                  FilterChip(
                    label: const Text('Include archived'),
                    selected: _includeArchivedAccounts,
                    onSelected: (v) => setState(() => _includeArchivedAccounts = v),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          if (visibleAccounts.isEmpty || accountRepo == null)
            FinoraStaggerItem(
              index: 11,
              child: GlassCard(
                tint: isDark ? AppColors.darkBalanceTint : AppColors.balanceTint,
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: AppColors.balance,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Create an account in the Accounts tab to track balances per account.',
                        style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (var i = 0; i < visibleAccounts.length; i++)
              FinoraStaggerItem(
                index: 11 + i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _DashboardAccountTile(
                    account: visibleAccounts[i],
                    summary: accountRepo.balanceSummary(visibleAccounts[i]),
                    onTap: () => Navigator.of(context).push(
                      _slideRoute(AccountDetailsScreen(accountId: visibleAccounts[i].id)),
                    ),
                  ),
                ),
              ),

          const SizedBox(height: 22),

          // ── Recent transactions ────────────────────────────────────
          FinoraStaggerItem(
            index: 12,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent transactions',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${recentTransactions.length} total',
                  style: theme.textTheme.labelMedium?.copyWith(color: tokens.textMuted),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          if (recentTransactions.isEmpty)
            FinoraStaggerItem(
              index: 13,
              child: GlassCard(
                child: Text(
                  'Your latest income and expenses will appear here.',
                  style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
                ),
              ),
            )
          else
            for (var i = 0; i < recentTransactions.take(6).length; i++)
              FinoraStaggerItem(
                index: 13 + i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _DashboardRecentTxTile(
                    tx: recentTransactions[i],
                    accountName: accountById[recentTransactions[i].accountId]?.accountName ??
                        recentTransactions[i].accountSnapshotName,
                    categoryName: (recentTransactions[i].type.toLowerCase() == 'income'
                            ? income?.categories
                                .where((c) => c.id == recentTransactions[i].categoryId)
                                .firstOrNull
                                ?.name
                            : expense?.categoryById(recentTransactions[i].categoryId)?.name) ??
                        'Uncategorised',
                    onTap: () {
                      final tx = recentTransactions[i];
                      if (tx.type.toLowerCase() == 'income') {
                        Navigator.of(context).push(
                          _slideRoute(IncomeTransactionDetailsScreen(transaction: tx)),
                        );
                      } else {
                        final cat = expense?.categoryById(tx.categoryId);
                        if (cat != null) {
                          Navigator.of(context).push(
                            _slideRoute(ExpenseTransactionDetailsScreen(
                              transaction: tx,
                              category: cat,
                            )),
                          );
                        }
                      }
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ── Slide route helper ────────────────────────────────────────────────────────

Route<T> _slideRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder              : (_, _, _) => page,
  transitionDuration       : AppTheme.medium,
  reverseTransitionDuration: AppTheme.short,
  transitionsBuilder: (_, anim, _, child) => FadeTransition(
    opacity : CurvedAnimation(parent: anim, curve: Curves.easeIn),
    child   : SlideTransition(
      position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: anim, curve: AppTheme.entryCurve)),
      child: child,
    ),
  ),
);

// ── Dashboard Metric Card ─────────────────────────────────────────────────────

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.tint,
    required this.iconColor,
  });

  final String   title;
  final double   value;
  final IconData icon;
  final Color    tint;
  final Color    iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      tint   : tint,
      padding: const EdgeInsets.all(14),
      radius : AppTheme.radiusCard,
      child  : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding    : const EdgeInsets.all(7),
            decoration : BoxDecoration(
              color       : iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines : 1,
            overflow : TextOverflow.ellipsis,
            style    : theme.textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit      : BoxFit.scaleDown,
            child    : FinoraAnimatedNumber(
              value  : value,
              compact: true,
              style  : theme.textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Income Distribution Row ───────────────────────────────────────────────────

class _DistributionRow extends StatelessWidget {
  const _DistributionRow({
    required this.category,
    required this.amount,
    required this.total,
  });

  final dynamic category;
  final double  amount;
  final double  total;

  @override
  Widget build(BuildContext context) {
    final theme    = Theme.of(context);
    final isDark   = theme.brightness == Brightness.dark;
    final percent  = total > 0 ? (amount / total).clamp(0.0, 1.0) : 0.0;
    final catColor = Color(category.colorValue as int);

    return GlassCard(
      tint   : isDark
          ? catColor.withValues(alpha: 0.08)
          : catColor.withValues(alpha: 0.08),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius : AppTheme.radiusCard,
      child  : Row(
        children: [
          Container(
            width      : 38,
            height     : 38,
            decoration : BoxDecoration(
              color       : catColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              IncomeIcons.resolve(category.iconCodePoint as int),
              size : 18,
              color: catColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name as String,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value          : percent,
                    minHeight      : 4,
                    color          : catColor,
                    backgroundColor: catColor.withValues(alpha: 0.14),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            CurrencyFormatter.inr(amount, compact: true),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

// ── Chart Legend Dot ──────────────────────────────────────────────────────────

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color  color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children    : [
      Container(
        width : 8, height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

class _DashboardAccountTile extends StatelessWidget {
  const _DashboardAccountTile({
    required this.account,
    required this.summary,
    required this.onTap,
  });

  final AccountModel account;
  final AccountBalanceSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final tint = account.displayColor;
    final balanceColor = summary.currentBalanceMinorUnits >= 0
        ? AppColors.balance
        : AppColors.error;

    return GlassCard(
      tint: tint.withValues(alpha: 0.09),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: AppTheme.radiusCard,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(account.accountType.icon, color: tint, size: 20),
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
                        account.accountName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (account.isArchived) ...[
                      const SizedBox(width: 6),
                      Text(
                        'Archived',
                        style: theme.textTheme.labelSmall?.copyWith(color: tokens.textMuted),
                      ),
                    ],
                  ],
                ),
                Text(
                  [
                    account.accountType.label,
                    if (account.institutionName.isNotEmpty) account.institutionName,
                    if (account.maskedAccountNumber != null) account.maskedAccountNumber!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CurrencyFormatter.formatMinorUnits(
                  summary.currentBalanceMinorUnits,
                  compact: true,
                  code: account.currency,
                ),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: balanceColor,
                ),
              ),
              Text(
                '${summary.incomeCount} in · ${summary.expenseCount} out',
                style: theme.textTheme.labelSmall?.copyWith(color: tokens.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardRecentTxTile extends StatelessWidget {
  const _DashboardRecentTxTile({
    required this.tx,
    required this.accountName,
    required this.categoryName,
    required this.onTap,
  });

  final TransactionModel tx;
  final String? accountName;
  final String categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isIncome = tx.type.toLowerCase() == 'income';
    final color = isIncome ? AppColors.income : AppColors.expense;

    return GlassCard(
      tint: color.withValues(alpha: 0.06),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      radius: AppTheme.radiusCard,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: color,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '$categoryName · ${accountName ?? 'Unassigned'} · ${UserDateFormatter.format(tx.date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isIncome ? '+' : '-'}${CurrencyFormatter.formatMinorUnits(tx.amountMinorUnits, code: tx.currency)}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
