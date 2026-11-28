import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/services/sync_payload.dart';
import '../../../core/services/sync_queue_service.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';

class ExpenseState {
  const ExpenseState({required this.categories, required this.transactions});

  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;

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

  int get totalMinorUnits => transactions.fold<int>(
    0,
    (sum, transaction) => sum + transaction.amountMinorUnits,
  );

  int totalForCategory(String categoryId) => transactions
      .where((transaction) => transaction.categoryId == categoryId)
      .fold<int>(0, (sum, transaction) => sum + transaction.amountMinorUnits);

  List<TransactionModel> transactionsForCategory(String categoryId) =>
      transactions
          .where((transaction) => transaction.categoryId == categoryId)
          .toList(growable: false);

  CategoryModel? categoryById(String categoryId) =>
      categories.where((category) => category.id == categoryId).firstOrNull;

  DateTime? lastTransactionDate(String categoryId) {
    final matches = transactions.where(
      (transaction) => transaction.categoryId == categoryId,
    );
    return matches.isEmpty ? null : matches.first.date;
  }
}

class ExpenseRepository {
  ExpenseRepository({
    required this.categoriesBox,
    required this.transactionsBox,
    this.accountsBox,
    this.syncQueue,
    this.cloudSyncEnabled = false,
  });

  final Box<dynamic> categoriesBox;
  final Box<dynamic> transactionsBox;
  final Box<dynamic>? accountsBox;
  final SyncQueueService? syncQueue;
  final bool cloudSyncEnabled;
  static const Uuid _uuid = Uuid();

  static const List<(String, IconData, Color)> defaultCategories = [
    ('Education', Icons.school_rounded, AppColors.darkViolet),
    ('University Fees', Icons.account_balance_rounded, AppColors.darkIceBlue),
    ('Visa Fees', Icons.flight_takeoff_rounded, AppColors.darkRosePink),
    ('Accommodation', Icons.home_rounded, AppColors.primaryPeach),
    ('Shopping', Icons.shopping_bag_rounded, AppColors.chartExpense),
    ('Travel', Icons.flight_rounded, AppColors.darkMint),
    ('Food', Icons.restaurant_rounded, AppColors.catRental),
    ('Transportation', Icons.directions_car_rounded, AppColors.chartBalance),
    ('Healthcare', Icons.medical_services_rounded, AppColors.chartIncome),
    ('Bills & Utilities', Icons.receipt_long_rounded, AppColors.catBusiness),
    ('Entertainment', Icons.movie_rounded, AppColors.catSponsorship),
    ('Personal Expenses', Icons.person_rounded, AppColors.darkPeach),
    ('Subscriptions', Icons.subscriptions_rounded, AppColors.catFreelance),
    ('Family Expenses', Icons.family_restroom_rounded, AppColors.catInvestment),
    ('Other Expenses', Icons.category_rounded, AppColors.catOther),
  ];

  Future<ExpenseState> load(String userId) async {
    await _ensureDefaults(userId);
    final categories =
        categoriesBox.values
            .whereType<Map>()
            .where(
              (value) =>
                  value['userId'] == userId &&
                  (value['type'] ?? 'expense') == 'expense' &&
                  value['deletedAt'] == null,
            )
            .map(CategoryModel.fromJson)
            .toList()
          ..sort((a, b) {
            if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
            if (a.isDefault && b.isDefault) {
              final aOrder = defaultCategories.indexWhere(
                (item) => item.$1 == a.name,
              );
              final bOrder = defaultCategories.indexWhere(
                (item) => item.$1 == b.name,
              );
              if (aOrder >= 0 && bOrder >= 0) return aOrder.compareTo(bOrder);
            }
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final categoryIds = categories.map((category) => category.id).toSet();
    final transactions =
        transactionsBox.values
            .whereType<Map>()
            .where(
              (value) =>
                  value['userId'] == userId &&
                  (value['type'] ?? 'expense') == 'expense' &&
                  value['deletedAt'] == null &&
                  categoryIds.contains(value['categoryId']),
            )
            .map(TransactionModel.fromJson)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));

    return ExpenseState(categories: categories, transactions: transactions);
  }

