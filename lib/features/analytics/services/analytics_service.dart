import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../core/utils/currency_formatter.dart';

enum AnalyticsPreset {
  today,
  yesterday,
  last7Days,
  last30Days,
  thisWeek,
  lastWeek,
  thisMonth,
  lastMonth,
  last3Months,
  last6Months,
  thisQuarter,
  lastQuarter,
  thisYear,
  lastYear,
  custom,
}

enum AnalyticsChartPeriod { weekly, monthly, quarterly, yearly }

enum AnalyticsChartStyle { groupedBars, lines }

enum DistributionStyle { donut, bars, list }

class AnalyticsRequest {
  const AnalyticsRequest({
    required this.range,
    this.chartPeriod = AnalyticsChartPeriod.monthly,
  });

  final AnalyticsDateRange range;
  final AnalyticsChartPeriod chartPeriod;

  @override
  bool operator ==(Object other) =>
      other is AnalyticsRequest &&
      other.range == range &&
      other.chartPeriod == chartPeriod;

  @override
  int get hashCode => Object.hash(range, chartPeriod);
}

class AnalyticsDateRange {
  const AnalyticsDateRange({required this.start, required this.endExclusive});

  final DateTime start;
  final DateTime endExclusive;

  DateTime get end => endExclusive.subtract(const Duration(days: 1));
  int get days => endExclusive.difference(start).inDays;

  bool contains(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return !day.isBefore(start) && day.isBefore(endExclusive);
  }

  AnalyticsDateRange get previousEquivalent {
    if (start.day == 1 && endExclusive.day == 1) {
      final months =
          (endExclusive.year - start.year) * 12 +
          endExclusive.month -
          start.month;
      if (months > 0) {
        return AnalyticsDateRange(
          start: DateTime(start.year, start.month - months),
          endExclusive: start,
        );
      }
    }
    final length = endExclusive.difference(start);
    return AnalyticsDateRange(
      start: start.subtract(length),
      endExclusive: start,
    );
  }

  String get label => '$start – $end';

  @override
  bool operator ==(Object other) =>
      other is AnalyticsDateRange &&
      other.start == start &&
      other.endExclusive == endExclusive;

  @override
  int get hashCode => Object.hash(start, endExclusive);

  static AnalyticsDateRange forPreset(
    AnalyticsPreset preset, {
    DateTime? now,
    DateTimeRangeValue? custom,
  }) {
    final today = now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final weekStart = day.subtract(
      Duration(days: day.weekday - DateTime.monday),
    );
    final monthStart = DateTime(today.year, today.month);
    final quarterStart = DateTime(today.year, ((today.month - 1) ~/ 3) * 3 + 1);
    switch (preset) {
      case AnalyticsPreset.today:
        return AnalyticsDateRange(
          start: day,
          endExclusive: day.add(const Duration(days: 1)),
        );
      case AnalyticsPreset.yesterday:
        return AnalyticsDateRange(
          start: day.subtract(const Duration(days: 1)),
          endExclusive: day,
        );
      case AnalyticsPreset.last7Days:
        return AnalyticsDateRange(
          start: day.subtract(const Duration(days: 6)),
          endExclusive: day.add(const Duration(days: 1)),
        );
      case AnalyticsPreset.last30Days:
        return AnalyticsDateRange(
          start: day.subtract(const Duration(days: 29)),
          endExclusive: day.add(const Duration(days: 1)),
        );
      case AnalyticsPreset.thisWeek:
        return AnalyticsDateRange(
          start: weekStart,
          endExclusive: weekStart.add(const Duration(days: 7)),
        );
      case AnalyticsPreset.lastWeek:
        final start = weekStart.subtract(const Duration(days: 7));
        return AnalyticsDateRange(start: start, endExclusive: weekStart);
      case AnalyticsPreset.thisMonth:
        return AnalyticsDateRange(
          start: monthStart,
          endExclusive: DateTime(today.year, today.month + 1),
        );
      case AnalyticsPreset.lastMonth:
        return AnalyticsDateRange(
          start: DateTime(today.year, today.month - 1),
          endExclusive: monthStart,
        );
      case AnalyticsPreset.last3Months:
        return AnalyticsDateRange(
          start: day.subtract(const Duration(days: 89)),
          endExclusive: day.add(const Duration(days: 1)),
        );
      case AnalyticsPreset.last6Months:
        return AnalyticsDateRange(
          start: day.subtract(const Duration(days: 179)),
          endExclusive: day.add(const Duration(days: 1)),
        );
      case AnalyticsPreset.thisQuarter:
        return AnalyticsDateRange(
          start: quarterStart,
          endExclusive: DateTime(quarterStart.year, quarterStart.month + 3),
        );
      case AnalyticsPreset.lastQuarter:
        final start = DateTime(quarterStart.year, quarterStart.month - 3);
        return AnalyticsDateRange(start: start, endExclusive: quarterStart);
      case AnalyticsPreset.thisYear:
        return AnalyticsDateRange(
          start: DateTime(today.year),
          endExclusive: DateTime(today.year + 1),
        );
      case AnalyticsPreset.lastYear:
        return AnalyticsDateRange(
          start: DateTime(today.year - 1),
          endExclusive: DateTime(today.year),
        );
      case AnalyticsPreset.custom:
        final value = custom;
        if (value == null || value.end.isBefore(value.start)) {
          return AnalyticsDateRange(
            start: monthStart,
            endExclusive: DateTime(today.year, today.month + 1),
          );
        }
        return AnalyticsDateRange(
          start: DateTime(value.start.year, value.start.month, value.start.day),
          endExclusive: DateTime(
            value.end.year,
            value.end.month,
            value.end.day + 1,
          ),
        );
    }
  }
}

