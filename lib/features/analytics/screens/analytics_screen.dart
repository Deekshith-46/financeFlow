import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/finora_backdrop.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../expense/providers/expense_provider.dart';
import '../../expense/screens/expense_category_details_screen.dart';
import '../../expense/screens/expense_transaction_details_screen.dart';
import '../../expense/widgets/expense_icons.dart';
import '../../income/providers/income_provider.dart';
import '../../income/screens/income_category_details_screen.dart';
import '../../income/screens/income_transaction_details_screen.dart';
import '../providers/analytics_provider.dart';
import '../services/analytics_service.dart';
import '../widgets/analytics_date_filter.dart';
import 'financial_report_screen.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  AnalyticsPreset _preset = AnalyticsPreset.thisMonth;
  DateTimeRangeValue? _customRange;
  AnalyticsChartPeriod _chartPeriod = AnalyticsChartPeriod.monthly;
  AnalyticsChartStyle _chartStyle = AnalyticsChartStyle.groupedBars;
  DistributionStyle _distributionStyle = DistributionStyle.donut;
  bool _showIncomeDistribution = false;
  String _activityFilter = 'all';
  String? _selectedExpenseCategoryId;

  AnalyticsDateRange get _range =>
      AnalyticsDateRange.forPreset(_preset, custom: _customRange);

  @override
  Widget build(BuildContext context) {
    final incomeAsync = ref.watch(incomeProvider);
    final expenseAsync = ref.watch(expenseProvider);
    final income = incomeAsync.asData?.value;
    final expenses = expenseAsync.asData?.value;
    final theme = Theme.of(context);
    if (income == null || expenses == null) {
      if (incomeAsync.hasError || expenseAsync.hasError) {
        return Scaffold(
          body: Center(
            child: Text('${incomeAsync.error ?? expenseAsync.error}'),
          ),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final categoriesById = <String, CategoryModel>{
      for (final category in [...income.categories, ...expenses.categories])
        category.id: category,
    };
    final snapshot = ref.watch(
      analyticsSnapshotProvider(
        AnalyticsRequest(range: _range, chartPeriod: _chartPeriod),
      ),
    );
    if (snapshot == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
          children: [
            Row(
              children: [
                if (Navigator.of(context).canPop())
                  IconButton(
                    tooltip: 'Back to dashboard',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Financial Insights',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Understand your money. Make smarter decisions.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Reports and exports',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const FinancialReportScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.file_download_outlined),
                ),
              ],
            ),
            const SizedBox(height: 18),
            AnalyticsDateFilter(
              preset: _preset,
              customRange: _customRange,
              onChanged: (selection) => setState(() {
                _preset = selection.$1;
                _customRange = selection.$2;
              }),
            ),
            const SizedBox(height: 18),
            _sectionTitle(
              context,
              'At a glance',
              'Compared with the previous equivalent period',
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                _MetricCard(
                  label: 'Total income',
                  amount: snapshot.totals.income,
                  previous: snapshot.previousTotals.income,
                  tint: AppColors.incomeBackground,
                  icon: Icons.south_west_rounded,
                  expenseMetric: false,
                  hasPreviousData: snapshot.hasPreviousData,
                ),
                _MetricCard(
                  label: 'Total expenses',
                  amount: snapshot.totals.expenses,
                  previous: snapshot.previousTotals.expenses,
                  tint: AppColors.expenseBackground,
                  icon: Icons.north_east_rounded,
                  expenseMetric: true,
                  hasPreviousData: snapshot.hasPreviousData,
                ),
                _MetricCard(
                  label: 'Net savings',
                  amount: snapshot.totals.netSavings,
                  previous: snapshot.previousTotals.netSavings,
                  tint: AppColors.savingsBackground,
                  icon: Icons.savings_rounded,
                  expenseMetric: false,
                  netSavingsMetric: true,
                  hasPreviousData: snapshot.hasPreviousData,
                ),
                _RateMetricCard(
                  rate: snapshot.totals.savingsRate,
                  previousRate: snapshot.previousTotals.savingsRate,
                  hasPreviousData: snapshot.hasPreviousData,
                ),
              ],
            ),
            const SizedBox(height: 23),
            _sectionTitle(
              context,
              'Income vs expenses',
              'Compare cash flow across calendar periods',
            ),
            const SizedBox(height: 10),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ChoiceChips<AnalyticsChartPeriod>(
                        value: _chartPeriod,
                        values: AnalyticsChartPeriod.values,
                        label: _periodLabel,
                        onChanged: (value) =>
                            setState(() => _chartPeriod = value),
                      ),
                      _ChoiceChips<AnalyticsChartStyle>(
                        value: _chartStyle,
                        values: AnalyticsChartStyle.values,
                        label: (value) =>
                            value == AnalyticsChartStyle.groupedBars
                            ? 'Bars'
                            : 'Lines',
                        onChanged: (value) =>
                            setState(() => _chartStyle = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 210,
                    child: _CashflowChart(
                      snapshot: snapshot,
                      style: _chartStyle,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Wrap(
                    spacing: 18,
                    children: [
                      _Legend(color: AppColors.chartIncome, label: 'Income'),
                      _Legend(color: AppColors.chartExpense, label: 'Expenses'),
                      _Legend(
                        color: AppColors.chartSavings,
                        label: 'Net savings',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 23),
            _sectionTitle(
              context,
              'Distribution',
              'Category totals from saved transactions',
            ),
            const SizedBox(height: 10),
            GlassCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: false,
                              label: Text('Expenses'),
                            ),
                            ButtonSegment(value: true, label: Text('Income')),
                          ],
                          selected: {_showIncomeDistribution},
                          onSelectionChanged: (values) => setState(
                            () => _showIncomeDistribution = values.first,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<DistributionStyle>(
                        tooltip: 'Chart style',
                        initialValue: _distributionStyle,
                        onSelected: (value) =>
                            setState(() => _distributionStyle = value),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: DistributionStyle.donut,
                            child: Text('Donut chart'),
                          ),
                          PopupMenuItem(
                            value: DistributionStyle.bars,
                            child: Text('Horizontal bars'),
                          ),
                          PopupMenuItem(
                            value: DistributionStyle.list,
                            child: Text('Category list'),
                          ),
                        ],
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.tune_rounded),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _CategoryDistribution(
                    items: _showIncomeDistribution
                        ? snapshot.incomeCategories
                        : snapshot.expenseCategories,
                    total: _showIncomeDistribution
                        ? snapshot.totals.income
                        : snapshot.totals.expenses,
                    style: _distributionStyle,
                    selectedId: _selectedExpenseCategoryId,
                    onSelect: (item) =>
                        _showCategoryDetails(item, _showIncomeDistribution),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 23),
            _sectionTitle(
              context,
              'Monthly comparison',
              'Selected calendar month vs the previous month',
            ),
            const SizedBox(height: 10),
            _MonthlyComparison(
              current: snapshot.currentMonthTotals,
              previous: snapshot.previousMonthTotals,
              selectedMonth: DateFormat('MMM yyyy').format(_range.end),
              previousMonth: DateFormat('MMM yyyy')
                  .format(DateTime(_range.end.year, _range.end.month - 1)),
            ),
            const SizedBox(height: 23),
            _sectionTitle(
              context,
              'Savings analysis',
              'Savings are income minus expenses; negative values remain negative',
            ),
            const SizedBox(height: 10),
            _SavingsAnalysis(snapshot: snapshot),
            const SizedBox(height: 23),
            _sectionTitle(
              context,
              'Period overview',
              'Calendar-based daily, weekly, monthly and yearly totals',
            ),
            const SizedBox(height: 10),
            _PeriodOverview(snapshot: snapshot),
            const SizedBox(height: 23),
            Row(
              children: [
                Expanded(
                  child: _sectionTitle(
                    context,
                    'Top spending categories',
                    'Highest spending in the selected range',
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      _showAllExpenseCategories(snapshot.expenseCategories),
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _TopCategories(
              items: snapshot.topExpenseCategories,
              total: snapshot.totals.expenses,
              onTap: (item) => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ExpenseCategoryDetailsScreen(
                    categoryId: item.category.id,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const FinancialReportScreen(),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('View all reports'),
              ),
            ),
            const SizedBox(height: 16),
            _sectionTitle(
              context,
              'Financial observations',
              'Factual summaries only · not financial advice',
            ),
            const SizedBox(height: 10),
            if (snapshot.insights.isEmpty)
              const GlassCard(
                child: Text(
                  'Record transactions to see data-based observations for this period.',
                ),
              )
            else
              for (final insight in snapshot.insights)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _InsightCard(text: insight),
                ),
            const SizedBox(height: 23),
            Row(
              children: [
                Expanded(
                  child: _sectionTitle(
                    context,
                    'Recent activity',
                    'Income and expenses together',
                  ),
                ),
                DropdownButton<String>(
                  value: _activityFilter,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All')),
                    DropdownMenuItem(value: 'income', child: Text('Income')),
                    DropdownMenuItem(value: 'expense', child: Text('Expense')),
                  ],
                  onChanged: (value) =>
                      setState(() => _activityFilter = value ?? 'all'),
                ),
              ],
            ),
            const SizedBox(height: 9),
            _RecentActivity(
              snapshot: snapshot,
              filter: _activityFilter,
              categories: categoriesById,
              onTap: _openTransaction,
            ),
          ],
        ),
      ),
    );
  }

  void _showCategoryDetails(CategoryAnalytics item, bool isIncome) {
    setState(() => _selectedExpenseCategoryId = item.category.id);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.category.name,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              '${CurrencyFormatter.inr(item.total / 100)} · ${item.percentage.toStringAsFixed(1)}% · ${item.count} transactions',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.of(this.context).push(
                  MaterialPageRoute(
                    builder: (_) => isIncome
                        ? IncomeCategoryDetailsScreen(
                            categoryId: item.category.id,
                          )
                        : ExpenseCategoryDetailsScreen(
                            categoryId: item.category.id,
                          ),
                  ),
                );
              },
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('View transactions'),
            ),
          ],
        ),
      ),
    );
  }

  void _openTransaction(TransactionModel transaction, CategoryModel? category) {
    if (category == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => transaction.type == 'expense'
            ? ExpenseTransactionDetailsScreen(
                transaction: transaction,
                category: category,
              )
            : IncomeTransactionDetailsScreen(transaction: transaction),
      ),
    );
  }

  void _showAllExpenseCategories(List<CategoryAnalytics> categories) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .72,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              Text(
                'Expense categories',
                style: Theme.of(sheetContext).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              for (final item in categories)
                _CategoryRow(
                  item: item,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ExpenseCategoryDetailsScreen(
                          categoryId: item.category.id,
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _periodLabel(AnalyticsChartPeriod value) => switch (value) {
  AnalyticsChartPeriod.weekly => 'Weekly',
  AnalyticsChartPeriod.monthly => 'Monthly',
  AnalyticsChartPeriod.quarterly => 'Quarterly',
  AnalyticsChartPeriod.yearly => 'Yearly',
};

Widget _sectionTitle(BuildContext context, String title, String subtitle) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.amount,
    required this.previous,
    required this.tint,
    required this.icon,
    required this.expenseMetric,
    required this.hasPreviousData,
    this.netSavingsMetric = false,
  });
  final String label;
  final int amount;
  final int previous;
  final Color tint;
  final IconData icon;
  final bool expenseMetric;
  final bool hasPreviousData;
  final bool netSavingsMetric;

  @override
  Widget build(BuildContext context) {
    final delta = !hasPreviousData || previous == 0
        ? null
        : (amount - previous) *
              100 /
              (netSavingsMetric ? previous.abs() : previous);
    final favorable = delta == null
        ? null
        : netSavingsMetric
        ? amount >= previous
        : expenseMetric
        ? delta <= 0
        : delta >= 0;
    final amountColor = amount < 0
        ? AppColors.error
        : Theme.of(context).colorScheme.onSurface;
    return GlassCard(
      tint: tint,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: expenseMetric ? AppColors.expense : AppColors.income,
              ),
              const Spacer(),
              if (delta != null)
                Icon(
                  delta >= 0
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  size: 16,
                  color: favorable! ? AppColors.success : AppColors.error,
                ),
            ],
          ),
          const Spacer(),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              CurrencyFormatter.inr(amount / 100),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800, color: amountColor),
            ),
          ),
          Text(
            delta == null
                ? (hasPreviousData ? '— no percent baseline' : 'No prior data')
                : '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)}% vs previous',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: favorable == null
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : favorable
                  ? AppColors.success
                  : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }
}

