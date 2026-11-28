import 'package:hive_ce_flutter/hive_flutter.dart';

import '../constants/app_strings.dart';

/// Owns the local Hive database lifecycle and typed box access.
///
/// Records are stored as JSON-compatible maps during the foundation phase;
/// feature models can be introduced without changing the box schema.
abstract final class DatabaseService {
  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static Future<void> initialize() async {
    if (_initialized) return;

    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox<dynamic>(AppStrings.databaseUsers),
      Hive.openBox<dynamic>(AppStrings.databaseCategories),
      Hive.openBox<dynamic>(AppStrings.databaseTransactions),
      Hive.openBox<dynamic>(AppStrings.databaseSyncOutbox),
      Hive.openBox<dynamic>(AppStrings.databaseAccounts),   // Phase 11
      Hive.openBox<dynamic>(AppStrings.databaseAccountMigrationBackups),
    ]);
    await migrateTransactionsForAccounts(Hive.box<dynamic>(AppStrings.databaseTransactions));
    await migrateAccountsRemoveOpeningBalance(
      Hive.box<dynamic>(AppStrings.databaseAccounts),
      Hive.box<dynamic>(AppStrings.databaseTransactions),
      Hive.box<dynamic>(AppStrings.databaseAccountMigrationBackups),
    );
    _initialized = true;
  }

  /// Idempotent Phase 12 migration: ensures every existing transaction record
  /// carries explicit nullable account association fields without modifying
  /// historical amounts, dates, categories, or assigning an arbitrary account.
  static Future<void> migrateTransactionsForAccounts(Box<dynamic> box) async {
    for (final entry in box.toMap().entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final needsMigration =
          !value.containsKey('accountId') ||
          !value.containsKey('accountClientId') ||
          !value.containsKey('accountServerId') ||
          !value.containsKey('accountSnapshotName');
      if (!needsMigration) continue;

      final migrated = Map<String, Object?>.from(value);
      migrated.putIfAbsent('accountId', () => null);
      migrated.putIfAbsent('accountClientId', () => null);
      migrated.putIfAbsent('accountServerId', () => null);
      migrated.putIfAbsent('accountSnapshotName', () => null);
      await box.put(entry.key, migrated);
    }
  }

  /// Idempotent migration removing legacy opening balance fields from accounts.
  ///
  /// Preserves a full recoverable backup (with linked transaction totals and
  /// balance delta) in [backupsBox] before stripping obsolete fields from
  /// [accountsBox]. Never deletes records and never creates fake income.
  static Future<List<Map<String, Object?>>> migrateAccountsRemoveOpeningBalance(
    Box<dynamic> accountsBox,
    Box<dynamic> transactionsBox,
    Box<dynamic> backupsBox,
  ) async {
    final report = <Map<String, Object?>>[];

    for (final entry in accountsBox.toMap().entries) {
      final raw = entry.value;
      if (raw is! Map) continue;

      final hasLegacyOpening = raw.containsKey('openingBalanceMinorUnits') ||
          raw.containsKey('openingBalanceDate');
      if (!hasLegacyOpening) continue;

      final accountId = (raw['id'] ?? entry.key).toString();
      final userId = raw['userId']?.toString() ?? '';
      final clientId = (raw['clientId'] ?? accountId).toString();
      final legacyOpening =
          (raw['openingBalanceMinorUnits'] as num?)?.toInt() ?? 0;

      var linkedIncome = 0;
      var linkedExpense = 0;
      var linkedCount = 0;

      for (final tx in transactionsBox.values.whereType<Map>()) {
        if (tx['userId'] != userId || tx['deletedAt'] != null) continue;
        final matches = tx['accountId'] == accountId ||
            (tx['accountClientId'] != null &&
                tx['accountClientId'] == clientId);
        if (!matches) continue;
        final amount = (tx['amountMinorUnits'] as num?)?.toInt() ?? 0;
        final type = (tx['type']?.toString() ?? '').toLowerCase();
        if (type == 'income') {
          linkedIncome += amount;
          linkedCount++;
        } else if (type == 'expense') {
          linkedExpense += amount;
          linkedCount++;
        }
      }

      final newBalance = linkedIncome - linkedExpense;
      final previousBalance = legacyOpening + newBalance;

      if (legacyOpening != 0 || !backupsBox.containsKey(accountId)) {
        final backupRecord = <String, Object?>{
          'accountId': accountId,
          'userId': userId,
          'accountName': raw['accountName']?.toString() ?? 'Account',
          'currency': raw['currency']?.toString() ?? 'INR',
          'legacyOpeningBalanceMinorUnits': legacyOpening,
          'legacyOpeningBalanceDate': raw['openingBalanceDate']?.toString(),
          'linkedIncomeMinorUnits': linkedIncome,
          'linkedExpenseMinorUnits': linkedExpense,
          'linkedTransactionCount': linkedCount,
          'previousCalculatedBalanceMinorUnits': previousBalance,
          'newTransactionBasedBalanceMinorUnits': newBalance,
          'balanceDeltaMinorUnits': newBalance - previousBalance,
          'backedUpAt': DateTime.now().toUtc().toIso8601String(),
          'acknowledged': legacyOpening == 0,
          'rawAccountSnapshot': Map<String, Object?>.from(raw),
        };
        if (!backupsBox.containsKey(accountId)) {
          await backupsBox.put(accountId, backupRecord);
        }
        if (legacyOpening != 0) {
          report.add(backupRecord);
        }
      }

      final cleaned = Map<String, Object?>.from(raw)
        ..remove('openingBalanceMinorUnits')
        ..remove('openingBalanceDate');
      await accountsBox.put(entry.key, cleaned);
    }

    return report;
  }

  static Box<dynamic> get users        => _box(AppStrings.databaseUsers);
  static Box<dynamic> get categories   => _box(AppStrings.databaseCategories);
  static Box<dynamic> get transactions => _box(AppStrings.databaseTransactions);
  static Box<dynamic> get syncOutbox   => _box(AppStrings.databaseSyncOutbox);
  static Box<dynamic> get accounts     => _box(AppStrings.databaseAccounts);
  static Box<dynamic> get accountMigrationBackups =>
      _box(AppStrings.databaseAccountMigrationBackups);

  static Box<dynamic> _box(String name) {
    if (!_initialized || !Hive.isBoxOpen(name)) {
      throw StateError('Database box "$name" requested before initialization.');
    }
    return Hive.box<dynamic>(name);
  }
}