class DateTimeRangeValue {
  const DateTimeRangeValue({required this.start, required this.end});
  final DateTime start;
  final DateTime end;
}

class FinancialTotals {
  const FinancialTotals({this.income = 0, this.expenses = 0});
  final int income;
  final int expenses;
  int get netSavings => income - expenses;
  double? get savingsRate => income == 0 ? null : netSavings * 100 / income;
}

class CategoryAnalytics {
  const CategoryAnalytics({
    required this.category,
    required this.total,
    required this.count,
    required this.percentage,
  });
  final CategoryModel category;
  final int total;
  final int count;
  final double percentage;
}

class AnalyticsBucket {
  const AnalyticsBucket({
    required this.label,
    required this.start,
    required this.income,
    required this.expenses,
  });
  final String label;
  final DateTime start;
  final int income;
  final int expenses;
  int get net => income - expenses;
}

class AnalyticsSnapshot {
  const AnalyticsSnapshot({
    required this.range,
    required this.totals,
    required this.previousTotals,
    required this.hasPreviousData,
    required this.categories,
    required this.expenseCategories,
    required this.incomeCategories,
    required this.transactions,
    required this.buckets,
    required this.savingsTrend,
    required this.currentMonthTotals,
    required this.previousMonthTotals,
    required this.todayTotals,
    required this.weekTotals,
    required this.monthTotals,
    required this.yearTotals,
    required this.averageDailySpending,
    required this.averageMonthlyIncome,
    required this.averageMonthlyExpenses,
    required this.highestSpendingDay,
    required this.lowestSpendingDay,
    required this.highestWeekSpendingDay,
    required this.lowestWeekSpendingDay,
    required this.highestMonthSpendingDay,
    required this.highestExpenseMonth,
    required this.yearHighestExpenseMonth,
    required this.averageWeeklySpending,
    required this.averageMonthlyDailySpending,
    required this.highestSavingsMonth,
    required this.lowestSavingsMonth,
    required this.averageMonthlySavings,
    required this.insights,
  });