  Future<CategoryModel> createCategory({
    required String userId,
    required String name,
    required int iconCodePoint,
    required int colorValue,
  }) async {
    _validateCategoryName(name);
    if (_findCategoryByName(userId, name) != null) {
      throw const ExpenseException('A category with this name already exists.');
    }
    final category = CategoryModel(
      id: _uuid.v4(),
      userId: userId,
      name: name.trim(),
      iconCodePoint: iconCodePoint,
      colorValue: colorValue,
      createdAt: DateTime.now().toUtc(),
      type: 'expense',
    );
    final now = DateTime.now().toUtc();
    final record = {
      ...category.toJson(),
      'syncStatus': cloudSyncEnabled ? syncPending : syncLocalOnly,
      'localUpdatedAt': now.toIso8601String(),
      'version': 0,
    };
    await categoriesBox.put(category.id, record);
    if (cloudSyncEnabled) {
      await syncQueue?.enqueue(
        userId: userId,
        entityType: 'expenseCategory',
        clientId: category.stableClientId,
        operation: 'CREATE',
        payload: syncCategoryPayload(record),
      );
    }
    return CategoryModel.fromJson(record);
  }

  Future<void> updateCategory(CategoryModel category) async {
    _validateCategoryName(category.name);
    final duplicate = _findCategoryByName(category.userId, category.name);
    if (duplicate != null && duplicate.id != category.id) {
      throw const ExpenseException('A category with this name already exists.');
    }
    final previous = categoriesBox.get(category.id);
    if (previous is! Map || previous['userId'] != category.userId) {
      throw const ExpenseException('This expense category is unavailable.');
    }
    final now = DateTime.now().toUtc();
    final record = {
      ...Map<String, Object?>.from(previous),
      ...category.copyWith(type: 'expense').toJson(),
      'clientId': previous['clientId'] ?? category.stableClientId,
      'serverId': previous['serverId'],
      'serverUpdatedAt': previous['serverUpdatedAt'],
      'syncStatus': cloudSyncEnabled
          ? syncPending
          : (previous['syncStatus'] ?? syncLocalOnly),
      'localUpdatedAt': now.toIso8601String(),
      'version': previous['version'] as int? ?? 0,
    };
    await categoriesBox.put(category.id, record);
    if (cloudSyncEnabled) {
      await syncQueue?.enqueue(
        userId: category.userId,
        entityType: 'expenseCategory',
        clientId: record['clientId'] as String,
        operation: previous['serverId'] == null && !category.isDefault
            ? 'CREATE'
            : 'UPDATE',
        baseVersion: category.isDefault
            ? (previous['version'] as int? ?? 1).clamp(1, 0x7fffffff)
            : previous['version'] as int? ?? 0,
        payload: syncCategoryPayload(record),
      );
    }
  }

  Future<void> deleteCategoryAndMoveTransactions({
    required String userId,
    required String categoryId,
    required String targetCategoryId,
  }) async {
    final category = _category(userId, categoryId);
    if (category.isDefault) {
      throw const ExpenseException('Default categories cannot be deleted.');
    }
    _category(userId, targetCategoryId);

    final updates = <String, Map<String, Object?>>{};
    for (final entry in transactionsBox.toMap().entries) {
      final value = entry.value;
      if (value is Map &&
          value['userId'] == userId &&
          value['categoryId'] == categoryId &&
          (value['type'] ?? 'expense') == 'expense') {
        updates[entry.key.toString()] = {
          ...Map<String, Object?>.from(value),
          'categoryId': targetCategoryId,
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        };
      }
    }
    for (final entry in updates.entries) {
      final before = transactionsBox.get(entry.key);
      final record = {
        ...entry.value,
        'syncStatus': cloudSyncEnabled
            ? syncPending
            : (before is Map ? before['syncStatus'] : syncLocalOnly),
        'localUpdatedAt': DateTime.now().toUtc().toIso8601String(),
      };
      await transactionsBox.put(entry.key, record);
      if (cloudSyncEnabled) {
        final categoryRecord = categoriesBox.get(targetCategoryId);
        await syncQueue?.enqueue(
          userId: userId,
          entityType: 'expenseTransaction',
          clientId: (record['clientId'] ?? record['id']).toString(),
          operation: 'UPDATE',
          baseVersion: (before is Map ? before['version'] as int? : null) ?? 0,
          payload: syncTransactionPayload(
            record,
            categoryRecord is Map ? categoryRecord : null,
          ),
        );
      }
    }
    final removed = categoriesBox.get(categoryId) as Map;
    if (cloudSyncEnabled) {
      final now = DateTime.now().toUtc();
      final tombstone = {
        ...Map<String, Object?>.from(removed),
        'syncStatus': syncPending,
        'deletedAt': now.toIso8601String(),
        'localUpdatedAt': now.toIso8601String(),
      };
      await categoriesBox.put(categoryId, tombstone);
      final operationId = await syncQueue?.enqueue(
        userId: userId,
        entityType: 'expenseCategory',
        clientId: (tombstone['clientId'] ?? categoryId).toString(),
        operation: 'DELETE',
        baseVersion: tombstone['version'] as int? ?? 0,
        payload: syncCategoryPayload(tombstone),
      );
      if (operationId == '') await categoriesBox.delete(categoryId);
    } else {
      await categoriesBox.delete(categoryId);
    }
  }