class _RateMetricCard extends StatelessWidget {
  const _RateMetricCard({
    required this.rate,
    required this.previousRate,
    required this.hasPreviousData,
  });
  final double? rate;
  final double? previousRate;
  final bool hasPreviousData;
  @override
  Widget build(BuildContext context) {
    final delta = rate == null || previousRate == null
        ? null
        : rate! - previousRate!;
    return GlassCard(
      tint: AppColors.lavender,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.percent_rounded, size: 17, color: AppColors.savings),
          const Spacer(),
          Text(
            'Savings rate',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            rate == null ? 'N/A' : '${rate!.toStringAsFixed(1)}%',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            delta == null
                ? (hasPreviousData ? 'N/A for zero income' : 'No prior data')
                : '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} pp vs previous',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: delta == null
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : delta >= 0
                  ? AppColors.success
                  : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceChips<T> extends StatelessWidget {
  const _ChoiceChips({
    required this.value,
    required this.values,
    required this.label,
    required this.onChanged,
  });
  final T value;
  final List<T> values;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: values
        .map(
          (item) => ChoiceChip(
            label: Text(label(item)),
            selected: value == item,
            onSelected: (_) => onChanged(item),
          ),
        )
        .toList(),
  );
}

class _CashflowChart extends StatelessWidget {
  const _CashflowChart({required this.snapshot, required this.style});
  final AnalyticsSnapshot snapshot;
  final AnalyticsChartStyle style;
  @override
  Widget build(BuildContext context) {
    final buckets = snapshot.buckets;
    final minimumNet = buckets.fold<int>(
      0,
      (minimum, bucket) => bucket.net < minimum ? bucket.net : minimum,
    );
    if (style == AnalyticsChartStyle.lines) {
      return LineChart(
        LineChartData(
          minY: minimumNet / 100,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: _chartTitles(
            context,
            buckets.map((item) => item.label).toList(),
          ),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (spots) => spots
                  .map(
                    (spot) => LineTooltipItem(
                      '${spot.barIndex == 0
                          ? 'Income'
                          : spot.barIndex == 1
                          ? 'Expenses'
                          : 'Net'}\n${CurrencyFormatter.inr(spot.y)}',
                      const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  )
                  .toList(),
            ),
          ),
          lineBarsData: [
            _line(buckets, (item) => item.income / 100, AppColors.chartIncome),
            _line(
              buckets,
              (item) => item.expenses / 100,
              AppColors.chartExpense,
            ),
            _line(buckets, (item) => item.net / 100, AppColors.chartSavings),
          ],
        ),
        duration: const Duration(milliseconds: 350),
      );
    }
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        minY: minimumNet / 100,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                BarTooltipItem(
                  '${buckets[group.x].label}\n${rodIndex == 0
                      ? 'Income'
                      : rodIndex == 1
                      ? 'Expense'
                      : 'Net'}: ${CurrencyFormatter.inr(rod.toY)}',
                  const TextStyle(color: Colors.white, fontSize: 10),
                ),
          ),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: _chartTitles(
          context,
          buckets.map((item) => item.label).toList(),
        ),
        barGroups: [
          for (var i = 0; i < buckets.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 2,
              barRods: [
                BarChartRodData(
                  toY: buckets[i].income / 100,
                  color: AppColors.chartIncome,
                  width: 7,
                  borderRadius: BorderRadius.circular(4),
                ),
                BarChartRodData(
                  toY: buckets[i].expenses / 100,
                  color: AppColors.chartExpense,
                  width: 7,
                  borderRadius: BorderRadius.circular(4),
                ),
                BarChartRodData(
                  toY: buckets[i].net / 100,
                  color: AppColors.chartSavings,
                  width: 7,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
      duration: const Duration(milliseconds: 350),
    );
  }

  LineChartBarData _line(
    List<AnalyticsBucket> buckets,
    double Function(AnalyticsBucket) value,
    Color color,
  ) => LineChartBarData(
    spots: [
      for (var i = 0; i < buckets.length; i++)
        FlSpot(i.toDouble(), value(buckets[i])),
    ],
    color: color,
    barWidth: 2.5,
    isCurved: true,
    dotData: const FlDotData(show: false),
    belowBarData: BarAreaData(show: false),
  );

  FlTitlesData _chartTitles(BuildContext context, List<String> labels) =>
      FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
            getTitlesWidget: (value, meta) => Text(
              CurrencyFormatter.inr(value, compact: true),
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(fontSize: 9),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 25,
            interval: labels.length > 8 ? 2 : 1,
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= labels.length) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  labels[index],
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(fontSize: 9),
                ),
              );
            },
          ),
        ),
      );
}