  final AnalyticsDateRange range;
  final FinancialTotals totals;
  final FinancialTotals previousTotals;
  final bool hasPreviousData;
  final List<CategoryAnalytics> categories;
  final List<CategoryAnalytics> expenseCategories;
  final List<CategoryAnalytics> incomeCategories;
  final List<TransactionModel> transactions;
  final List<AnalyticsBucket> buckets;
  final List<AnalyticsBucket> savingsTrend;
  final FinancialTotals currentMonthTotals;
  final FinancialTotals previousMonthTotals;
  final FinancialTotals todayTotals;
  final FinancialTotals weekTotals;
  final FinancialTotals monthTotals;
  final FinancialTotals yearTotals;
  final int averageDailySpending;
  final int averageMonthlyIncome;
  final int averageMonthlyExpenses;
  final AnalyticsBucket? highestSpendingDay;
  final AnalyticsBucket? lowestSpendingDay;
  final AnalyticsBucket? highestWeekSpendingDay;
  final AnalyticsBucket? lowestWeekSpendingDay;
  final AnalyticsBucket? highestMonthSpendingDay;
  final AnalyticsBucket? highestExpenseMonth;
  final AnalyticsBucket? yearHighestExpenseMonth;
  final int averageWeeklySpending;
  final int averageMonthlyDailySpending;
  final AnalyticsBucket? highestSavingsMonth;
  final AnalyticsBucket? lowestSavingsMonth;
  final int averageMonthlySavings;
  final List<String> insights;

  List<CategoryAnalytics> get topExpenseCategories => expenseCategories
      .where((item) => item.total > 0)
      .take(5)
      .toList(growable: false);

  List<TransactionModel> get recentTransactions =>
      transactions.take(10).toList(growable: false);
}

class AnalyticsService {
  const AnalyticsService();

