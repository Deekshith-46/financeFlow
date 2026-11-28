import 'dart:io';

import 'package:financeflow/core/services/sync_queue_service.dart';
import 'package:financeflow/features/expense/repositories/expense_repository.dart';
import 'package:financeflow/features/income/repositories/income_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Box<dynamic> categories;
  late Box<dynamic> transactions;
  late Box<dynamic> outbox;
  late SyncQueueService queue;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('finora_local_sync_');
    Hive.init(directory.path);
    categories = await Hive.openBox<dynamic>('categories');
    transactions = await Hive.openBox<dynamic>('transactions');
    outbox = await Hive.openBox<dynamic>('sync_outbox');
    queue = SyncQueueService(outbox: outbox);
  });

  tearDown(() async {
    await Hive.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test(
    'cloud income/expense writes persist locally before queuing stable IDs',
    () async {
      const userId = 'cloud-user-id';
      final income = IncomeRepository(
        categoriesBox: categories,
        transactionsBox: transactions,
        syncQueue: queue,
        cloudSyncEnabled: true,
      );
      final expense = ExpenseRepository(
        categoriesBox: categories,
        transactionsBox: transactions,
        syncQueue: queue,
        cloudSyncEnabled: true,
      );

      final incomeState = await income.load(userId);
      final incomeCategory = await income.createCategory(
        userId: userId,
        name: 'Contracting',
        iconCodePoint: 0xe8f9,
        colorValue: 0xffffb49f,
      );
      await income.saveTransaction(
        userId: userId,
        categoryId: incomeCategory.id,
        name: 'Design work',
        amountMinorUnits: 450000,
        date: DateTime(2026, 11, 12),
        description: 'Offline invoice',
        notes: '',
      );

      final savedIncome = transactions.values.whereType<Map>().firstWhere(
        (record) => record['name'] == 'Design work',
      );
      expect(savedIncome['syncStatus'], 'pending');
      expect(savedIncome['clientId'], savedIncome['id']);
      expect(savedIncome['userId'], userId);
      final incomeOperations = queue.pendingForUser(userId);
      expect(incomeOperations.map((item) => item['entityType']), [
        'incomeCategory',
        'incomeTransaction',
      ]);
      expect(
        incomeOperations.first['sequence'],
        lessThan(incomeOperations.last['sequence'] as int),
      );

      final expenseState = await expense.load(userId);
      final food = expenseState.categories.firstWhere(
        (item) => item.name == 'Food',
      );
      await expense.saveTransaction(
        userId: userId,
        categoryId: food.id,
        name: 'Lunch',
        amountMinorUnits: 1850,
        date: DateTime(2026, 11, 13),
        description: 'Offline meal',
        notes: '',
      );
      expect(
        queue.pendingForUser(userId).last['entityType'],
        'expenseTransaction',
      );
      expect(
        incomeState.categories.any((item) => item.name == 'Contracting'),
        isFalse,
      );
    },
  );

  test('legacy local-only account writes stay out of cloud outbox', () async {
    const localUserId = 'old-local-uuid';
    final repository = IncomeRepository(
      categoriesBox: categories,
      transactionsBox: transactions,
      syncQueue: queue,
      cloudSyncEnabled: false,
    );
    final state = await repository.load(localUserId);
    final salary = state.categories.firstWhere((item) => item.name == 'Salary');
    await repository.saveTransaction(
      userId: localUserId,
      categoryId: salary.id,
      name: 'Local only entry',
      amountMinorUnits: 90000,
      date: DateTime(2026, 11, 13),
      description: '',
      notes: '',
    );
    final saved = transactions.values.whereType<Map>().single;
    expect(saved['userId'], localUserId);
    expect(saved['syncStatus'], 'localOnly');
    expect(queue.pendingCount(localUserId), 0);
  });
}