  Future<void> saveTransaction({
    required String userId,
    String? transactionId,
    required String categoryId,
    required String name,
    required int amountMinorUnits,
    required DateTime date,
    required String description,
    required String notes,
    // Phase 12 — optional; null for legacy/unassigned transactions.
    String? accountId,
    String? accountClientId,
    String? accountServerId,
    String? accountSnapshotName,
    String? currency,
  }) async {
    _category(userId, categoryId);
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw const ExpenseException('Enter an expense name.');
    }
    if (amountMinorUnits <= 0) {
      throw const ExpenseException('Amount must be greater than zero.');
    }

    final now = DateTime.now().toUtc();
    final existing = transactionId == null
        ? null
        : _transaction(userId, transactionId);
    final previous = transactionId == null
        ? null
        : transactionsBox.get(transactionId);

    final previousAccountId =
        previous is Map ? previous['accountId'] as String? : null;
    final resolvedAccountId = accountId ?? previousAccountId;
    final accountChanged =
        accountId != null && accountId != previousAccountId;
    var resolvedAccountClientId = accountClientId ??
        (accountChanged || previous is! Map
            ? null
            : previous['accountClientId'] as String?);
    var resolvedAccountServerId = accountServerId ??
        (accountChanged || previous is! Map
            ? null
            : previous['accountServerId'] as String?);
    var resolvedAccountSnapshot = accountSnapshotName ??
        (accountChanged || previous is! Map
            ? null
            : previous['accountSnapshotName'] as String?);
    var resolvedCurrency =
        currency ??
        (previous is Map ? previous['currency'] as String? : null) ??
        'INR';

    if (resolvedAccountId != null && accountsBox != null) {
      final isSameAsPrevious =
          previous is Map && previous['accountId'] == resolvedAccountId;
      final account = _validateAccount(
        userId: userId,
        accountId: resolvedAccountId,
        allowArchived: isSameAsPrevious,
      );
      final accountCurrency =
          (account['currency'] as String? ?? 'INR').toUpperCase();
      if (currency != null && currency.toUpperCase() != accountCurrency) {
        throw ExpenseException(
          'Transaction currency ($currency) does not match account currency ($accountCurrency).',
        );
      }
      resolvedCurrency = accountCurrency;
      resolvedAccountClientId ??=
          (account['clientId'] ?? account['id'])?.toString();
      resolvedAccountServerId ??= account['serverId']?.toString();
      resolvedAccountSnapshot ??= account['accountName']?.toString();
    }

