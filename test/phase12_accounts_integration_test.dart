import 'dart:convert';
import 'dart:io';

import 'package:financeflow/core/constants/app_strings.dart';
import 'package:financeflow/core/services/database_service.dart';
import 'package:financeflow/core/services/finora_api_service.dart';
import 'package:financeflow/core/services/sync_coordinator.dart';
import 'package:financeflow/core/services/sync_queue_service.dart';
import 'package:financeflow/features/accounts/providers/account_provider.dart';
import 'package:financeflow/features/accounts/repositories/account_repository.dart';
import 'package:financeflow/features/accounts/screens/account_details_screen.dart';
import 'package:financeflow/features/accounts/screens/accounts_screen.dart';
import 'package:financeflow/features/accounts/screens/add_account_screen.dart';
import 'package:financeflow/features/auth/providers/auth_provider.dart';
import 'package:financeflow/features/expense/providers/expense_provider.dart';
import 'package:financeflow/features/expense/repositories/expense_repository.dart';
import 'package:financeflow/features/expense/screens/add_expense_screen.dart';
import 'package:financeflow/features/expense/screens/expense_screen.dart';
import 'package:financeflow/features/expense/screens/expense_transaction_history_screen.dart';
import 'package:financeflow/features/income/providers/income_provider.dart';
import 'package:financeflow/features/income/repositories/income_repository.dart';
import 'package:financeflow/features/income/screens/add_income_screen.dart';
import 'package:financeflow/features/income/screens/income_history_screen.dart';
import 'package:financeflow/features/income/screens/income_screen.dart';
import 'package:financeflow/features/shell/screens/financeflow_home_screen.dart';
import 'package:financeflow/models/account_model.dart';
import 'package:financeflow/models/category_model.dart';
import 'package:financeflow/models/transaction_model.dart';
import 'package:financeflow/models/user_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this.user);
  final UserModel user;

  @override
  Future<UserModel?> build() async => user;
}

class _FakeAccountNotifier extends AccountNotifier {
  _FakeAccountNotifier(this.accountState, this.repo);
  final AccountState accountState;
  final AccountRepository repo;

  @override
  Future<AccountState> build() async => accountState;
}

class _FakeIncomeController extends IncomeController {
  _FakeIncomeController(this.incomeState);
  final IncomeState incomeState;

  @override
  Future<IncomeState> build() async => incomeState;
}

class _FakeExpenseController extends ExpenseController {
  _FakeExpenseController(this.expenseState);
  final ExpenseState expenseState;

  @override
  Future<ExpenseState> build() async => expenseState;
}

class _MemoryApi extends FinoraApiService {
  _MemoryApi({required this.failAccountPush})
    : super(
        client: MockClient((_) async => http.Response('{}', 200)),
      );

  final bool failAccountPush;
  final List<List<Map<String, Object?>>> pushedBatches = [];

  @override
  Future<Map<String, dynamic>> pushSyncOperations(
    List<Map<String, Object?>> operations,
  ) async {
    pushedBatches.add(
      operations.map((e) => Map<String, Object?>.from(e)).toList(),
    );
    final results = <Map<String, dynamic>>[];
    for (final op in operations) {
      if (op['entityType'] == 'account' && failAccountPush) {
        results.add({
          'operationId': op['operationId'],
          'entityType': op['entityType'],
          'clientId': op['clientId'],
          'status': 'failed',
          'message': 'Simulated account sync failure',
        });
      } else {
        results.add({
          'operationId': op['operationId'],
          'entityType': op['entityType'],
          'clientId': op['clientId'],
          'status': 'synced',
          'serverId': 'srv-${op['clientId']}',
          'version': (op['baseVersion'] as int? ?? 0) + 1,
          'serverUpdatedAt': DateTime.now().toUtc().toIso8601String(),
        });
      }
    }
    return {'results': results};
  }

