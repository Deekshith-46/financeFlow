import '../../../core/services/sync_payload.dart';
import '../../../core/services/sync_queue_service.dart';
import '../../../models/user_model.dart';
import '../../auth/repositories/auth_repository.dart';

class LegacyMigrationSummary {
  const LegacyMigrationSummary({
    required this.localUserId,
    required this.categoryCount,
    required this.transactionCount,
    required this.incomeCount,
    required this.expenseCount,
    required this.incomeMinorUnits,
    required this.expenseMinorUnits,
  });

  final String localUserId;
  final int categoryCount;
  final int transactionCount;
  final int incomeCount;
  final int expenseCount;
  final int incomeMinorUnits;
  final int expenseMinorUnits;

  int get netSavingsMinorUnits => incomeMinorUnits - expenseMinorUnits;
}

class LegacyMigrationService {
  const LegacyMigrationService({
    required this.usersBox,
    required this.categoriesBox,
    required this.transactionsBox,
    required this.queue,
    required this.authRepository,
  });

  final dynamic usersBox;
  final dynamic categoriesBox;
  final dynamic transactionsBox;
  final SyncQueueService queue;
  final AuthRepository authRepository;

  LegacyMigrationSummary? preview(UserModel cloudUser) {
    final candidate = usersBox.values.whereType<Map>().where((record) {
      return record['id']?.toString() != cloudUser.id &&
          record['cloudAccount'] != true &&
          record['migratedToCloudUserId'] == null &&
          (record['username']?.toString().toLowerCase() ?? '') ==
              cloudUser.username.toLowerCase() &&
          record['passwordHash'] is String;
    }).firstOrNull;
    if (candidate == null) return null;
    final localUserId = candidate['id'].toString();
    final categories = categoriesBox.values
        .whereType<Map>()
        .where((record) => record['userId'] == localUserId)
        .toList();
    final transactions = transactionsBox.values
        .whereType<Map>()
        .where((record) => record['userId'] == localUserId)
        .toList();
    var incomeCount = 0;
    var expenseCount = 0;
    var incomeMinorUnits = 0;
    var expenseMinorUnits = 0;
    for (final record in transactions) {
      final isExpense =
          (record['type']?.toString().toLowerCase() ?? 'income') == 'expense';
      final amount =
          record['amountMinorUnits'] as int? ??
          (((record['amount'] as num?)?.toDouble() ?? 0) * 100).round();
      if (isExpense) {
        expenseCount++;
        expenseMinorUnits += amount;
      } else {
        incomeCount++;
        incomeMinorUnits += amount;
      }
    }
    return LegacyMigrationSummary(
      localUserId: localUserId,
      categoryCount: categories.length,
      transactionCount: transactions.length,
      incomeCount: incomeCount,
      expenseCount: expenseCount,
      incomeMinorUnits: incomeMinorUnits,
      expenseMinorUnits: expenseMinorUnits,
    );
  }

  Future<LegacyMigrationSummary> migrate({
    required UserModel cloudUser,
    required LegacyMigrationSummary summary,
    required String localPassword,
  }) async {
    if (!await authRepository.verifyPassword(
      summary.localUserId,
      localPassword,
    )) {
      throw StateError('The local account password is incorrect.');
    }

    final categories = categoriesBox.toMap().entries.where((entry) {
      final value = entry.value;
      return value is Map &&
          value['userId'] == summary.localUserId &&
          value['deletedAt'] == null;
    }).toList();

    for (final entry in categories) {
      final old = Map<String, Object?>.from(entry.value as Map);
      final type = (old['type']?.toString() ?? 'income').toLowerCase();
      final defaultKey = old['defaultKey'] as String?;
      final isDefault = old['isDefault'] as bool? ?? false;
      final clientId = isDefault && defaultKey != null
          ? '$type:$defaultKey'
          : (old['clientId'] ?? old['id'] ?? entry.key).toString();
      final migrated = {
        ...old,
        'id': old['id']?.toString() ?? entry.key.toString(),
        'clientId': clientId,
        'serverId': null,
        'userId': cloudUser.id,
        'syncStatus': 'pending',
        'localUpdatedAt': DateTime.now().toUtc().toIso8601String(),
        'version': 0,
      };
      await categoriesBox.put(entry.key, migrated);
      await queue.enqueue(
        userId: cloudUser.id,
        entityType: type == 'expense' ? 'expenseCategory' : 'incomeCategory',
        clientId: clientId,
        operation: isDefault ? 'UPDATE' : 'CREATE',
        baseVersion: isDefault ? 1 : 0,
        payload: syncCategoryPayload(migrated),
      );
    }

    final transactions = transactionsBox.toMap().entries.where((entry) {
      final value = entry.value;
      return value is Map &&
          value['userId'] == summary.localUserId &&
          value['deletedAt'] == null;
    }).toList();
    for (final entry in transactions) {
      final old = Map<String, Object?>.from(entry.value as Map);
      final category = categoriesBox.get(old['categoryId']);
      if (category is! Map || category['userId'] != cloudUser.id) {
        continue;
      }
      final type = (old['type']?.toString().toLowerCase() ?? 'income');
      final clientId = (old['clientId'] ?? old['id'] ?? entry.key).toString();
      final migrated = {
        ...old,
        'id': old['id']?.toString() ?? entry.key.toString(),
        'clientId': clientId,
        'serverId': null,
        'userId': cloudUser.id,
        'syncStatus': 'pending',
        'localUpdatedAt': DateTime.now().toUtc().toIso8601String(),
        'version': 0,
      };
      await transactionsBox.put(entry.key, migrated);
      await queue.enqueue(
        userId: cloudUser.id,
        entityType: type == 'expense'
            ? 'expenseTransaction'
            : 'incomeTransaction',
        clientId: clientId,
        operation: 'CREATE',
        payload: syncTransactionPayload(migrated, category),
      );
    }

    final localUser = usersBox.get(summary.localUserId);
    if (localUser is Map) {
      final updated = Map<String, Object?>.from(localUser)
        ..remove('passwordHash')
        ..['migratedToCloudUserId'] = cloudUser.id;
      await usersBox.put(summary.localUserId, updated);
    }
    return summary;
  }
}