    final transaction = TransactionModel(
      id: transactionId ?? _uuid.v4(),
      userId: userId,
      categoryId: categoryId,
      name: normalizedName,
      amountMinorUnits: amountMinorUnits,
      date: DateTime(date.year, date.month, date.day),
      description: description.trim(),
      notes: notes.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      type: 'expense',
      currency: resolvedCurrency,
      clientId: previous is Map
          ? previous['clientId'] as String? ?? transactionId
          : transactionId,
      serverId: previous is Map ? previous['serverId'] as String? : null,
      syncStatus: cloudSyncEnabled
          ? syncPending
          : (previous is Map
                ? previous['syncStatus'] as String? ?? syncLocalOnly
                : syncLocalOnly),
      localUpdatedAt: now,
      serverUpdatedAt: previous is Map && previous['serverUpdatedAt'] is String
          ? DateTime.tryParse(previous['serverUpdatedAt'] as String)
          : null,
      version: previous is Map ? previous['version'] as int? ?? 0 : 0,
      // Phase 12
      accountId: resolvedAccountId,
      accountClientId: resolvedAccountClientId,
      accountServerId: resolvedAccountServerId,
      accountSnapshotName: resolvedAccountSnapshot,
    );
    final record = transaction.toJson();
    await transactionsBox.put(transaction.id, record);
    if (cloudSyncEnabled) {
      final categoryRecord = categoriesBox.get(categoryId);
      await syncQueue?.enqueue(
        userId: userId,
        entityType: 'expenseTransaction',
        clientId: transaction.stableClientId,
        operation: previous is Map && previous['serverId'] != null
            ? 'UPDATE'
            : 'CREATE',
        baseVersion: previous is Map ? previous['version'] as int? ?? 0 : 0,
        payload: syncTransactionPayload(
          record,
          categoryRecord is Map ? categoryRecord : null,
        ),
      );
    }
  }

  Future<void> deleteTransaction(String userId, String transactionId) async {
    _transaction(userId, transactionId);
    final record = transactionsBox.get(transactionId);
    if (record is! Map) return;
    if (cloudSyncEnabled) {
      final now = DateTime.now().toUtc();
      final tombstone = {
        ...Map<String, Object?>.from(record),
        'syncStatus': syncPending,
        'deletedAt': now.toIso8601String(),
        'localUpdatedAt': now.toIso8601String(),
      };
      await transactionsBox.put(transactionId, tombstone);
      final category = categoriesBox.get(record['categoryId']);
      final operationId = await syncQueue?.enqueue(
        userId: userId,
        entityType: 'expenseTransaction',
        clientId: (record['clientId'] ?? transactionId).toString(),
        operation: 'DELETE',
        baseVersion: record['version'] as int? ?? 0,
        payload: syncTransactionPayload(
          tombstone,
          category is Map ? category : null,
        ),
      );
      if (operationId == '') await transactionsBox.delete(transactionId);
    } else {
      await transactionsBox.delete(transactionId);
    }
  }

  CategoryModel _category(String userId, String categoryId) {
    final record = categoriesBox.get(categoryId);
    if (record is! Map ||
        record['userId'] != userId ||
        (record['type'] ?? 'expense') != 'expense') {
      throw const ExpenseException(
        'The selected expense category is unavailable.',
      );
    }
    return CategoryModel.fromJson(record);
  }

  TransactionModel? _transaction(String userId, String transactionId) {
    final record = transactionsBox.get(transactionId);
    if (record is! Map || record['userId'] != userId) {
      throw const ExpenseException('This expense transaction is unavailable.');
    }
    return TransactionModel.fromJson(record);
  }

  Map<dynamic, dynamic> _validateAccount({
    required String userId,
    required String accountId,
    required bool allowArchived,
  }) {
    final box = accountsBox!;
    Map<dynamic, dynamic>? found;
    for (final value in box.values) {
      if (value is Map &&
          value['id'] == accountId &&
          value['deletedAt'] == null) {
        found = value;
        break;
      }
    }
    if (found == null || found['userId'] != userId) {
      throw const ExpenseException('The selected account is unavailable.');
    }
    if (!allowArchived &&
        (found['isArchived'] == true || found['isActive'] == false)) {
      throw const ExpenseException(
        'Archived accounts cannot be used for new expenses.',
      );
    }
    return found;
  }

  CategoryModel? _findCategoryByName(String userId, String name) {
    final normalized = name.trim().toLowerCase();
    for (final value in categoriesBox.values) {
      if (value is Map &&
          value['userId'] == userId &&
          (value['type'] ?? 'expense') == 'expense' &&
          (value['name'] as String?)?.trim().toLowerCase() == normalized) {
        return CategoryModel.fromJson(value);
      }
    }
    return null;
  }

  void _validateCategoryName(String name) {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw const ExpenseException('Enter a category name.');
    }
    if (normalized.length > 32) {
      throw const ExpenseException(
        'Category names must be 32 characters or fewer.',
      );
    }
  }

  Future<void> _ensureDefaults(String userId) async {
    for (final (name, icon, color) in defaultCategories) {
      final defaultKey = name.toLowerCase().replaceAll(' ', '_');
      final existing = categoriesBox.values.whereType<Map>().firstWhere(
        (record) =>
            record['userId'] == userId &&
            record['type'] == 'expense' &&
            (record['defaultKey'] == defaultKey ||
                (record['defaultKey'] == null &&
                    record['isDefault'] == true &&
                    record['name'] == name)),
        orElse: () => const {},
      );
      if (existing.isNotEmpty) {
        continue;
      }
      if (_findCategoryByName(userId, name) != null) continue;
      final category = CategoryModel(
        id: _uuid.v4(),
        userId: userId,
        name: name,
        iconCodePoint: icon.codePoint,
        colorValue: color.toARGB32(),
        createdAt: DateTime.now().toUtc(),
        isDefault: true,
        defaultKey: defaultKey,
        type: 'expense',
      );
      await categoriesBox.put(category.id, category.toJson());
    }
  }
}

class ExpenseException implements Exception {
  const ExpenseException(this.message);
  final String message;

  @override
  String toString() => message;
}

extension CategoryModelCopy on CategoryModel {
  CategoryModel copyWith({String? type}) => CategoryModel(
    id: id,
    userId: userId,
    name: name,
    iconCodePoint: iconCodePoint,
    colorValue: colorValue,
    createdAt: createdAt,
    isDefault: isDefault,
    defaultKey: defaultKey,
    type: type ?? this.type,
  );
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
