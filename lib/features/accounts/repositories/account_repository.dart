import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/database_service.dart';
import '../../../core/services/sync_queue_service.dart';
import '../../../models/account_model.dart';
import '../../../models/transaction_model.dart';

/// Local-first account repository.
///
/// All writes go to Hive first, then enqueue a sync operation.
/// No floating-point arithmetic — every monetary value is in minor units.
class AccountRepository {
  AccountRepository({
    required this.userId,
    required this.syncQueue,
    this.accountsBox,
    this.transactionsBox,
    this.migrationBackupsBox,
  });

  final String userId;
  final SyncQueueService syncQueue;
  final Box<dynamic>? accountsBox;
  final Box<dynamic>? transactionsBox;
  final Box<dynamic>? migrationBackupsBox;

  static const _uuid = Uuid();

  Box<dynamic> get _box => accountsBox ?? DatabaseService.accounts;
  Box<dynamic> get _txBox => transactionsBox ?? DatabaseService.transactions;
  Box<dynamic>? get _backupsBox => migrationBackupsBox ??
      (DatabaseService.isInitialized
          ? DatabaseService.accountMigrationBackups
          : null);

  // ── Read ──────────────────────────────────────────────────────────────────

  /// All non-deleted accounts for this user, ordered by creation date.
  List<AccountModel> all({bool includeArchived = true}) {
    final list = _box.values
        .whereType<Map>()
        .where((m) =>
            m['userId'] == userId &&
            m['deletedAt'] == null)
        .map((m) => AccountModel.fromJson(m))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return includeArchived ? list : list.where((a) => !a.isArchived).toList();
  }

  /// Find a single account by its local id. Returns null if not found.
  AccountModel? byId(String id) {
    for (final entry in _box.toMap().entries) {
      final v = entry.value;
      if (v is Map && v['userId'] == userId && v['id'] == id && v['deletedAt'] == null) {
        return AccountModel.fromJson(v);
      }
    }
    return null;
  }

  // ── Balance (pure integer arithmetic) ────────────────────────────────────

  /// Computes the current balance for [account] from local transactions.
  ///
  /// currentBalance = SUM(income where accountId = this)
  ///                + SUM(transfers_in where toAccountId = this)      [Phase 13]
  ///                - SUM(expenses where accountId = this)
  ///                - SUM(transfers_out where fromAccountId = this)   [Phase 13]
  ///                + SUM(adjustments where accountId = this)         [Phase 13]
  AccountBalanceSummary balanceSummary(AccountModel account) {
    int totalIncome   = 0;
    int totalExpense  = 0;
    int incomeCount   = 0;
    int expenseCount  = 0;

    for (final v in _txBox.values.whereType<Map>()) {
      if (v['userId'] != userId) continue;
      if (v['deletedAt'] != null) continue;
      if (!_matchesAccount(v, account)) continue;
      final txCurrency = (v['currency'] as String?)?.toUpperCase();
      if (txCurrency != null && txCurrency != account.currency.toUpperCase()) {
        continue;
      }

      final amount = (v['amountMinorUnits'] as num?)?.toInt() ?? 0;
      final type   = (v['type'] as String? ?? '').toLowerCase();
      if (type == 'income') {
        totalIncome += amount;
        incomeCount++;
      } else if (type == 'expense') {
        totalExpense += amount;
        expenseCount++;
      }
    }

    return AccountBalanceSummary(
      accountId               : account.id,
      totalIncomeMinorUnits   : totalIncome,
      totalExpenseMinorUnits  : totalExpense,
      transfersInMinorUnits   : 0, // Phase 13
      transfersOutMinorUnits  : 0, // Phase 13
      adjustmentsMinorUnits   : 0, // Phase 13
      incomeCount             : incomeCount,
      expenseCount            : expenseCount,
      transactionCount        : incomeCount + expenseCount,
    );
  }

  bool _matchesAccount(Map<dynamic, dynamic> tx, AccountModel account) {
    final txAccountId = tx['accountId']?.toString();
    if (txAccountId == account.id) return true;
    final txClientId = tx['accountClientId']?.toString();
    if (txClientId != null && txClientId == account.stableClientId) return true;
    final txServerId = tx['accountServerId']?.toString();
    if (txServerId != null &&
        account.serverId != null &&
        txServerId == account.serverId) {
      return true;
    }
    return false;
  }