class _CategoryDistribution extends StatelessWidget {
  const _CategoryDistribution({
    required this.items,
    required this.total,
    required this.style,
    required this.selectedId,
    required this.onSelect,
  });
  final List<CategoryAnalytics> items;
  final int total;
  final DistributionStyle style;
  final String? selectedId;
  final ValueChanged<CategoryAnalytics> onSelect;

  @override
  Widget build(BuildContext context) {
    final active = items.where((item) => item.total > 0).toList();
    if (total == 0 || active.isEmpty) {
      return Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No transactions in this period yet.'),
          ),
          for (final item in items.take(8))
            _CategoryRow(item: item, onTap: () => onSelect(item)),
        ],
      );
    }
    if (style == DistributionStyle.donut) {
      return Column(
        children: [
          SizedBox(
            height: 210,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 53,
                sectionsSpace: 3,
                sections: [
                  for (var i = 0; i < active.length; i++)
                    PieChartSectionData(
                      value: active[i].total.toDouble(),
                      color: Color(active[i].category.colorValue),
                      radius: selectedId == active[i].category.id ? 65 : 56,
                      title: '${active[i].percentage.round()}%',
                      titleStyle: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    final index = response?.touchedSection?.touchedSectionIndex;
                    if (event is FlTapUpEvent &&
                        index != null &&
                        index >= 0 &&
                        index < active.length) {
                      onSelect(active[index]);
                    }
                  },
                ),
              ),
              duration: const Duration(milliseconds: 300),
            ),
          ),
          for (final item in active)
            _CategoryRow(item: item, onTap: () => onSelect(item)),
        ],
      );
    }
    return Column(
      children: [
        for (final item in active)
          _CategoryRow(
            item: item,
            bar: style == DistributionStyle.bars,
            onTap: () => onSelect(item),
          ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.item,
    required this.onTap,
    this.bar = false,
  });
  final CategoryAnalytics item;
  final VoidCallback onTap;
  final bool bar;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: Color(item.category.colorValue)
                .withValues(alpha: .25),
            child: Icon(
              ExpenseIcons.resolve(item.category.iconCodePoint),
              size: 17,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (bar)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: LinearProgressIndicator(
                      value: item.percentage / 100,
                      minHeight: 4,
                      color: Color(item.category.colorValue),
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CurrencyFormatter.inr(item.total / 100),
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '${item.percentage.toStringAsFixed(1)}% · ${item.count}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _MonthlyComparison extends StatelessWidget {
  const _MonthlyComparison({
    required this.current,
    required this.previous,
    required this.selectedMonth,
    required this.previousMonth,
  });
  final FinancialTotals current;
  final FinancialTotals previous;
  final String selectedMonth;
  final String previousMonth;
  @override
  Widget build(BuildContext context) {
    final values = [
      ('Income', current.income, previous.income),
      ('Expenses', current.expenses, previous.expenses),
    ];
    return Column(
      children: [
        for (final value in values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value.$1,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(
                    child: _monthValue(context, selectedMonth, value.$2),
                  ),
                  Expanded(
                    child: _monthValue(context, previousMonth, value.$3),
                  ),
                  _changeIndicator(
                    context,
                    value.$2,
                    value.$3,
                    value.$1 == 'Expenses',
                  ),
                ],
              ),
            ),
          ),
        _SavingsComparison(current: current, previous: previous),
      ],
    );
  }

  Widget _monthValue(BuildContext context, String label, int amount) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall),
      Text(
        CurrencyFormatter.inr(amount / 100),
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ],
  );
  Widget _changeIndicator(
    BuildContext context,
    int current,
    int prior,
    bool expense,
  ) {
    if (prior == 0) {
      return Text('—', style: Theme.of(context).textTheme.labelSmall);
    }
    final delta = (current - prior) / prior;
    final good = expense ? delta <= 0 : delta >= 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          delta >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          color: good ? AppColors.success : AppColors.error,
          size: 18,
        ),
        Text(
          '${delta >= 0 ? '+' : ''}${(delta * 100).toStringAsFixed(0)}%',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: good ? AppColors.success : AppColors.error),
        ),
      ],
    );
  }
}