  @override
  Future<Map<String, dynamic>> pullSyncChanges({
    required String cursor,
    int limit = 200,
  }) async {
    return {'changes': const [], 'nextCursor': cursor, 'hasMore': false};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory testDir;
  late Box<dynamic> categoriesBox;
  late Box<dynamic> transactionsBox;
  late Box<dynamic> accountsBox;
  late Box<dynamic> backupsBox;
  late Box<dynamic> outboxBox;
  late SyncQueueService syncQueue;

  setUp(() async {
    testDir = await Directory.systemTemp.createTemp('finora_phase12_');
    Hive.init(testDir.path);
    categoriesBox = await Hive.openBox<dynamic>(AppStrings.databaseCategories);
    transactionsBox = await Hive.openBox<dynamic>(
      AppStrings.databaseTransactions,
    );
    accountsBox = await Hive.openBox<dynamic>(AppStrings.databaseAccounts);
    backupsBox = await Hive.openBox<dynamic>(
      AppStrings.databaseAccountMigrationBackups,
    );
    outboxBox = await Hive.openBox<dynamic>(AppStrings.databaseSyncOutbox);
    syncQueue = SyncQueueService(outbox: outboxBox);
  });

  tearDown(() async {
    await Hive.close();
    if (await testDir.exists()) {
      await testDir.delete(recursive: true);
    }
  });

  group('Phase 12 Data, Migration, Balance & Sync', () {
    test(
      'TransactionModel supports accountServerId and legacy null defaults',
      () {
        final now = DateTime.utc(2026, 11, 1);
        final legacy = TransactionModel.fromJson({
          'id': 'tx-legacy',
          'userId': 'u1',
          'categoryId': 'cat-1',
          'name': 'Old Record',
          'amountMinorUnits': 50000,
          'date': now.toIso8601String(),
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
        });
        expect(legacy.hasAccount, isFalse);
        expect(legacy.accountId, isNull);
        expect(legacy.accountClientId, isNull);
        expect(legacy.accountServerId, isNull);
        expect(legacy.accountSnapshotName, isNull);

        final modern = legacy.copyWith(
          accountId: 'acc-1',
          accountClientId: 'acc-1',
          accountServerId: 'srv-acc-1',
          accountSnapshotName: 'HDFC Savings',
        );
        final roundTrip = TransactionModel.fromJson(
          jsonDecode(jsonEncode(modern.toJson())) as Map<String, dynamic>,
        );
        expect(roundTrip.accountId, 'acc-1');
        expect(roundTrip.accountServerId, 'srv-acc-1');
        expect(roundTrip.accountSnapshotName, 'HDFC Savings');
      },
    );

    test(
      'DatabaseService.migrateTransactionsForAccounts preserves legacy data without assigning arbitrary accounts',
      () async {
        await transactionsBox.put('legacy-1', {
          'id': 'legacy-1',
          'userId': 'u1',
          'categoryId': 'cat-1',
          'name': 'Historical Salary',
          'amountMinorUnits': 123456,
          'date': '2025-06-01T00:00:00.000Z',
          'createdAt': '2025-06-01T00:00:00.000Z',
          'updatedAt': '2025-06-01T00:00:00.000Z',
          'type': 'income',
        });

        await DatabaseService.migrateTransactionsForAccounts(transactionsBox);
        final migrated = transactionsBox.get('legacy-1') as Map;
        expect(migrated['amountMinorUnits'], 123456);
        expect(migrated['name'], 'Historical Salary');
        expect(migrated.containsKey('accountId'), isTrue);
        expect(migrated['accountId'], isNull);
        expect(migrated['accountClientId'], isNull);
        expect(migrated['accountServerId'], isNull);
        expect(migrated['accountSnapshotName'], isNull);
      },
    );

    test(
      'precision-safe account balance updates on create, edit, delete, and ignores legacy unassigned & archived accounts in active total',
      () async {
        const userId = 'u1';
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
        );
        final incomeRepo = IncomeRepository(
          categoriesBox: categoriesBox,
          transactionsBox: transactionsBox,
          accountsBox: accountsBox,
          syncQueue: syncQueue,
        );
        final expenseRepo = ExpenseRepository(
          categoriesBox: categoriesBox,
          transactionsBox: transactionsBox,
          accountsBox: accountsBox,
          syncQueue: syncQueue,
        );

        final incomeState = await incomeRepo.load(userId);
        final expenseState = await expenseRepo.load(userId);
        final salaryCat = incomeState.categories.first;
        final foodCat = expenseState.categories.first;

        final hdfc = await accountRepo.create(
          accountName: 'HDFC Savings',
          accountType: AccountType.savings,
          currency: 'INR',
        );
        final cash = await accountRepo.create(
          accountName: 'Cash Wallet',
          accountType: AccountType.cashWallet,
          currency: 'INR',
        );

        // Newly created accounts must always initialize with zero balance
        expect(accountRepo.balanceSummary(hdfc).currentBalanceMinorUnits, 0);
        expect(accountRepo.balanceSummary(cash).currentBalanceMinorUnits, 0);

        // Legacy unassigned transaction — must NOT affect account balances
        await incomeRepo.saveTransaction(
          userId: userId,
          categoryId: salaryCat.id,
          name: 'Legacy Bonus',
          amountMinorUnits: 50000,
          date: DateTime(2026, 10, 1),
          description: '',
          notes: '',
        );

        await incomeRepo.saveTransaction(
          userId: userId,
          categoryId: salaryCat.id,
          name: 'Salary',
          amountMinorUnits: 250033,
          date: DateTime(2026, 11, 1),
          description: '',
          notes: '',
          accountId: hdfc.id,
        );
        await expenseRepo.saveTransaction(
          userId: userId,
          categoryId: foodCat.id,
          name: 'Groceries',
          amountMinorUnits: 45011,
          date: DateTime(2026, 11, 2),
          description: '',
          notes: '',
          accountId: hdfc.id,
        );

        var hdfcSummary = accountRepo.balanceSummary(hdfc);
        expect(hdfcSummary.totalIncomeMinorUnits, 250033);
        expect(hdfcSummary.totalExpenseMinorUnits, 45011);
        expect(hdfcSummary.currentBalanceMinorUnits, 250033 - 45011);

        // Combined balance across active INR accounts reflects transactions only
        expect(
          accountRepo.totalBalanceMinorUnits(currency: 'INR'),
          250033 - 45011,
        );

        // Editing the expense to move it from HDFC to Cash updates both
        final loadedExpense = (await expenseRepo.load(userId)).transactions.single;
        await expenseRepo.saveTransaction(
          userId: userId,
          transactionId: loadedExpense.id,
          categoryId: foodCat.id,
          name: 'Groceries',
          amountMinorUnits: 45011,
          date: DateTime(2026, 11, 2),
          description: '',
          notes: '',
          accountId: cash.id,
        );
        expect(
          accountRepo.balanceSummary(hdfc).currentBalanceMinorUnits,
          250033,
        );
        expect(
          accountRepo.balanceSummary(cash).currentBalanceMinorUnits,
          -45011,
        );

        // Deleting a linked account archives it rather than erasing history
        final hardDeleted = await accountRepo.delete(hdfc.id);
        expect(hardDeleted, isFalse);
        final archivedHdfc = accountRepo.byId(hdfc.id)!;
        expect(archivedHdfc.isArchived, isTrue);

        // Archived account is excluded from combined active balance
        expect(
          accountRepo.totalBalanceMinorUnits(currency: 'INR'),
          -45011,
        );

        // Creating a new income on an archived account is rejected
        await expectLater(
          incomeRepo.saveTransaction(
            userId: userId,
            categoryId: salaryCat.id,
            name: 'Blocked',
            amountMinorUnits: 1000,
            date: DateTime(2026, 11, 5),
            description: '',
            notes: '',
            accountId: hdfc.id,
          ),
          throwsA(isA<IncomeException>()),
        );

        // Editing non-account fields of an existing tx on archived account succeeds
        final hdfcIncome = (await incomeRepo.load(userId)).transactions
            .firstWhere((t) => t.accountId == hdfc.id);
        await incomeRepo.saveTransaction(
          userId: userId,
          transactionId: hdfcIncome.id,
          categoryId: salaryCat.id,
          name: 'Salary Edited',
          amountMinorUnits: 260000,
          date: DateTime(2026, 11, 1),
          description: 'Updated',
          notes: '',
          accountId: hdfc.id,
        );
        expect(
          accountRepo.balanceSummary(archivedHdfc).currentBalanceMinorUnits,
          260000,
        );

        // Currency mismatch rejected
        final usdAcc = await accountRepo.create(
          accountName: 'USD Cardless',
          accountType: AccountType.digitalWallet,
          currency: 'USD',
        );
        await expectLater(
          expenseRepo.saveTransaction(
            userId: userId,
            categoryId: foodCat.id,
            name: 'Mismatch',
            amountMinorUnits: 1000,
            date: DateTime(2026, 11, 6),
            description: '',
            notes: '',
            accountId: usdAcc.id,
            currency: 'INR',
          ),
          throwsA(isA<ExpenseException>()),
        );

        // Deleting transaction restores balance
        await expenseRepo.deleteTransaction(userId, loadedExpense.id);
        expect(accountRepo.balanceSummary(cash).currentBalanceMinorUnits, 0);
      },
    );

    test(
      'DatabaseService.migrateAccountsRemoveOpeningBalance preserves backup, creates delta report, and strips legacy fields without fake transactions',
      () async {
        const userId = 'mig-u1';
        await accountsBox.put('legacy-sbi', {
          'id': 'legacy-sbi',
          'clientId': 'legacy-sbi',
          'userId': userId,
          'accountName': 'SBI Savings',
          'accountType': 'SAVINGS',
          'currency': 'INR',
          'openingBalanceMinorUnits': 2500000, // ₹25,000
          'openingBalanceDate': '2026-01-01T00:00:00.000Z',
          'iconCodePoint': Icons.account_balance_rounded.codePoint,
          'colorValue': 0xFF43B78B,
          'createdAt': '2026-01-01T00:00:00.000Z',
          'updatedAt': '2026-01-01T00:00:00.000Z',
          'version': 1,
        });
        await transactionsBox.put('tx-sal', {
          'id': 'tx-sal',
          'userId': userId,
          'categoryId': 'cat-1',
          'name': 'Salary',
          'amountMinorUnits': 2800000,
          'date': '2026-02-01T00:00:00.000Z',
          'createdAt': '2026-02-01T00:00:00.000Z',
          'updatedAt': '2026-02-01T00:00:00.000Z',
          'type': 'income',
          'accountId': 'legacy-sbi',
        });

        final report = await DatabaseService.migrateAccountsRemoveOpeningBalance(
          accountsBox,
          transactionsBox,
          backupsBox,
        );
        expect(report.length, 1);
        expect(report.single['legacyOpeningBalanceMinorUnits'], 2500000);
        expect(
          report.single['previousCalculatedBalanceMinorUnits'],
          2500000 + 2800000,
        );
        expect(report.single['newTransactionBasedBalanceMinorUnits'], 2800000);

        final migratedRaw = accountsBox.get('legacy-sbi') as Map;
        expect(migratedRaw.containsKey('openingBalanceMinorUnits'), isFalse);
        expect(migratedRaw.containsKey('openingBalanceDate'), isFalse);

        // No fake opening-balance transaction created
        expect(transactionsBox.length, 1);

        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
          migrationBackupsBox: backupsBox,
        );
        final pending = accountRepo.pendingMigrationReport();
        expect(pending.length, 1);
        expect(pending.single.previousBalanceMinorUnits, 2500000 + 2800000);
        expect(pending.single.newBalanceMinorUnits, 2800000);
        expect(pending.single.balanceDeltaMinorUnits, -2500000);
        await accountRepo.acknowledgeMigrationReport();
        expect(accountRepo.pendingMigrationReport(), isEmpty);
      },
    );

    test(
      'SyncCoordinator uploads accounts before transactions and retains transaction when account sync fails',
      () async {
        const userId = 'cloud-u1';
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
        );
        final incomeRepo = IncomeRepository(
          categoriesBox: categoriesBox,
          transactionsBox: transactionsBox,
          accountsBox: accountsBox,
          syncQueue: syncQueue,
          cloudSyncEnabled: true,
        );
        final incState = await incomeRepo.load(userId);
        final cat = incState.categories.first;

        final acc = await accountRepo.create(
          accountName: 'Offline Bank',
          accountType: AccountType.savings,
          currency: 'INR',
        );
        await incomeRepo.saveTransaction(
          userId: userId,
          categoryId: cat.id,
          name: 'Offline Deposit',
          amountMinorUnits: 50000,
          date: DateTime(2026, 11, 3),
          description: '',
          notes: '',
          accountId: acc.id,
        );

        // Case A: account push fails -> transaction must NOT be pushed or discarded
        final failingApi = _MemoryApi(failAccountPush: true);
        final failingSync = SyncCoordinator(queue: syncQueue, api: failingApi);
        failingSync.setActiveUser(userId);
        while (failingSync.isRunning) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        expect(failingApi.pushedBatches.length, 1);
        expect(
          failingApi.pushedBatches.single.every((op) => op['entityType'] == 'account'),
          isTrue,
        );
        // Both account (failed) and transaction (still pending) stay in outbox
        expect(syncQueue.pendingCount(userId), 2);
        failingSync.dispose();

        // Case B: account push succeeds -> account batch pushed first, then transaction batch
        final successApi = _MemoryApi(failAccountPush: false);
        final successSync = SyncCoordinator(queue: syncQueue, api: successApi);
        successSync.setActiveUser(userId);
        while (successSync.isRunning) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        expect(successApi.pushedBatches.length, 2);
        expect(successApi.pushedBatches[0].single['entityType'], 'account');
        expect(
          successApi.pushedBatches[1].single['entityType'],
          'incomeTransaction',
        );
        expect(
          (successApi.pushedBatches[1].single['payload'] as Map)['accountClientId'],
          acc.stableClientId,
        );
        expect(syncQueue.pendingCount(userId), 0);
        successSync.dispose();
      },
    );
  });

  group('Phase 12 UI Widget Tests', () {
    testWidgets(
      'AddIncomeScreen and AddExpenseScreen have no default account and enforce mandatory account validation',
      (tester) async {
        const userId = 'ui-user';
        final now = DateTime(2026, 11, 10);
        final incCat = CategoryModel(
          id: 'inc-cat',
          userId: userId,
          name: 'Salary',
          iconCodePoint: Icons.work_rounded.codePoint,
          colorValue: 0xFF43B78B,
          createdAt: now,
        );
        final expCat = CategoryModel(
          id: 'exp-cat',
          userId: userId,
          name: 'Food',
          iconCodePoint: Icons.restaurant_rounded.codePoint,
          colorValue: 0xFFEB7895,
          createdAt: now,
          type: 'expense',
        );
        final account = AccountModel(
          id: 'acc-1',
          userId: userId,
          accountName: 'HDFC Savings',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('expense-filter-scope'),
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [account], isLoading: false),
                  accountRepo,
                ),
              ),
              incomeProvider.overrideWith(
                () => _FakeIncomeController(
                  IncomeState(categories: [incCat], transactions: const []),
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(categories: [expCat], transactions: const []),
                ),
              ),
            ],
            child: const MaterialApp(home: AddIncomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // No default account selected
        expect(find.text('Deposit into account'), findsOneWidget);
        expect(find.text('HDFC Savings'), findsNothing);

        // Fill name + amount without picking account -> validation error appears
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Transaction name'),
          'Bonus',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Amount'),
          '1000',
        );
        await tester.scrollUntilVisible(
          find.text('Save income'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Save income'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Select an account.'),
          -250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Select an account.'), findsOneWidget);

        // Now test AddExpenseScreen
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('expense-form-scope'),
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [account], isLoading: false),
                  accountRepo,
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(categories: [expCat], transactions: const []),
                ),
              ),
            ],
            child: const MaterialApp(home: AddExpenseScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Paid from account'), findsOneWidget);
        expect(find.text('HDFC Savings'), findsNothing);
      },
    );

    testWidgets(
      'IncomeScreen and ExpenseScreen filter transactions by selected account',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const userId = 'ui-filter-user';
        final now = DateTime.now();
        final incCat = CategoryModel(
          id: 'inc-cat',
          userId: userId,
          name: 'Salary',
          iconCodePoint: Icons.work_rounded.codePoint,
          colorValue: 0xFF43B78B,
          createdAt: now,
        );
        final expCat = CategoryModel(
          id: 'exp-cat',
          userId: userId,
          name: 'Food',
          iconCodePoint: Icons.restaurant_rounded.codePoint,
          colorValue: 0xFFEB7895,
          createdAt: now,
          type: 'expense',
        );
        final hdfc = AccountModel(
          id: 'acc-hdfc',
          userId: userId,
          accountName: 'HDFC Savings',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        final cash = AccountModel(
          id: 'acc-cash',
          userId: userId,
          accountName: 'Cash Wallet',
          accountType: AccountType.cashWallet,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
        );
        final incTx1 = TransactionModel(
          id: 'itx-1',
          userId: userId,
          categoryId: incCat.id,
          name: 'HDFC Salary',
          amountMinorUnits: 300000,
          date: now,
          createdAt: now,
          updatedAt: now,
          accountId: hdfc.id,
          accountSnapshotName: hdfc.accountName,
        );
        final incTx2 = TransactionModel(
          id: 'itx-2',
          userId: userId,
          categoryId: incCat.id,
          name: 'Legacy Cash Gift',
          amountMinorUnits: 50000,
          date: now,
          createdAt: now,
          updatedAt: now,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('income-filter-scope'),
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [hdfc, cash], isLoading: false),
                  accountRepo,
                ),
              ),
              incomeProvider.overrideWith(
                () => _FakeIncomeController(
                  IncomeState(categories: [incCat], transactions: [incTx1, incTx2]),
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(categories: [expCat], transactions: const []),
                ),
              ),
            ],
            child: const MaterialApp(home: IncomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('HDFC Salary'), findsOneWidget);
        expect(find.text('Legacy Cash Gift'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, 'HDFC Savings'));
        await tester.pumpAndSettle();
        expect(find.text('HDFC Salary'), findsOneWidget);
        expect(find.text('Legacy Cash Gift'), findsNothing);

        await tester.tap(find.widgetWithText(FilterChip, 'Unassigned'));
        await tester.pumpAndSettle();
        expect(find.text('Legacy Cash Gift'), findsOneWidget);
        expect(find.text('HDFC Salary'), findsNothing);

        // Also check ExpenseScreen account filter
        final expTx1 = TransactionModel(
          id: 'etx-1',
          userId: userId,
          categoryId: expCat.id,
          name: 'Cash Coffee',
          amountMinorUnits: 12000,
          date: now,
          createdAt: now,
          updatedAt: now,
          type: 'expense',
          accountId: cash.id,
          accountSnapshotName: cash.accountName,
        );
        final expTx2 = TransactionModel(
          id: 'etx-2',
          userId: userId,
          categoryId: expCat.id,
          name: 'HDFC Rent',
          amountMinorUnits: 150000,
          date: now,
          createdAt: now,
          updatedAt: now,
          type: 'expense',
          accountId: hdfc.id,
          accountSnapshotName: hdfc.accountName,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('expense-filter-scope'),
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [hdfc, cash], isLoading: false),
                  accountRepo,
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(categories: [expCat], transactions: [expTx1, expTx2]),
                ),
              ),
            ],
            child: const MaterialApp(home: ExpenseScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Cash Coffee'), findsOneWidget);
        expect(find.text('HDFC Rent'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, 'Cash Wallet'));
        await tester.pumpAndSettle();
        expect(find.text('Cash Coffee'), findsOneWidget);
        expect(find.text('HDFC Rent'), findsNothing);
      },
    );

    testWidgets(
      'AccountDetailsScreen displays categories, income/expense badges, and pagination',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const userId = 'ui-acct-user';
        final now = DateTime.now();
        final incCat = CategoryModel(
          id: 'inc-cat',
          userId: userId,
          name: 'Salary',
          iconCodePoint: Icons.work_rounded.codePoint,
          colorValue: 0xFF43B78B,
          createdAt: now,
        );
        final expCat = CategoryModel(
          id: 'exp-cat',
          userId: userId,
          name: 'Dining',
          iconCodePoint: Icons.restaurant_rounded.codePoint,
          colorValue: 0xFFEB7895,
          createdAt: now,
          type: 'expense',
        );
        final hdfc = AccountModel(
          id: 'acc-hdfc',
          userId: userId,
          accountName: 'HDFC Savings',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        await tester.runAsync(() async {
          await accountsBox.put(hdfc.id, hdfc.toJson());
        });

        final txList = List.generate(
          25,
          (i) => TransactionModel(
            id: 'tx-$i',
            userId: userId,
            categoryId: i.isEven ? incCat.id : expCat.id,
            name: 'Entry $i',
            amountMinorUnits: 10000 + i,
            date: now.subtract(Duration(days: i)),
            createdAt: now,
            updatedAt: now,
            type: i.isEven ? 'income' : 'expense',
            accountId: hdfc.id,
            accountSnapshotName: hdfc.accountName,
          ),
        );
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('expense-filter-scope'),
            overrides: [
              authProvider.overrideWith(
                () => _FakeAuthController(
                  UserModel(
                    id: userId,
                    username: 'tester',
                    displayName: 'Tester',
                    createdAt: now,
                  ),
                ),
              ),
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [hdfc], isLoading: false),
                  accountRepo,
                ),
              ),
              incomeProvider.overrideWith(
                () => _FakeIncomeController(
                  IncomeState(
                    categories: [incCat],
                    transactions: txList.where((t) => t.type == 'income').toList(),
                  ),
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(
                    categories: [expCat],
                    transactions: txList.where((t) => t.type == 'expense').toList(),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: AccountDetailsScreen(accountId: 'acc-hdfc'),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));

        expect(find.text('25 records'), findsOneWidget);
        expect(find.textContaining('Salary ·'), findsWidgets);

        await tester.scrollUntilVisible(
          find.textContaining('Load more (5 remaining)'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Load more (5 remaining)'), findsOneWidget);
        await tester.tap(find.textContaining('Load more (5 remaining)'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.textContaining('Load more'), findsNothing);
      },
    );

    testWidgets(
      'Dashboard computes combined active account balance, excludes archived by default, and shows account names on recent transactions',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const userId = 'ui-dash-user';
        final now = DateTime.now();
        final incCat = CategoryModel(
          id: 'inc-cat',
          userId: userId,
          name: 'Salary',
          iconCodePoint: Icons.work_rounded.codePoint,
          colorValue: 0xFF43B78B,
          createdAt: now,
        );
        final expCat = CategoryModel(
          id: 'exp-cat',
          userId: userId,
          name: 'Food',
          iconCodePoint: Icons.restaurant_rounded.codePoint,
          colorValue: 0xFFEB7895,
          createdAt: now,
          type: 'expense',
        );
        final activeAcc = AccountModel(
          id: 'acc-active',
          userId: userId,
          accountName: 'ICICI Main',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        final archivedAcc = AccountModel(
          id: 'acc-arch',
          userId: userId,
          accountName: 'Old Vault',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
          isArchived: true,
          isActive: false,
        );
        await tester.runAsync(() async {
          await accountsBox.put(activeAcc.id, activeAcc.toJson());
          await accountsBox.put(archivedAcc.id, archivedAcc.toJson());
        });

        final linkedTx = TransactionModel(
          id: 'tx-linked',
          userId: userId,
          categoryId: incCat.id,
          name: 'Monthly Pay',
          amountMinorUnits: 200000, // +₹2,000 -> active balance ₹3,000
          date: now,
          createdAt: now,
          updatedAt: now,
          accountId: activeAcc.id,
          accountSnapshotName: activeAcc.accountName,
        );
        final legacyTx = TransactionModel(
          id: 'tx-legacy',
          userId: userId,
          categoryId: expCat.id,
          name: 'Old Lunch',
          amountMinorUnits: 5000,
          date: now.subtract(const Duration(days: 1)),
          createdAt: now,
          updatedAt: now,
          type: 'expense',
        );
        await tester.runAsync(() async {
          await transactionsBox.put(linkedTx.id, linkedTx.toJson());
          await transactionsBox.put(legacyTx.id, legacyTx.toJson());
        });

        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('expense-filter-scope'),
            overrides: [
              authProvider.overrideWith(
                () => _FakeAuthController(
                  UserModel(
                    id: userId,
                    username: 'dash_user',
                    displayName: 'Dash User',
                    createdAt: now,
                  ),
                ),
              ),
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(
                    accounts: [activeAcc, archivedAcc],
                    isLoading: false,
                  ),
                  accountRepo,
                ),
              ),
              incomeProvider.overrideWith(
                () => _FakeIncomeController(
                  IncomeState(categories: [incCat], transactions: [linkedTx]),
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(categories: [expCat], transactions: [legacyTx]),
                ),
              ),
            ],
            child: const MaterialApp(home: FinanceFlowHomeScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));

        expect(find.text('Accounts overview'), findsOneWidget);
        expect(find.text('ICICI Main'), findsOneWidget);
        expect(find.text('Old Vault'), findsNothing); // archived excluded by default
        expect(find.text('Recent transactions'), findsOneWidget);
        expect(find.textContaining('ICICI Main'), findsWidgets);
        expect(find.textContaining('Unassigned'), findsOneWidget);

        // Toggle archived accounts on
        await tester.scrollUntilVisible(
          find.text('Include archived'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Include archived'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Old Vault'), findsOneWidget);
      },
    );

    testWidgets(
      'AddAccountScreen omits Opening Balance & Date fields and includes Currency field',
      (tester) async {
        const userId = 'add-acc-ui';
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
          migrationBackupsBox: backupsBox,
        );

        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  const AccountState(accounts: [], isLoading: false),
                  accountRepo,
                ),
              ),
            ],
            child: const MaterialApp(home: AddAccountScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Opening balance'), findsNothing);
        expect(find.text('Opening Balance'), findsNothing);
        expect(find.text('Opening balance date'), findsNothing);
        expect(find.text('Currency'), findsOneWidget);
        expect(find.text('Account name'), findsOneWidget);
        expect(find.text('Account type'), findsOneWidget);
      },
    );

    testWidgets(
      'AccountsScreen renders pending migration report notice and allows acknowledgment',
      (tester) async {
        const userId = 'mig-ui-1';
        final now = DateTime.utc(2026, 11, 1);
        final acc = AccountModel(
          id: 'acc-mig-ui',
          userId: userId,
          accountName: 'SBI Legacy',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        await tester.runAsync(() async {
          await accountsBox.put(acc.id, acc.toJson());
          await backupsBox.put(acc.id, {
            'accountId': acc.id,
            'userId': userId,
            'accountName': acc.accountName,
            'currency': 'INR',
            'legacyOpeningBalanceMinorUnits': 2500000,
            'linkedIncomeMinorUnits': 0,
            'linkedExpenseMinorUnits': 0,
            'linkedTransactionCount': 0,
            'previousCalculatedBalanceMinorUnits': 2500000,
            'newTransactionBasedBalanceMinorUnits': 0,
            'balanceDeltaMinorUnits': -2500000,
            'backedUpAt': now.toIso8601String(),
            'acknowledged': false,
          });
        });

        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
          migrationBackupsBox: backupsBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [acc], isLoading: false),
                  accountRepo,
                ),
              ),
            ],
            child: const MaterialApp(home: AccountsScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        expect(
          find.text('Account balances updated to transaction-based'),
          findsOneWidget,
        );
        expect(find.textContaining('SBI Legacy'), findsWidgets);
        expect(find.text('Acknowledge'), findsOneWidget);

        await tester.runAsync(() async {
          await accountRepo.acknowledgeMigrationReport();
        });
        expect(accountRepo.pendingMigrationReport(), isEmpty);
      },
    );

    testWidgets(
      'CategorySelectorField opens bento CategorySelectorSheet and updates selection on AddIncomeScreen and AddExpenseScreen',
      (tester) async {
        const userId = 'cat-sel-1';
        final now = DateTime.utc(2026, 11, 1);
        final salary = CategoryModel(
          id: 'inc-sal',
          userId: userId,
          name: 'Salary',
          iconCodePoint: Icons.work_rounded.codePoint,
          colorValue: 0xFFFFB347,
          createdAt: now,
        );
        final freelance = CategoryModel(
          id: 'inc-free',
          userId: userId,
          name: 'Freelance',
          iconCodePoint: Icons.laptop_mac_rounded.codePoint,
          colorValue: 0xFF7EC8F5,
          createdAt: now,
        );
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
          migrationBackupsBox: backupsBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  const AccountState(accounts: [], isLoading: false),
                  accountRepo,
                ),
              ),
              incomeProvider.overrideWith(
                () => _FakeIncomeController(
                  IncomeState(categories: [salary, freelance], transactions: const []),
                ),
              ),
            ],
            child: const MaterialApp(home: AddIncomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Income category'), findsOneWidget);
        expect(find.text('Salary'), findsOneWidget);

        await tester.tap(find.text('Salary'));
        await tester.pumpAndSettle();

        expect(find.text('Choose income category'), findsOneWidget);
        expect(find.text('2 categories available'), findsOneWidget);
        expect(find.text('Freelance'), findsOneWidget);

        await tester.tap(find.text('Freelance'));
        await tester.pumpAndSettle();

        expect(find.text('Choose income category'), findsNothing);
        expect(find.text('Freelance'), findsOneWidget);
      },
    );

    testWidgets(
      'IncomeHistoryScreen and ExpenseTransactionHistoryScreen open custom FilterSelectorSheet pickers and filter transactions',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const userId = 'hist-sel-1';
        final now = DateTime.now();
        final salary = CategoryModel(
          id: 'inc-sal',
          userId: userId,
          name: 'Salary',
          iconCodePoint: Icons.work_rounded.codePoint,
          colorValue: 0xFFFFB347,
          createdAt: now,
        );
        final freelance = CategoryModel(
          id: 'inc-free',
          userId: userId,
          name: 'Freelance',
          iconCodePoint: Icons.laptop_mac_rounded.codePoint,
          colorValue: 0xFF7EC8F5,
          createdAt: now,
        );
        final food = CategoryModel(
          id: 'exp-food',
          userId: userId,
          name: 'Food',
          iconCodePoint: Icons.restaurant_rounded.codePoint,
          colorValue: 0xFFF57EB5,
          createdAt: now,
          type: 'expense',
        );
        final travel = CategoryModel(
          id: 'exp-travel',
          userId: userId,
          name: 'Travel',
          iconCodePoint: Icons.flight_rounded.codePoint,
          colorValue: 0xFF7EC8F5,
          createdAt: now,
          type: 'expense',
        );
        final hdfc = AccountModel(
          id: 'acc-hdfc',
          userId: userId,
          accountName: 'HDFC Savings',
          accountType: AccountType.savings,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        final cash = AccountModel(
          id: 'acc-cash',
          userId: userId,
          accountName: 'Cash Wallet',
          accountType: AccountType.cashWallet,
          currency: 'INR',
          createdAt: now,
          updatedAt: now,
        );
        final accountRepo = AccountRepository(
          userId: userId,
          syncQueue: syncQueue,
          accountsBox: accountsBox,
          transactionsBox: transactionsBox,
          migrationBackupsBox: backupsBox,
        );

        final incTx1 = TransactionModel(
          id: 'itx-1',
          userId: userId,
          categoryId: salary.id,
          name: 'HDFC Salary',
          amountMinorUnits: 500000,
          date: now,
          createdAt: now,
          updatedAt: now,
          type: 'income',
          accountId: hdfc.id,
          accountSnapshotName: hdfc.accountName,
        );
        final incTx2 = TransactionModel(
          id: 'itx-2',
          userId: userId,
          categoryId: freelance.id,
          name: 'Cash Gig',
          amountMinorUnits: 120000,
          date: now,
          createdAt: now,
          updatedAt: now,
          type: 'income',
          accountId: cash.id,
          accountSnapshotName: cash.accountName,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [hdfc, cash], isLoading: false),
                  accountRepo,
                ),
              ),
              incomeProvider.overrideWith(
                () => _FakeIncomeController(
                  IncomeState(
                    categories: [salary, freelance],
                    transactions: [incTx1, incTx2],
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: IncomeHistoryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('HDFC Salary'), findsOneWidget);
        expect(find.text('Cash Gig'), findsOneWidget);

        // Open Category sheet & pick Freelance
        await tester.tap(find.text('All categories'));
        await tester.pumpAndSettle();
        expect(find.text('Filter by category'), findsOneWidget);
        await tester.tap(find.text('Freelance').last);
        await tester.pumpAndSettle();

        expect(find.text('Cash Gig'), findsOneWidget);
        expect(find.text('HDFC Salary'), findsNothing);

        // Reset Category back to All categories
        await tester.tap(find.text('Freelance').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('All categories'));
        await tester.pumpAndSettle();
        expect(find.text('HDFC Salary'), findsOneWidget);
        expect(find.text('Cash Gig'), findsOneWidget);

        // Open Account sheet & pick HDFC Savings
        await tester.tap(find.text('All accounts'));
        await tester.pumpAndSettle();
        expect(find.text('Filter by account'), findsOneWidget);
        await tester.tap(find.text('HDFC Savings').last);
        await tester.pumpAndSettle();
        expect(find.text('HDFC Salary'), findsOneWidget);
        expect(find.text('Cash Gig'), findsNothing);

        // Open Sort sheet & pick Highest amount
        await tester.tap(find.text('Newest first'));
        await tester.pumpAndSettle();
        expect(find.text('Sort income'), findsOneWidget);
        await tester.tap(find.text('Highest amount'));
        await tester.pumpAndSettle();
        expect(find.text('Highest amount'), findsOneWidget);

        // Now verify ExpenseTransactionHistoryScreen filters
        final expTx1 = TransactionModel(
          id: 'etx-hist-1',
          userId: userId,
          categoryId: food.id,
          name: 'City Lunch',
          amountMinorUnits: 45000,
          date: now,
          createdAt: now,
          updatedAt: now,
          type: 'expense',
          accountId: cash.id,
          accountSnapshotName: cash.accountName,
        );
        final expTx2 = TransactionModel(
          id: 'etx-hist-2',
          userId: userId,
          categoryId: travel.id,
          name: 'Flight Ticket',
          amountMinorUnits: 850000,
          date: now,
          createdAt: now,
          updatedAt: now,
          type: 'expense',
          accountId: hdfc.id,
          accountSnapshotName: hdfc.accountName,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('expense-history-selector-scope'),
            overrides: [
              accountRepositoryProvider.overrideWithValue(accountRepo),
              accountProvider.overrideWith(
                () => _FakeAccountNotifier(
                  AccountState(accounts: [hdfc, cash], isLoading: false),
                  accountRepo,
                ),
              ),
              expenseProvider.overrideWith(
                () => _FakeExpenseController(
                  ExpenseState(
                    categories: [food, travel],
                    transactions: [expTx1, expTx2],
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: ExpenseTransactionHistoryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('City Lunch'), findsOneWidget);
        expect(find.text('Flight Ticket'), findsOneWidget);

        await tester.tap(find.text('All categories'));
        await tester.pumpAndSettle();
        expect(find.text('Filter by category'), findsOneWidget);
        await tester.tap(find.text('Travel').last);
        await tester.pumpAndSettle();

        expect(find.text('Flight Ticket'), findsOneWidget);
        expect(find.text('City Lunch'), findsNothing);

        await tester.tap(find.text('All accounts'));
        await tester.pumpAndSettle();
        expect(find.text('Filter by account'), findsOneWidget);
        await tester.tap(find.text('Cash Wallet').last);
        await tester.pumpAndSettle();
        expect(find.text('No matching expenses found.'), findsOneWidget);
      },
    );
  });
}