  /// Returns whether any non-deleted transactions reference [accountId].
  bool hasLinkedTransactions(String accountId) {
    final account = byId(accountId);
    for (final v in _txBox.values.whereType<Map>()) {
      if (v['userId'] != userId || v['deletedAt'] != null) continue;
      if (v['accountId'] == accountId) return true;
      if (account != null && _matchesAccount(v, account)) return true;
    }
    return false;
  }

  /// Total balance across all active non-archived accounts in [currency].
  /// Accounts in other currencies are skipped — no implicit conversion.
  int totalBalanceMinorUnits({required String currency}) {
    int total = 0;
    for (final account in all(includeArchived: false)) {
      if (account.currency != currency) continue;
      total += balanceSummary(account).currentBalanceMinorUnits;
    }
    return total;
  }

  // ── Write ─────────────────────────────────────────────────────────────────

  /// Create a new account locally and enqueue for cloud sync.
  /// New accounts always initialize with a calculated balance of zero.
  Future<AccountModel> create({
    required String      accountName,
    required AccountType accountType,
    required String      currency,
    String?  institutionName,
    String?  accountNumberLastFour,
    int?     iconCodePoint,
    int?     colorValue,
    String?  description,
    String?  notes,
  }) async {
    final id       = _uuid.v4();
    final clientId = id;
    final now      = DateTime.now().toUtc();

    final account = AccountModel(
      id                       : id,
      userId                   : userId,
      clientId                 : clientId,
      accountName              : accountName,
      accountType              : accountType,
      institutionName          : institutionName          ?? '',
      accountNumberLastFour    : accountNumberLastFour,
      currency                 : currency,
      iconCodePoint            : iconCodePoint  ?? 0xe559,
      colorValue               : colorValue     ?? 0xFF6EADE5,
      description              : description    ?? '',
      notes                    : notes          ?? '',
      isActive                 : true,
      isArchived               : false,
      syncStatus               : syncPending,
      version                  : 1,
      createdAt                : now,
      updatedAt                : now,
    );

    await _box.put(id, account.toJson());

    await syncQueue.enqueue(
      userId    : userId,
      entityType: 'account',
      clientId  : clientId,
      operation : 'CREATE',
      baseVersion: 0,
      payload   : _syncPayload(account),
    );

    return account;
  }

  /// Update an existing account locally and enqueue for cloud sync.
  Future<AccountModel> update(
    String id, {
    String?      accountName,
    AccountType? accountType,
    String?      institutionName,
    String?      accountNumberLastFour,
    String?      currency,
    int?         iconCodePoint,
    int?         colorValue,
    String?      description,
    String?      notes,
    bool?        isActive,
    bool?        isArchived,
  }) async {
    final existing = byId(id);
    if (existing == null) throw StateError('Account $id not found.');

    final now     = DateTime.now().toUtc();
    final updated = existing.copyWith(
      accountName              : accountName,
      accountType              : accountType,
      institutionName          : institutionName,
      accountNumberLastFour    : accountNumberLastFour ?? existing.accountNumberLastFour,
      currency                 : currency,
      iconCodePoint            : iconCodePoint,
      colorValue               : colorValue,
      description              : description,
      notes                    : notes,
      isActive                 : isActive,
      isArchived               : isArchived,
      syncStatus               : syncPending,
      version                  : existing.version + 1,
      localUpdatedAt           : now,
      updatedAt                : now,
    );

    await _box.put(id, updated.toJson());

    await syncQueue.enqueue(
      userId    : userId,
      entityType: 'account',
      clientId  : updated.stableClientId,
      operation : 'UPDATE',
      baseVersion: existing.version,
      payload   : _syncPayload(updated),
    );

    return updated;
  }

  /// Archive an account (non-destructive; keeps transactions intact).
  Future<AccountModel> archive(String id) =>
      update(id, isArchived: true, isActive: false);

  /// Restore an archived account.
  Future<AccountModel> restore(String id) =>
      update(id, isArchived: false, isActive: true);

