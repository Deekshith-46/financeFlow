import 'dart:io';

import 'package:financeflow/features/expense/repositories/expense_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory testDirectory;

  setUp(() async {
    testDirectory = await Directory.systemTemp.createTemp('financeflow_test_');
    Hive.init(testDirectory.path);
    await Future.wait([
      Hive.openBox<dynamic>('categories'),
      Hive.openBox<dynamic>('transactions'),
    ]);
  });

  tearDown(() async {
    await Hive.box<dynamic>('categories').close();
    await Hive.box<dynamic>('transactions').close();
    await testDirectory.delete(recursive: true);
  });

  test('creates expense category and transaction', () async {
    final repo = ExpenseRepository(
      categoriesBox: Hive.box<dynamic>('categories'),
      transactionsBox: Hive.box<dynamic>('transactions'),
    );
    final category = await repo.createCategory(
      userId: 'user-1',
      name: 'Groceries',
      iconCodePoint: 0xe0af,
      colorValue: 0xFFB5E7D5,
    );
    await repo.saveTransaction(
      userId: 'user-1',
      categoryId: category.id,
      name: 'Milk and bread',
      amountMinorUnits: 25000,
      date: DateTime(2026, 11, 10),
      description: 'Grocery run',
      notes: 'weekly restock',
    );

    final state = await repo.load('user-1');
    expect(state.categories.any((item) => item.name == 'Groceries'), isTrue);
    expect(state.transactions.length, 1);
    expect(state.monthlyTotal(month: DateTime(2026, 11)), 25000);

    await Hive.box<dynamic>('categories').close();
    await Hive.box<dynamic>('transactions').close();
    final reopenedCategories = await Hive.openBox<dynamic>('categories');
    final reopenedTransactions = await Hive.openBox<dynamic>('transactions');
    final restored = await ExpenseRepository(
      categoriesBox: reopenedCategories,
      transactionsBox: reopenedTransactions,
    ).load('user-1');
    expect(restored.transactions.single.name, 'Milk and bread');
    expect(restored.transactions.single.amountMinorUnits, 25000);
  });
}
