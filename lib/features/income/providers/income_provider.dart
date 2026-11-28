import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/database_service.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../accounts/providers/account_provider.dart';
import '../../sync/providers/sync_provider.dart';
import '../repositories/income_repository.dart';

final incomeRepositoryProvider = Provider<IncomeRepository>((ref) {
  final user = ref.watch(authProvider).asData?.value;
  return IncomeRepository(
    categoriesBox: DatabaseService.categories,
    transactionsBox: DatabaseService.transactions,
    accountsBox: DatabaseService.accounts,
    syncQueue: ref.watch(syncQueueServiceProvider),
    cloudSyncEnabled: user?.cloudAccount ?? false,
  );
});

final incomeProvider = AsyncNotifierProvider<IncomeController, IncomeState>(
  IncomeController.new,
);

class IncomeController extends AsyncNotifier<IncomeState> {
  String? _userId;

  @override
  Future<IncomeState> build() async {
    final user = ref.watch(authProvider).asData?.value;
    _userId = user?.id;
    if (user == null) {
      return const IncomeState(categories: [], transactions: []);
    }
    return ref.watch(incomeRepositoryProvider).load(user.id);
  }

  Future<CategoryModel> createCategory({
    required String name,
    required int iconCodePoint,
    required int colorValue,
  }) async {
    final userId = _requireUserId();
    final result = await ref
        .read(incomeRepositoryProvider)
        .createCategory(
          userId: userId,
          name: name,
          iconCodePoint: iconCodePoint,
          colorValue: colorValue,
        );
    await refresh();
    _scheduleSync();
    return result;
  }

  Future<void> updateCategory(CategoryModel category) async {
    _requireUserId();
    await ref.read(incomeRepositoryProvider).updateCategory(category);
    await refresh();
    _scheduleSync();
  }

  Future<void> deleteCategoryAndMoveTransactions({
    required String categoryId,
    required String targetCategoryId,
  }) async {
    await ref
        .read(incomeRepositoryProvider)
        .deleteCategoryAndMoveTransactions(
          userId: _requireUserId(),
          categoryId: categoryId,
          targetCategoryId: targetCategoryId,
        );
    await refresh();
    _scheduleSync();
  }

  Future<void> saveTransaction({
    String? transactionId,
    required String categoryId,
    required String name,
    required int amountMinorUnits,
    required DateTime date,
    required String description,
    required String notes,
    // Phase 12
    String? accountId,
    String? accountClientId,
    String? accountServerId,
    String? accountSnapshotName,
    String? currency,
  }) async {
    await ref
        .read(incomeRepositoryProvider)
        .saveTransaction(
          userId          : _requireUserId(),
          transactionId   : transactionId,
          categoryId      : categoryId,
          name            : name,
          amountMinorUnits: amountMinorUnits,
          date            : date,
          description     : description,
          notes           : notes,
          accountId          : accountId,
          accountClientId    : accountClientId,
          accountServerId    : accountServerId,
          accountSnapshotName: accountSnapshotName,
          currency           : currency,
        );
    await refresh();
    ref.invalidate(accountProvider);
    _scheduleSync();
  }

  Future<void> deleteTransaction(String transactionId) async {
    await ref
        .read(incomeRepositoryProvider)
        .deleteTransaction(_requireUserId(), transactionId);
    await refresh();
    ref.invalidate(accountProvider);
    _scheduleSync();
  }

  Future<void> refresh() async {
    final userId = _requireUserId();
    state = const AsyncLoading<IncomeState>();
    state = await AsyncValue.guard(
      () => ref.read(incomeRepositoryProvider).load(userId),
    );
  }

  void _scheduleSync() {
    final user = ref.read(authProvider).asData?.value;
    if (user?.cloudAccount ?? false) {
      unawaited(ref.read(syncCoordinatorProvider).syncNow());
    }
  }

  String _requireUserId() {
    final userId = _userId;
    if (userId == null) throw StateError('Sign in before managing income.');
    return userId;
  }
}

extension IncomeCalculations on IncomeState {
  int monthlyTotal({DateTime? month}) {
    final selected = month ?? DateTime.now();
    return transactions
        .where(
          (transaction) =>
              transaction.date.year == selected.year &&
              transaction.date.month == selected.month,
        )
        .fold<int>(0, (sum, transaction) => sum + transaction.amountMinorUnits);
  }

  int totalForPeriod(DateTime startInclusive, DateTime endExclusive) {
    return transactions
        .where(
          (transaction) =>
              !transaction.date.isBefore(startInclusive) &&
              transaction.date.isBefore(endExclusive),
        )
        .fold<int>(0, (sum, transaction) => sum + transaction.amountMinorUnits);
  }

  CategoryModel? categoryById(String categoryId) {
    for (final category in categories) {
      if (category.id == categoryId) return category;
    }
    return null;
  }

  DateTime? lastTransactionDate(String categoryId) {
    final matching = transactions.where(
      (transaction) => transaction.categoryId == categoryId,
    );
    return matching.isEmpty ? null : matching.first.date;
  }
}

extension IterableIncomeMath on Iterable<TransactionModel> {
  int get totalMinorUnits =>
      fold<int>(0, (sum, transaction) => sum + transaction.amountMinorUnits);
}