  /// Soft-delete an account. Linked transactions are NEVER modified.
  /// If linked transactions exist and [force] is false, archives instead of
  /// soft-deleting so historical account reports stay accessible.
  Future<bool> delete(String id, {bool force = false}) async {
    final existing = byId(id);
    if (existing == null) return false;

    if (!force && hasLinkedTransactions(id)) {
      if (!existing.isArchived) {
        await archive(id);
      }
      return false; // Archived instead of deleted
    }

    final now     = DateTime.now().toUtc();
    final deleted = existing.copyWith(
      deletedAt  : now,
      isActive   : false,
      syncStatus : syncPending,
      version    : existing.version + 1,
      updatedAt  : now,
    );

    await _box.put(id, deleted.toJson());

    await syncQueue.enqueue(
      userId    : userId,
      entityType: 'account',
      clientId  : existing.stableClientId,
      operation : 'DELETE',
      baseVersion: existing.version,
      payload   : {},
    );
    return true;
  }

  // ── Sync merge (called by SyncCoordinator._mergeChange) ──────────────────

  /// Merge an incoming sync change into the local accounts box.
  Future<void> mergeFromSync({
    required String              clientId,
    required String?             serverId,
    required String              operation,
    required int                 incomingVersion,
    required String              serverUpdatedAt,
    required Map<dynamic, dynamic>? data,
  }) async {
    // Locate existing local record by clientId.
    dynamic existingKey;
    Map<dynamic, dynamic>? existing;
    for (final entry in _box.toMap().entries) {
      final v = entry.value;
      if (v is Map && v['userId'] == userId &&
          (v['clientId'] == clientId || v['id'] == clientId)) {
        existingKey = entry.key;
        existing = Map<dynamic, dynamic>.from(v);
        break;
      }
    }

    if (operation == 'DELETE') {
      if (existing != null && existingKey != null) {
        await _box.put(existingKey, {
          ...existing,
          'syncStatus'    : 'synced',
          'deletedAt'     : DateTime.now().toUtc().toIso8601String(),
          'version'       : incomingVersion,
          'serverUpdatedAt': serverUpdatedAt,
        });
      }
      return;
    }

    if (data == null) return;

    final localId   = existing?['id']?.toString() ?? clientId;
    final mergedMap = {
      ...Map<String, Object?>.from(data),
      'id'             : localId,
      'clientId'       : clientId,
      'serverId'       : serverId,
      'userId'         : userId,
      'syncStatus'     : 'synced',
      'version'        : incomingVersion,
      'serverUpdatedAt': serverUpdatedAt,
      'localUpdatedAt' : DateTime.now().toUtc().toIso8601String(),
    };

    await _box.put(existingKey ?? localId, mergedMap);
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static Map<String, Object?> _syncPayload(AccountModel a) => {
    'accountName'            : a.accountName,
    'accountType'            : a.accountType.value,
    'institutionName'        : a.institutionName,
    'accountNumberLastFour'  : a.accountNumberLastFour,
    'currency'               : a.currency,
    'iconCodePoint'          : a.iconCodePoint,
    'colorValue'             : a.colorValue,
    'description'            : a.description,
    'notes'                  : a.notes,
    'isActive'               : a.isActive,
    'isArchived'             : a.isArchived,
  };

  /// Unacknowledged balance-change migration backups for [userId].
  List<AccountBalanceMigrationBackup> pendingMigrationReport() {
    final box = _backupsBox;
    if (box == null) return const [];
    return box.values
        .whereType<Map>()
        .where(
          (v) =>
              v['userId'] == userId &&
              v['acknowledged'] != true &&
              ((v['legacyOpeningBalanceMinorUnits'] as num?)?.toInt() ?? 0) !=
                  0,
        )
        .map(AccountBalanceMigrationBackup.fromJson)
        .toList(growable: false);
  }

  /// Marks migration notice entries as acknowledged while preserving backups.
  Future<void> acknowledgeMigrationReport() async {
    final box = _backupsBox;
    if (box == null) return;
    for (final entry in box.toMap().entries) {
      final v = entry.value;
      if (v is Map && v['userId'] == userId && v['acknowledged'] != true) {
        await box.put(entry.key, {
          ...Map<String, Object?>.from(v),
          'acknowledged': true,
        });
      }
    }
  }

  /// Recent transactions linked to this account.
  List<TransactionModel> recentTransactions(String accountId, {int limit = 20}) {
    final account = byId(accountId);
    final list = _txBox.values
        .whereType<Map>()
        .where((v) =>
            v['userId'] == userId &&
            v['deletedAt'] == null &&
            (v['accountId'] == accountId ||
                (account != null && _matchesAccount(v, account))))
        .map((v) => TransactionModel.fromJson(v))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list.take(limit).toList(growable: false);
  }
}
