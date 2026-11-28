import 'package:financeflow/features/analytics/screens/analytics_screen.dart';
import 'package:financeflow/features/expense/providers/expense_provider.dart';
import 'package:financeflow/features/expense/repositories/expense_repository.dart';
import 'package:financeflow/features/income/providers/income_provider.dart';
import 'package:financeflow/features/income/repositories/income_repository.dart';
import 'package:financeflow/models/category_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeIncomeController extends IncomeController {
  _FakeIncomeController(this.value);
  final IncomeState value;
  @override
  Future<IncomeState> build() async => value;
}

class _FakeExpenseController extends ExpenseController {
  _FakeExpenseController(this.value);
  final ExpenseState value;
  @override
  Future<ExpenseState> build() async => value;
}

void main() {
  testWidgets('analytics screen renders in light and dark themes', (
    tester,
  ) async {
    final now = DateTime.now();
    final incomeCategory = CategoryModel(
      id: 'salary',
      userId: 'analytics-user',
      name: 'Salary',
      iconCodePoint: Icons.work_rounded.codePoint,
      colorValue: const Color(0xFFFFB49F).toARGB32(),
      createdAt: now,
      type: 'income',
    );
    final expenseCategory = CategoryModel(
      id: 'food',
      userId: 'analytics-user',
      name: 'Food',
      iconCodePoint: Icons.restaurant_rounded.codePoint,
      colorValue: const Color(0xFFDDF3E8).toARGB32(),
      createdAt: now,
      type: 'expense',
    );

    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            incomeProvider.overrideWith(
              () => _FakeIncomeController(
                IncomeState(
                  categories: [incomeCategory],
                  transactions: const [],
                ),
              ),
            ),
            expenseProvider.overrideWith(
              () => _FakeExpenseController(
                ExpenseState(
                  categories: [expenseCategory],
                  transactions: const [],
                ),
              ),
            ),
          ],
          child: MaterialApp(theme: theme, home: const AnalyticsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Financial Insights'), findsOneWidget);
      expect(find.text('Total income'), findsOneWidget);
      expect(find.text('Total expenses'), findsOneWidget);
      expect(find.text('Savings rate'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
