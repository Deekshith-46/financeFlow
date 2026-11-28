import 'package:financeflow/features/analytics/services/analytics_service.dart';
import 'package:financeflow/features/analytics/services/financial_report_service.dart';
import 'package:financeflow/models/category_model.dart';
import 'package:financeflow/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = AnalyticsService();
  const reports = FinancialReportService();
  final range = AnalyticsDateRange(
    start: DateTime(2026, 4),
    endExclusive: DateTime(2026, 5),
  );
  final salary = _category('salary', 'Salary', 'income');
  final groceries = _category('food', 'Food', 'expense');
  final travel = _category('travel', 'Travel', 'expense');

  TransactionModel transaction({
    required String id,
    required String categoryId,
    required String type,
    required int amount,
    required DateTime date,
    String name = 'Transaction',
    String description = '',
    String notes = '',
  }) => TransactionModel(
    id: id,
    userId: 'user-1',
    categoryId: categoryId,
    name: name,
    amountMinorUnits: amount,
    date: date,
    createdAt: date,
    updatedAt: date,
    type: type,
    description: description,
    notes: notes,
  );

  test(
    'empty analytics has zero totals, N/A savings rate, and no insights',
    () {
      final result = service.compute(
        transactions: const [],
        incomeCategories: [salary],
        expenseCategories: [groceries],
        range: range,
        now: DateTime(2026, 4, 15),
      );

      expect(result.totals.income, 0);
      expect(result.totals.expenses, 0);
      expect(result.totals.netSavings, 0);
      expect(result.totals.savingsRate, isNull);
      expect(result.insights, isEmpty);
      expect(result.expenseCategories.single.percentage, 0);
      expect(result.expenseCategories.single.count, 0);
    },
  );

  test(
    'income-only analytics computes category share and savings correctly',
    () {
      final result = service.compute(
        transactions: [
          transaction(
            id: 'i1',
            categoryId: salary.id,
            type: 'income',
            amount: 125000,
            date: DateTime(2026, 4, 4),
          ),
        ],
        incomeCategories: [salary],
        expenseCategories: [groceries],
        range: range,
        now: DateTime(2026, 4, 15),
      );

      expect(result.totals.income, 125000);
      expect(result.totals.expenses, 0);
      expect(result.totals.netSavings, 125000);
      expect(result.totals.savingsRate, 100);
      expect(result.incomeCategories.single.percentage, 100);
      expect(result.insights, contains(contains('income was higher')));
    },
  );

  test(
    'expense-only analytics preserves negative savings and zero-income rate',
    () {
      final result = service.compute(
        transactions: [
          transaction(
            id: 'e1',
            categoryId: groceries.id,
            type: 'expense',
            amount: 42000,
            date: DateTime(2026, 4, 10),
            name: 'Weekly groceries',
          ),
        ],
        incomeCategories: [salary],
        expenseCategories: [groceries],
        range: range,
        now: DateTime(2026, 4, 15),
      );

      expect(result.totals.netSavings, -42000);
      expect(result.totals.savingsRate, isNull);
      expect(result.expenseCategories.single.percentage, 100);
      expect(result.topExpenseCategories.single.total, 42000);
      expect(result.insights, contains(contains('Weekly groceries')));
    },
  );

  test(
    'combined transactions are filtered by calendar range and compare months',
    () {
      final transactions = [
        transaction(
          id: 'prior',
          categoryId: salary.id,
          type: 'income',
          amount: 700000,
          date: DateTime(2026, 3, 10),
        ),
        transaction(
          id: 'income',
          categoryId: salary.id,
          type: 'income',
          amount: 800000,
          date: DateTime(2026, 4, 3),
        ),
        transaction(
          id: 'food',
          categoryId: groceries.id,
          type: 'expense',
          amount: 300000,
          date: DateTime(2026, 4, 5),
          name: 'Market, lunch',
          description: 'Line one, line two\nand quoted "text"',
        ),
        transaction(
          id: 'trip',
          categoryId: travel.id,
          type: 'expense',
          amount: 80000,
          date: DateTime(2026, 4, 12),
        ),
        transaction(
          id: 'outside',
          categoryId: groceries.id,
          type: 'expense',
          amount: 50000,
          date: DateTime(2026, 5, 1),
        ),
      ];
      final result = service.compute(
        transactions: transactions,
        incomeCategories: [salary],
        expenseCategories: [groceries, travel],
        range: range,
        now: DateTime(2026, 4, 15),
      );

      expect(result.totals.income, 800000);
      expect(result.totals.expenses, 380000);
      expect(result.totals.netSavings, 420000);
      expect(result.transactions.length, 3);
      expect(result.currentMonthTotals.income, 800000);
      expect(result.previousMonthTotals.income, 700000);
      expect(result.expenseCategories.first.category.id, groceries.id);
      expect(result.expenseCategories.first.count, 1);
      expect(result.topExpenseCategories.length, 2);
      expect(result.highestSpendingDay?.expenses, 300000);
    },
  );

  test('builds weekly, monthly, quarterly, yearly and custom ranges', () {
    final transactions = [
      for (var month = 1; month <= 12; month++)
        transaction(
          id: 'month-$month',
          categoryId: salary.id,
          type: 'income',
          amount: 10000,
          date: DateTime(2026, month, 5),
        ),
    ];
    AnalyticsSnapshot compute(AnalyticsChartPeriod period) => service.compute(
      transactions: transactions,
      incomeCategories: [salary],
      expenseCategories: [groceries],
      range: range,
      now: DateTime(2026, 4, 15),
      chartPeriod: period,
    );

    expect(compute(AnalyticsChartPeriod.weekly).buckets, hasLength(7));
    expect(compute(AnalyticsChartPeriod.monthly).buckets, hasLength(12));
    expect(compute(AnalyticsChartPeriod.quarterly).buckets, hasLength(4));
    expect(compute(AnalyticsChartPeriod.yearly).buckets, hasLength(12));
    expect(
      AnalyticsDateRange.forPreset(
        AnalyticsPreset.thisQuarter,
        now: DateTime(2026, 11, 13),
      ),
      AnalyticsDateRange(
        start: DateTime(2026, 10),
        endExclusive: DateTime(2027, 1),
      ),
    );
    expect(
      AnalyticsDateRange.forPreset(
        AnalyticsPreset.lastQuarter,
        now: DateTime(2026, 11, 13),
      ),
      AnalyticsDateRange(
        start: DateTime(2026, 7),
        endExclusive: DateTime(2026, 10),
      ),
    );
    expect(
      AnalyticsDateRange.forPreset(
        AnalyticsPreset.custom,
        now: DateTime(2026, 11, 13),
        custom: DateTimeRangeValue(
          start: DateTime(2026, 4, 4),
          end: DateTime(2026, 4, 10),
        ),
      ).days,
      7,
    );
  });

  test('top spending categories are ranked and limited to five', () {
    final categories = [
      for (var index = 0; index < 6; index++)
        _category('expense-$index', 'Category $index', 'expense'),
    ];
    final transactions = [
      for (var index = 0; index < categories.length; index++)
        transaction(
          id: 'rank-$index',
          categoryId: categories[index].id,
          type: 'expense',
          amount: (index + 1) * 1000,
          date: DateTime(2026, 4, 10),
        ),
    ];
    final result = service.compute(
      transactions: transactions,
      incomeCategories: const [],
      expenseCategories: categories,
      range: range,
      now: DateTime(2026, 4, 15),
    );

    expect(result.topExpenseCategories, hasLength(5));
    expect(result.topExpenseCategories.first.category.name, 'Category 5');
    expect(result.topExpenseCategories.last.category.name, 'Category 1');
  });

  test('recomputing after an edit reflects updated transaction amount', () {
    final original = transaction(
      id: 'edit-me',
      categoryId: groceries.id,
      type: 'expense',
      amount: 10000,
      date: DateTime(2026, 4, 11),
    );
    final edited = TransactionModel(
      id: original.id,
      userId: original.userId,
      categoryId: original.categoryId,
      name: original.name,
      amountMinorUnits: 37500,
      date: original.date,
      createdAt: original.createdAt,
      updatedAt: DateTime(2026, 4, 12),
      type: original.type,
    );
    AnalyticsSnapshot compute(TransactionModel value) => service.compute(
      transactions: [value],
      incomeCategories: [salary],
      expenseCategories: [groceries],
      range: range,
      now: DateTime(2026, 4, 15),
    );

    expect(compute(original).totals.expenses, 10000);
    expect(compute(edited).totals.expenses, 37500);
  });

  test(
    'report CSV escapes commas, quotes and newlines and filters by type',
    () {
      final tx = transaction(
        id: 'csv-id',
        categoryId: groceries.id,
        type: 'expense',
        amount: 12345,
        date: DateTime(2026, 4, 10),
        name: 'Market, lunch',
        description: 'A "quoted" note\ncontinued',
        notes: 'note, two',
      );
      final csv = reports.buildCsv(
        transactions: [tx],
        categories: {groceries.id: groceries},
        range: range,
      );
      expect(csv, contains('Transaction ID,Date,Transaction Type'));
      expect(csv, contains('"Market, lunch"'));
      expect(csv, contains('"A ""quoted"" note\ncontinued"'));
      expect(csv, contains('"note, two"'));
      expect(csv, contains('₹123.45'));
      expect(
        reports
            .buildCsv(
              transactions: [tx],
              categories: {groceries.id: groceries},
              range: range,
              type: 'income',
            )
            .split('\r\n'),
        hasLength(1),
      );
    },
  );

  test('generates a non-empty PDF from actual analytics records', () async {
    final snapshot = service.compute(
      transactions: [
        transaction(
          id: 'pdf-1',
          categoryId: salary.id,
          type: 'income',
          amount: 250000,
          date: DateTime(2026, 4, 2),
        ),
        transaction(
          id: 'pdf-2',
          categoryId: groceries.id,
          type: 'expense',
          amount: 50000,
          date: DateTime(2026, 4, 3),
        ),
      ],
      incomeCategories: [salary],
      expenseCategories: [groceries],
      range: range,
      now: DateTime(2026, 4, 15),
    );
    final bytes = await reports.buildPdf(
      snapshot: snapshot,
      categories: {salary.id: salary, groceries.id: groceries},
      reportTitle: 'Monthly test report',
    );

    expect(bytes, isNotEmpty);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}

CategoryModel _category(String id, String name, String type) => CategoryModel(
  id: id,
  userId: 'user-1',
  name: name,
  iconCodePoint: 0xe0af,
  colorValue: 0xffaabbcc,
  createdAt: DateTime(2026),
  type: type,
);