  AnalyticsSnapshot compute({
    required List<TransactionModel> transactions,
    required List<CategoryModel> incomeCategories,
    required List<CategoryModel> expenseCategories,
    required AnalyticsDateRange range,
    DateTime? now,
    AnalyticsChartPeriod chartPeriod = AnalyticsChartPeriod.monthly,
  }) {
    final today = now ?? DateTime.now();
    final selectedMonth = DateTime(range.end.year, range.end.month);
    final previousMonth = DateTime(selectedMonth.year, selectedMonth.month - 1);
    final currentWeek = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(Duration(days: today.weekday - DateTime.monday));
    final sorted = transactions.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final selected = sorted
        .where((transaction) => range.contains(transaction.date))
        .toList(growable: false);
    final previous = sorted
        .where(
          (transaction) => range.previousEquivalent.contains(transaction.date),
        )
        .toList(growable: false);
    final totals = _totals(selected);
    final previousTotals = _totals(previous);
    final expenseStats = _categoryStats(
      selected,
      expenseCategories,
      'expense',
      totals.expenses,
    );
    final incomeStats = _categoryStats(
      selected,
      incomeCategories,
      'income',
      totals.income,
    );
    final selectedMonthRange = AnalyticsDateRange(
      start: selectedMonth,
      endExclusive: DateTime(selectedMonth.year, selectedMonth.month + 1),
    );
    final previousMonthRange = AnalyticsDateRange(
      start: previousMonth,
      endExclusive: selectedMonth,
    );
    final dayRange = AnalyticsDateRange(
      start: DateTime(today.year, today.month, today.day),
      endExclusive: DateTime(today.year, today.month, today.day + 1),
    );
    final weekRange = AnalyticsDateRange(
      start: currentWeek,
      endExclusive: currentWeek.add(const Duration(days: 7)),
    );
    final yearRange = AnalyticsDateRange(
      start: DateTime(range.end.year),
      endExclusive: DateTime(range.end.year + 1),
    );
    final thisMonthTotals = _totals(
      sorted.where((t) => selectedMonthRange.contains(t.date)),
    );
    final lastMonthTotals = _totals(
      sorted.where((t) => previousMonthRange.contains(t.date)),
    );
    final weekDailyBuckets = _dailyBuckets(sorted, weekRange);
    final monthDailyBuckets = _dailyBuckets(sorted, selectedMonthRange);
    final yearMonths = _monthlyBuckets(sorted, DateTime(range.end.year, 12));
    final todayTotals = _totals(sorted.where((t) => dayRange.contains(t.date)));
    final weekTotals = _totals(sorted.where((t) => weekRange.contains(t.date)));
    final monthTotals = thisMonthTotals;
    final yearTotals = _totals(sorted.where((t) => yearRange.contains(t.date)));
    final savingsMonths = _monthlyBuckets(sorted, selectedMonth);
    final hasSavingsHistory = savingsMonths.any(
      (bucket) => bucket.income != 0 || bucket.expenses != 0,
    );
    final dayBuckets = _dailyBuckets(sorted, range);
    final expenseDays = dayBuckets
        .where((bucket) => bucket.expenses > 0)
        .toList();
    final expenseMonths = savingsMonths
        .where((bucket) => bucket.expenses > 0)
        .toList();
    final highestSavings = hasSavingsHistory
        ? _extreme(savingsMonths, (a, b) => a.net.compareTo(b.net), true)
        : null;
    final lowestSavings = hasSavingsHistory
        ? _extreme(savingsMonths, (a, b) => a.net.compareTo(b.net), false)
        : null;
    final averageSavings = !hasSavingsHistory
        ? 0
        : _sum(savingsMonths.map((item) => item.net)) ~/ savingsMonths.length;
    final monthSpan =
        ((range.endExclusive.year - range.start.year) * 12 +
                range.endExclusive.month -
                range.start.month)
            .clamp(1, 1200)
            .toInt();
    final insights = _insights(
      totals,
      previousTotals,
      expenseStats,
      incomeStats,
      selected,
      range.days,
    );

    return AnalyticsSnapshot(
      range: range,
      totals: totals,
      previousTotals: previousTotals,
      hasPreviousData: previous.isNotEmpty,
      categories: [...expenseStats, ...incomeStats],
      expenseCategories: expenseStats,
      incomeCategories: incomeStats,
      transactions: selected,
      buckets: _chartBuckets(sorted, chartPeriod, range.end),
      savingsTrend: savingsMonths,
      currentMonthTotals: thisMonthTotals,
      previousMonthTotals: lastMonthTotals,
      todayTotals: todayTotals,
      weekTotals: weekTotals,
      monthTotals: monthTotals,
      yearTotals: yearTotals,
      averageDailySpending: range.days <= 0 ? 0 : totals.expenses ~/ range.days,
      averageMonthlyIncome: totals.income ~/ monthSpan,
      averageMonthlyExpenses: totals.expenses ~/ monthSpan,
      highestSpendingDay: _extreme(
        expenseDays,
        (a, b) => a.expenses.compareTo(b.expenses),
        true,
      ),
      lowestSpendingDay: _extreme(
        expenseDays,
        (a, b) => a.expenses.compareTo(b.expenses),
        false,
      ),
      highestWeekSpendingDay: weekDailyBuckets.any((item) => item.expenses > 0)
          ? _extreme(
              weekDailyBuckets,
              (a, b) => a.expenses.compareTo(b.expenses),
              true,
            )
          : null,
      lowestWeekSpendingDay: weekDailyBuckets.any((item) => item.expenses > 0)
          ? _extreme(
              weekDailyBuckets,
              (a, b) => a.expenses.compareTo(b.expenses),
              false,
            )
          : null,
      highestMonthSpendingDay:
          monthDailyBuckets.any((item) => item.expenses > 0)
          ? _extreme(
              monthDailyBuckets,
              (a, b) => a.expenses.compareTo(b.expenses),
              true,
            )
          : null,
      highestExpenseMonth: _extreme(
        expenseMonths,
        (a, b) => a.expenses.compareTo(b.expenses),
        true,
      ),
      yearHighestExpenseMonth: _extreme(
        yearMonths.where((item) => item.expenses > 0).toList(),
        (a, b) => a.expenses.compareTo(b.expenses),
        true,
      ),
      averageWeeklySpending: weekTotals.expenses ~/ 7,
      averageMonthlyDailySpending:
          monthTotals.expenses ~/
          (selectedMonth == DateTime(today.year, today.month)
              ? today.day
              : DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day),
      highestSavingsMonth: highestSavings,
      lowestSavingsMonth: lowestSavings,
      averageMonthlySavings: averageSavings,
      insights: insights,
    );
  }