class _SavingsComparison extends StatelessWidget {
  const _SavingsComparison({required this.current, required this.previous});
  final FinancialTotals current;
  final FinancialTotals previous;
  @override
  Widget build(BuildContext context) {
    final thisNet = current.netSavings;
    final lastNet = previous.netSavings;
    final delta = thisNet - lastNet;
    final percent = lastNet == 0 ? null : delta * 100 / lastNet.abs();
    return GlassCard(
      tint: AppColors.savingsBackground,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.savings_rounded, color: AppColors.savings),
          const SizedBox(width: 10),
          const Expanded(child: Text('Net savings')),
          Expanded(
            child: Text(
              CurrencyFormatter.inr(thisNet / 100),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: Text(
              'Prior ${CurrencyFormatter.inr(lastNet / 100)}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                delta >= 0
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded,
                color: delta >= 0 ? AppColors.success : AppColors.error,
              ),
              Text(
                percent == null
                    ? '—'
                    : '${percent >= 0 ? '+' : ''}${percent.toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: delta >= 0 ? AppColors.success : AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SavingsAnalysis extends StatelessWidget {
  const _SavingsAnalysis({required this.snapshot});
  final AnalyticsSnapshot snapshot;
  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _stat(
                context,
                'Current savings',
                CurrencyFormatter.inr(snapshot.totals.netSavings / 100),
              ),
            ),
            Expanded(
              child: _stat(
                context,
                'Savings rate',
                snapshot.totals.savingsRate == null
                    ? 'N/A'
                    : '${snapshot.totals.savingsRate!.toStringAsFixed(1)}%',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 140,
          child: LineChart(
            LineChartData(
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 3,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= snapshot.savingsTrend.length) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        DateFormat('MMM')
                            .format(snapshot.savingsTrend[index].start),
                        style: Theme.of(context).textTheme.labelSmall,
                      );
                    },
                  ),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < snapshot.savingsTrend.length; i++)
                      FlSpot(i.toDouble(), snapshot.savingsTrend[i].net / 100),
                  ],
                  color: AppColors.chartSavings,
                  isCurved: true,
                  barWidth: 3,
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppColors.chartSavings.withValues(alpha: .14),
                  ),
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
            duration: const Duration(milliseconds: 300),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 9,
          children: [
            Text(
              'Highest month: ${snapshot.highestSavingsMonth?.label ?? '—'}',
            ),
            Text('Lowest month: ${snapshot.lowestSavingsMonth?.label ?? '—'}'),
            Text(
              'Average monthly savings: ${CurrencyFormatter.inr(snapshot.averageMonthlySavings / 100)}',
            ),
          ],
        ),
      ],
    ),
  );
  Widget _stat(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      Text(
        value,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _PeriodOverview extends StatelessWidget {
  const _PeriodOverview({required this.snapshot});
  final AnalyticsSnapshot snapshot;
  @override
  Widget build(BuildContext context) {
    final topCategories = snapshot.topExpenseCategories;
    final highestCategory = topCategories.isEmpty ? null : topCategories.first;
    final items = [
      ('Today', snapshot.todayTotals, <String>[]),
      (
        'This week',
        snapshot.weekTotals,
        <String>[
          'Average daily spending: ${CurrencyFormatter.inr(snapshot.averageWeeklySpending / 100)}',
          'Highest day: ${snapshot.highestWeekSpendingDay?.label ?? '—'}',
          'Lowest day: ${snapshot.lowestWeekSpendingDay?.label ?? '—'}',
        ],
      ),
      (
        'This month',
        snapshot.monthTotals,
        <String>[
          'Average daily spending: ${CurrencyFormatter.inr(snapshot.averageMonthlyDailySpending / 100)}',
          'Highest category: ${highestCategory?.category.name ?? '—'}',
          'Highest day: ${snapshot.highestMonthSpendingDay?.label ?? '—'}',
        ],
      ),
      (
        'This year',
        snapshot.yearTotals,
        <String>[
          'Average monthly income: ${CurrencyFormatter.inr(snapshot.averageMonthlyIncome / 100)}',
          'Average monthly expenses: ${CurrencyFormatter.inr(snapshot.averageMonthlyExpenses / 100)}',
          'Highest expense month: ${snapshot.yearHighestExpenseMonth?.label ?? '—'}',
        ],
      ),
    ];
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 9,
      mainAxisSpacing: 9,
      childAspectRatio: 1.0,
      children: [
        for (final (label, totals, details) in items)
          GlassCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  'In  ${CurrencyFormatter.inr(totals.income / 100)}',
                  style: const TextStyle(color: AppColors.income),
                ),
                Text(
                  'Out ${CurrencyFormatter.inr(totals.expenses / 100)}',
                  style: const TextStyle(color: AppColors.expense),
                ),
                Text(
                  'Net ${CurrencyFormatter.inr(totals.netSavings / 100)}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                for (final detail in details)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TopCategories extends StatelessWidget {
  const _TopCategories({
    required this.items,
    required this.total,
    required this.onTap,
  });
  final List<CategoryAnalytics> items;
  final int total;
  final ValueChanged<CategoryAnalytics> onTap;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const GlassCard(
        child: Text('No expense categories have spending in this period.'),
      );
    }
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => onTap(item),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    ExpenseIcons.resolve(item.category.iconCodePoint),
                    color: Color(item.category.colorValue),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.category.name,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        LinearProgressIndicator(
                          value: total == 0 ? 0 : item.total / total,
                          minHeight: 4,
                          color: Color(item.category.colorValue),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.inr(item.total / 100),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${item.percentage.toStringAsFixed(1)}% · ${item.count}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity({
    required this.snapshot,
    required this.filter,
    required this.categories,
    required this.onTap,
  });
  final AnalyticsSnapshot snapshot;
  final String filter;
  final Map<String, CategoryModel> categories;
  final void Function(TransactionModel, CategoryModel?) onTap;
  @override
  Widget build(BuildContext context) {
    final transactions =
        snapshot.transactions
            .where((item) => filter == 'all' || item.type == filter)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    if (transactions.isEmpty) {
      return const GlassCard(
        child: Text('No transactions in this date range.'),
      );
    }
    return Column(
      children: [
        for (final transaction in transactions.take(10))
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: GlassCard(
              onTap: () =>
                  onTap(transaction, categories[transaction.categoryId]),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: transaction.type == 'expense'
                        ? AppColors.expenseBackground
                        : AppColors.incomeBackground,
                    child: Icon(
                      transaction.type == 'expense'
                          ? Icons.north_east_rounded
                          : Icons.south_west_rounded,
                      size: 16,
                      color: transaction.type == 'expense'
                          ? AppColors.expense
                          : AppColors.income,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaction.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${categories[transaction.categoryId]?.name ?? 'Category'} · ${UserDateFormatter.format(transaction.date)}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${transaction.type == 'expense' ? '−' : '+'}${CurrencyFormatter.inr(transaction.amountMinorUnits / 100)}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: transaction.type == 'expense'
                          ? AppColors.expense
                          : AppColors.income,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => GlassCard(
    tint: AppColors.skyBlue,
    padding: const EdgeInsets.all(14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.insights_rounded, color: AppColors.balance, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}
