import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:financeflow/core/constants/app_colors.dart';
import 'package:financeflow/features/auth/providers/auth_provider.dart';
import 'package:financeflow/features/auth/repositories/auth_repository.dart';
import 'package:financeflow/features/auth/screens/register_screen.dart';
import 'package:financeflow/features/income/providers/income_provider.dart';
import 'package:financeflow/features/income/repositories/income_repository.dart';
import 'package:financeflow/features/income/screens/income_history_screen.dart';
import 'package:financeflow/features/shell/screens/auth_gate.dart';
import 'package:financeflow/features/shell/screens/financeflow_home_screen.dart';
import 'package:financeflow/models/category_model.dart';
import 'package:financeflow/models/transaction_model.dart';

class _MemorySessionStore implements SessionStore {
  String? userId;

  @override
  Future<void> clear() async => userId = null;

  @override
  Future<String?> readUserId() async => userId;

  @override
  Future<void> writeUserId(String value) async => userId = value;
}

class _FakeIncomeController extends IncomeController {
  _FakeIncomeController(this.incomeState);

  final IncomeState incomeState;

  @override
  Future<IncomeState> build() async => incomeState;
}

Future<void> _waitForAuthentication(WidgetTester tester) async {
  await tester.pump();
  for (
    var attempt = 0;
    attempt < 120 &&
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    attempt++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

void main() {
  late Directory databaseDirectory;
  late Box<dynamic> users;
  late Box<dynamic> categories;
  late Box<dynamic> transactions;
  late _MemorySessionStore sessionStore;
  late AuthRepository repository;
  late IncomeRepository incomeRepository;

  setUp(() async {
    databaseDirectory = await Directory.systemTemp.createTemp(
      'financeflow_auth_',
    );
    Hive.init(databaseDirectory.path);
    users = await Hive.openBox<dynamic>('users');
    categories = await Hive.openBox<dynamic>('categories');
    transactions = await Hive.openBox<dynamic>('transactions');
    sessionStore = _MemorySessionStore();
    repository = AuthRepository(users: users, sessionStore: sessionStore);
    incomeRepository = IncomeRepository(
      categoriesBox: categories,
      transactionsBox: transactions,
    );
  });

  tearDown(() async {
    await Hive.close();
    if (await databaseDirectory.exists()) {
      await databaseDirectory.delete(recursive: true);
    }
  });

  test(
    'registration, uniqueness, hash storage, login, persistence, logout',
    () async {
      final user = await repository.register(
        username: 'maya_flow',
        password: 'securepass123',
      );
      expect(user.id, isNotEmpty);
      expect(user.username, 'maya_flow');

      final stored = users.get(user.id) as Map;
      final serialized = jsonEncode(stored);
      expect(serialized, contains(r'$2a$10$'));
      expect(serialized, isNot(contains('securepass123')));
      expect(stored['passwordHash'], isNot(contains('securepass123')));

      await expectLater(
        repository.register(username: 'MAYA_FLOW', password: 'securepass123'),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        repository.register(username: 'xy', password: 'securepass123'),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        repository.register(username: 'another_user', password: 'weak'),
        throwsA(isA<AuthException>()),
      );

      await expectLater(
        repository.login(username: 'maya_flow', password: 'wrongpass123'),
        throwsA(isA<AuthException>()),
      );
      final signedIn = await repository.login(
        username: 'MAYA_FLOW',
        password: 'securepass123',
      );
      expect(signedIn.id, user.id);

      await Hive.close();
      Hive.init(databaseDirectory.path);
      users = await Hive.openBox<dynamic>('users');
      repository = AuthRepository(users: users, sessionStore: sessionStore);
      expect((await repository.restoreSession())?.id, user.id);

      await repository.logout();
      expect(sessionStore.userId, isNull);
      expect(await repository.restoreSession(), isNull);
    },
  );

  test(
    'income CRUD, category moves, totals, dates and restart persistence',
    () async {
      const userId = 'income-user';
      var income = await incomeRepository.load(userId);
      expect(income.categories.map((category) => category.name).toList(), [
        'Salary',
        'Freelance',
        'Business',
        'Investments',
        'Sponsorship',
        'Rental Income',
        'Other Income',
      ]);
      final salary = income.categories.firstWhere(
        (category) => category.name == 'Salary',
      );
      final freelance = income.categories.firstWhere(
        (category) => category.name == 'Freelance',
      );
      final custom = await incomeRepository.createCategory(
        userId: userId,
        name: 'Creator payouts',
        iconCodePoint: Icons.payments_rounded.codePoint,
        colorValue: AppColors.peach.toARGB32(),
      );
      await expectLater(
        incomeRepository.createCategory(
          userId: userId,
          name: ' creator payouts ',
          iconCodePoint: Icons.payments_rounded.codePoint,
          colorValue: AppColors.peach.toARGB32(),
        ),
        throwsA(isA<IncomeException>()),
      );

      final now = DateTime.now();
      await incomeRepository.saveTransaction(
        userId: userId,
        categoryId: salary.id,
        name: 'Monthly salary',
        amountMinorUnits: 5000075,
        date: now,
        description: 'November payroll',
        notes: 'Paid on time',
      );
      await incomeRepository.saveTransaction(
        userId: userId,
        categoryId: freelance.id,
        name: 'Website project',
        amountMinorUnits: 1500000,
        date: now.subtract(const Duration(days: 1)),
        description: 'Client payment',
        notes: '',
      );
      await incomeRepository.saveTransaction(
        userId: userId,
        categoryId: salary.id,
        name: 'Previous month salary',
        amountMinorUnits: 500000,
        date: DateTime(now.year, now.month - 1, 25),
        description: '',
        notes: '',
      );
      await incomeRepository.saveTransaction(
        userId: userId,
        categoryId: custom.id,
        name: 'Video sponsorship',
        amountMinorUnits: 800000,
        date: now,
        description: 'Brand collaboration',
        notes: '',
      );

      income = await incomeRepository.load(userId);
      expect(income.totalMinorUnits, 7800075);
      expect(income.monthlyTotal(month: now), 7300075);
      expect(income.totalForCategory(salary.id), 5500075);
      expect(income.transactionsForCategory(salary.id), hasLength(2));

      final original = income.transactions.firstWhere(
        (transaction) => transaction.name == 'Monthly salary',
      );
      await incomeRepository.saveTransaction(
        userId: userId,
        transactionId: original.id,
        categoryId: salary.id,
        name: 'Updated salary',
        amountMinorUnits: 4000050,
        date: now,
        description: 'Corrected payroll',
        notes: 'Updated',
      );
      income = await incomeRepository.load(userId);
      final updated = income.transactions.firstWhere(
        (transaction) => transaction.id == original.id,
      );
      expect(updated.name, 'Updated salary');
      expect(updated.createdAt, original.createdAt);
      expect(
        updated.updatedAt.isAfter(original.updatedAt) ||
            updated.updatedAt == original.updatedAt,
        isTrue,
      );
      expect(
        income.transactions.where(
          (transaction) => transaction.id == original.id,
        ),
        hasLength(1),
      );

      final renamedSalary = CategoryModel(
        id: salary.id,
        userId: salary.userId,
        name: 'Paycheck',
        iconCodePoint: salary.iconCodePoint,
        colorValue: salary.colorValue,
        createdAt: salary.createdAt,
        isDefault: salary.isDefault,
        defaultKey: salary.defaultKey,
      );
      await incomeRepository.updateCategory(renamedSalary);
      income = await incomeRepository.load(userId);
      expect(
        income.categories.where((category) => category.defaultKey == 'salary'),
        hasLength(1),
      );

      final customTransaction = income.transactions.firstWhere(
        (transaction) => transaction.categoryId == custom.id,
      );
      final otherIncome = income.categories.firstWhere(
        (category) => category.name == 'Other Income',
      );
      await incomeRepository.deleteCategoryAndMoveTransactions(
        userId: userId,
        categoryId: custom.id,
        targetCategoryId: otherIncome.id,
      );
      income = await incomeRepository.load(userId);
      expect(income.categoryById(custom.id), isNull);
      expect(
        income.transactions
            .firstWhere((transaction) => transaction.id == customTransaction.id)
            .categoryId,
        otherIncome.id,
      );
      expect(income.totalMinorUnits, 6800050);

      await expectLater(
        incomeRepository.deleteCategoryAndMoveTransactions(
          userId: userId,
          categoryId: freelance.id,
          targetCategoryId: otherIncome.id,
        ),
        throwsA(isA<IncomeException>()),
      );

      final freelanceTransaction = income.transactions.firstWhere(
        (transaction) => transaction.categoryId == freelance.id,
      );
      await incomeRepository.deleteTransaction(userId, freelanceTransaction.id);
      income = await incomeRepository.load(userId);
      expect(
        income.transactions.any(
          (transaction) => transaction.id == freelanceTransaction.id,
        ),
        isFalse,
      );
      expect(income.totalMinorUnits, 5300050);

      await Hive.close();
      Hive.init(databaseDirectory.path);
      categories = await Hive.openBox<dynamic>('categories');
      transactions = await Hive.openBox<dynamic>('transactions');
      incomeRepository = IncomeRepository(
        categoriesBox: categories,
        transactionsBox: transactions,
      );
      income = await incomeRepository.load(userId);
      expect(income.totalMinorUnits, 5300050);
      expect(income.transactions, hasLength(3));
    },
  );

  testWidgets(
    'income history searches, filters categories, and sorts amounts',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.now();
      final salary = CategoryModel(
        id: 'salary-id',
        userId: 'history-user',
        name: 'Salary',
        iconCodePoint: Icons.work_rounded.codePoint,
        colorValue: AppColors.peach.toARGB32(),
        createdAt: now,
        isDefault: true,
        defaultKey: 'salary',
      );
      final freelance = CategoryModel(
        id: 'freelance-id',
        userId: 'history-user',
        name: 'Freelance',
        iconCodePoint: Icons.laptop_mac_rounded.codePoint,
        colorValue: AppColors.skyBlue.toARGB32(),
        createdAt: now,
        isDefault: true,
        defaultKey: 'freelance',
      );
      final incomeState = IncomeState(
        categories: [salary, freelance],
        transactions: [
          TransactionModel(
            id: 'salary-tx',
            userId: salary.userId,
            categoryId: salary.id,
            name: 'November payroll',
            amountMinorUnits: 4500000,
            date: now,
            createdAt: now,
            updatedAt: now,
            description: 'Monthly salary',
          ),
          TransactionModel(
            id: 'freelance-tx',
            userId: salary.userId,
            categoryId: freelance.id,
            name: 'Website project',
            amountMinorUnits: 1500000,
            date: now.subtract(const Duration(days: 1)),
            createdAt: now,
            updatedAt: now,
            description: 'Client invoice',
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            incomeProvider.overrideWith(
              () => _FakeIncomeController(incomeState),
            ),
          ],
          child: const MaterialApp(home: IncomeHistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('November payroll'), findsOneWidget);
      expect(find.text('Website project'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'client invoice');
      await tester.pumpAndSettle();
      expect(find.text('Website project'), findsOneWidget);
      expect(find.text('November payroll'), findsNothing);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Newest first'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Highest amount').last);
      await tester.pumpAndSettle();
      final salaryPosition = tester
          .getTopLeft(find.text('November payroll'))
          .dy;
      final freelancePosition = tester
          .getTopLeft(find.text('Website project'))
          .dy;
      expect(salaryPosition, lessThan(freelancePosition));

      await tester.tap(find.text('All categories'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Freelance').last);
      await tester.pumpAndSettle();
      expect(find.text('Website project'), findsOneWidget);
      expect(find.text('November payroll'), findsNothing);
    },
  );

  testWidgets(
    'empty and mismatched registration fields show validation errors',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: RegisterScreen(onRegistered: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Username is required.'), findsOneWidget);
      expect(find.text('Password is required.'), findsOneWidget);
      expect(find.text('Please confirm your password.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'maya',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'securepass123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm password'),
        'different123',
      );
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match.'), findsOneWidget);
    },
  );

  testWidgets('protected shell does not show dashboard without a session', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: FinanceFlowHomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Your money, in focus'), findsNothing);
  });

  testWidgets('login opens protected dashboard and profile logout closes it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(
      () =>
          repository.register(username: 'maya_flow', password: 'securepass123'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          incomeProvider.overrideWith(
            () => _FakeIncomeController(
              const IncomeState(categories: [], transactions: []),
            ),
          ),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'maya_flow',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'securepass123',
    );
    await tester.tap(find.text('Log in'));
    await _waitForAuthentication(tester);
    expect(find.text('Your money, in focus'), findsOneWidget);
    expect((await repository.restoreSession())?.username, 'maya_flow');

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Log out'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Your money, in focus'), findsNothing);
    expect(await repository.restoreSession(), isNull);
  });
}