  FinancialTotals _totals(Iterable<TransactionModel> transactions) {
    var income = 0;
    var expenses = 0;
    for (final transaction in transactions) {
      if (transaction.type == 'expense') {
        expenses += transaction.amountMinorUnits;
      } else {
        income += transaction.amountMinorUnits;
      }
    }
    return FinancialTotals(income: income, expenses: expenses);
  }

  List<CategoryAnalytics> _categoryStats(
    List<TransactionModel> transactions,
    List<CategoryModel> categories,
    String type,
    int total,
  ) {
    final byCategory = <String, (int, int)>{};
    for (final transaction in transactions) {
      if (transaction.type != type) continue;
      final old = byCategory[transaction.categoryId] ?? (0, 0);
      byCategory[transaction.categoryId] = (
        old.$1 + transaction.amountMinorUnits,
        old.$2 + 1,
      );
    }
    return categories.map((category) {
      final stats = byCategory[category.id] ?? (0, 0);
      return CategoryAnalytics(
        category: category,
        total: stats.$1,
        count: stats.$2,
        percentage: total == 0 ? 0 : stats.$1 * 100 / total,
      );
    }).toList()..sort((a, b) => b.total.compareTo(a.total));
  }

  List<AnalyticsBucket> _chartBuckets(
    List<TransactionModel> transactions,
    AnalyticsChartPeriod period,
    DateTime now,
  ) {
    switch (period) {
      case AnalyticsChartPeriod.weekly:
        final end = DateTime(now.year, now.month, now.day);
        final start = end.subtract(
          Duration(days: end.weekday - DateTime.monday),
        );
        final starts = List.generate(7, (i) => start.add(Duration(days: i)));
        return _aggregateBuckets(
          transactions,
          starts,
          [for (final day in starts) day.add(const Duration(days: 1))],
          [for (final day in starts) _weekday(day.weekday)],
        );
      case AnalyticsChartPeriod.monthly:
        final starts = List.generate(
          12,
          (i) => DateTime(now.year, now.month - 11 + i),
        );
        return _aggregateBuckets(
          transactions,
          starts,
          [for (final month in starts) DateTime(month.year, month.month + 1)],
          [for (final month in starts) _month(month.month)],
        );
      case AnalyticsChartPeriod.quarterly:
        final starts = List.generate(4, (i) {
          return DateTime(
            now.year,
            ((now.month - 1) ~/ 3) * 3 + 1 - (3 - i) * 3,
          );
        });
        return _aggregateBuckets(
          transactions,
          starts,
          [
            for (final quarter in starts)
              DateTime(quarter.year, quarter.month + 3),
          ],
          [
            for (final quarter in starts)
              'Q${((quarter.month - 1) ~/ 3) + 1} ${quarter.year}',
          ],
        );
      case AnalyticsChartPeriod.yearly:
        final starts = List.generate(12, (i) => DateTime(now.year, i + 1));
        return _aggregateBuckets(
          transactions,
          starts,
          [for (final month in starts) DateTime(month.year, month.month + 1)],
          [for (final month in starts) _month(month.month)],
        );
    }
  }

  List<AnalyticsBucket> _monthlyBuckets(
    List<TransactionModel> transactions,
    DateTime now,
  ) {
    final starts = List.generate(
      12,
      (i) => DateTime(now.year, now.month - 11 + i),
    );
    return _aggregateBuckets(
      transactions,
      starts,
      [for (final month in starts) DateTime(month.year, month.month + 1)],
      [for (final month in starts) '${_month(month.month)} ${month.year}'],
    );
  }

  List<AnalyticsBucket> _dailyBuckets(
    List<TransactionModel> transactions,
    AnalyticsDateRange range,
  ) {
    final count = range.days.clamp(1, 20000).toInt();
    final starts = List.generate(
      count,
      (i) => range.start.add(Duration(days: i)),
    );
    return _aggregateBuckets(
      transactions,
      starts,
      [for (final day in starts) day.add(const Duration(days: 1))],
      [for (final day in starts) '${day.day}/${day.month}'],
    );
  }

  List<AnalyticsBucket> _aggregateBuckets(
    List<TransactionModel> transactions,
    List<DateTime> starts,
    List<DateTime> ends,
    List<String> labels,
  ) {
    final incomes = List<int>.filled(starts.length, 0);
    final expenses = List<int>.filled(starts.length, 0);
    for (final transaction in transactions) {
      var low = 0;
      var high = starts.length - 1;
      while (low <= high) {
        final middle = (low + high) ~/ 2;
        if (transaction.date.isBefore(starts[middle])) {
          high = middle - 1;
        } else if (!transaction.date.isBefore(ends[middle])) {
          low = middle + 1;
        } else {
          if (transaction.type == 'expense') {
            expenses[middle] += transaction.amountMinorUnits;
          } else {
            incomes[middle] += transaction.amountMinorUnits;
          }
          break;
        }
      }
    }
    return List.generate(
      starts.length,
      (index) => AnalyticsBucket(
        label: labels[index],
        start: starts[index],
        income: incomes[index],
        expenses: expenses[index],
      ),
    );
  }

  AnalyticsBucket? _extreme(
    List<AnalyticsBucket> values,
    int Function(AnalyticsBucket, AnalyticsBucket) compare,
    bool highest,
  ) {
    if (values.isEmpty) return null;
    return values.reduce(
      (a, b) => (compare(a, b) * (highest ? 1 : -1)) >= 0 ? a : b,
    );
  }

  int _sum(Iterable<int> values) => values.fold(0, (a, b) => a + b);
  String _month(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];
  String _weekday(int weekday) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];

  List<String> _insights(
    FinancialTotals current,
    FinancialTotals previous,
    List<CategoryAnalytics> expenses,
    List<CategoryAnalytics> income,
    List<TransactionModel> transactions,
    int rangeDays,
  ) {
    final result = <String>[];
    if (transactions.isEmpty) {
      return result;
    }
    if (current.income > current.expenses) {
      result.add('Your income was higher than your expenses in this period.');
    }
    if (current.income > 0 && current.expenses > current.income) {
      result.add('Expenses exceeded income in this period.');
    }
    if (previous.expenses > 0 && current.expenses != previous.expenses) {
      final percent =
          ((current.expenses - previous.expenses).abs() *
                  100 /
                  previous.expenses)
              .round();
      result.add(
        'Expenses ${current.expenses > previous.expenses ? 'increased' : 'decreased'} by $percent% compared with the previous equivalent period.',
      );
    }
    final topExpense = expenses.where((item) => item.total > 0).firstOrNull;
    if (topExpense != null) {
      result.add(
        'Your highest spending category is ${topExpense.category.name}.',
      );
    }
    final topIncome = income.where((item) => item.total > 0).firstOrNull;
    if (topIncome != null) {
      result.add('Your highest income category is ${topIncome.category.name}.');
    }
    final largest = transactions
        .where((item) => item.type == 'expense')
        .fold<TransactionModel?>(
          null,
          (a, b) =>
              a == null || b.amountMinorUnits > a.amountMinorUnits ? b : a,
        );
    if (largest != null) {
      result.add(
        'Your largest expense transaction is ${largest.name} at ${CurrencyFormatter.inr(largest.amountMinorUnits / 100)}.',
      );
    }
    final expenseTotal = current.expenses;
    if (expenseTotal > 0 && rangeDays > 0) {
      result.add(
        'Average daily spending was ${CurrencyFormatter.inr(expenseTotal / rangeDays / 100)}.',
      );
    }
    return result;
  }
}

extension _FirstCategoryOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
