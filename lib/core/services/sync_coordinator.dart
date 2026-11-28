import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import '../constants/app_strings.dart';
import 'finora_api_service.dart';
import 'sync_payload.dart';
import 'sync_queue_service.dart';

// ── Box resolver helper ───────────────────────────────────────────────────────

Box<dynamic> _boxForEntity(String entityType) {
  if (entityType == 'account') {
    return Hive.box<dynamic>(AppStrings.databaseAccounts);
  }
  if (entityType.endsWith('Category')) {
    return Hive.box<dynamic>(AppStrings.databaseCategories);
  }
  return Hive.box<dynamic>(AppStrings.databaseTransactions);
}

class SyncCoordinator extends ChangeNotifier {
  SyncCoordinator({required this.queue, required this.api, this.onDataChanged});

  final SyncQueueService queue;
  final FinoraApiService api;
  final VoidCallback? onDataChanged;
  bool _running = false;
  String _status = 'synced';
  String? _lastError;
  String? _activeUserId;
  String _cursor = '0';
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  bool get isRunning => _running;
  String get status => _status;
  String? get lastError => _lastError;
  int get pendingCount =>
      _activeUserId == null ? 0 : queue.pendingCount(_activeUserId!);

  void setActiveUser(String? userId) {
    if (_activeUserId == userId) return;
    _activeUserId = userId;
    _cursor = userId == null ? '0' : queue.readCursor(userId);
    if (userId == null) {
      _status = 'synced';
      _lastError = null;
    }
    notifyListeners();
    if (userId != null) unawaited(syncNow());
  }

  void startConnectivityMonitoring() {
    if (_connectivitySubscription != null) return;
    try {
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        (results) {
          if (results.any((result) => result != ConnectivityResult.none)) {
            unawaited(syncNow());
          }
        },
        onError: (_) {
          // A failed connectivity plugin must not affect local-only operation.
        },
      );
    } on Object {
      // Some platforms or widget tests do not provide the connectivity plugin.
    }
  }

  void onResume() {
    if (_activeUserId != null) unawaited(syncNow());
  }

  @override
  void dispose() {
    final subscription = _connectivitySubscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  Future<void> syncNow() async {
    final userId = _activeUserId;
    if (userId == null || _running) return;
    _running = true;
    _status = 'syncing';
    _lastError = null;
    notifyListeners();
    try {
      await _recoverPendingRecords(userId);
      await _push(userId);
      await _pull(userId);
      if (_status != 'conflict') {
        _status = pendingCount == 0 ? 'synced' : 'pending';
      }
    } catch (error) {
      _lastError = error.toString();
      _status = error is FinoraApiException && error.isNetworkFailure
          ? 'offline'
          : 'failed';
    } finally {
      _running = false;
      notifyListeners();
    }
  }

  Future<void> _recoverPendingRecords(String userId) async {
    final categories = Hive.box<dynamic>(AppStrings.databaseCategories);
    for (final record in categories.values.whereType<Map>()) {
      if (record['userId'] != userId ||
          !{'pending', 'failed'}.contains(record['syncStatus'])) {
        continue;
      }
      final type = record['type']?.toString() ?? 'income';
      final entityType = type == 'expense'
          ? 'expenseCategory'
          : 'incomeCategory';
      final clientId = (record['clientId'] ?? record['id']).toString();
      if (queue.hasPendingEntity(userId, entityType, clientId)) continue;
      await queue.enqueue(
        userId: userId,
        entityType: entityType,
        clientId: clientId,
        operation: record['deletedAt'] != null
            ? 'DELETE'
            : record['serverId'] == null
            ? 'CREATE'
            : 'UPDATE',
        baseVersion: record['version'] as int? ?? 0,
        payload: {
          'name': record['name'],
          'iconCodePoint': record['iconCodePoint'],
          'colorValue': record['colorValue'],
          'isDefault': record['isDefault'] ?? false,
          'defaultKey': record['defaultKey'],
        },
      );
    }

    final transactions = Hive.box<dynamic>(AppStrings.databaseTransactions);
    for (final record in transactions.values.whereType<Map>()) {
      if (record['userId'] != userId ||
          !{'pending', 'failed'}.contains(record['syncStatus'])) {
        continue;
      }
      final type = (record['type']?.toString() ?? 'income').toLowerCase();
      final entityType = type == 'expense'
          ? 'expenseTransaction'
          : 'incomeTransaction';
      final clientId = (record['clientId'] ?? record['id']).toString();
      if (queue.hasPendingEntity(userId, entityType, clientId)) continue;
      final category = categories.get(record['categoryId']);
      final categoryMap = category is Map ? category : null;
      await queue.enqueue(
        userId: userId,
        entityType: entityType,
        clientId: clientId,
        operation: record['deletedAt'] != null
            ? 'DELETE'
            : record['serverId'] == null
            ? 'CREATE'
            : 'UPDATE',
        baseVersion: record['version'] as int? ?? 0,
        payload: syncTransactionPayload(record, categoryMap),
      );
    }

    // ── Recover pending accounts ─────────────────────────────────────
    final accountsBox = Hive.box<dynamic>(AppStrings.databaseAccounts);
    for (final record in accountsBox.values.whereType<Map>()) {
      if (record['userId'] != userId ||
          !{'pending', 'failed'}.contains(record['syncStatus'])) {
        continue;
      }
      final clientId = (record['clientId'] ?? record['id']).toString();
      if (queue.hasPendingEntity(userId, 'account', clientId)) continue;
      await queue.enqueue(
        userId     : userId,
        entityType : 'account',
        clientId   : clientId,
        operation  : record['deletedAt'] != null
            ? 'DELETE'
            : record['serverId'] == null
            ? 'CREATE'
            : 'UPDATE',
        baseVersion: record['version'] as int? ?? 0,
        payload    : {
          'accountName'            : record['accountName'],
          'accountType'            : record['accountType'],
          'institutionName'        : record['institutionName'] ?? '',
          'accountNumberLastFour'  : record['accountNumberLastFour'],
          'currency'               : record['currency'] ?? 'INR',
          'iconCodePoint'          : record['iconCodePoint'],
          'colorValue'             : record['colorValue'],
          'description'            : record['description'] ?? '',
          'notes'                  : record['notes'] ?? '',
          'isActive'               : record['isActive'] ?? true,
          'isArchived'             : record['isArchived'] ?? false,
        },
      );
    }
  }

  List<Map<String, Object?>> conflictsForUser(String userId) =>
      queue.conflictsForUser(userId);

  Future<void> resolveConflict({
    required String userId,
    required String operationId,
    required bool keepLocal,
  }) async {
    final entry = queue.outbox.get(operationId);
    if (entry is! Map ||
        entry['userId'] != userId ||
        entry['status'] != syncConflict) {
      return;
    }
    final conflict = entry['conflict'];
    final serverData = conflict is Map ? conflict['serverData'] : null;
    final entityType = entry['entityType'].toString();
    final clientId = entry['clientId'].toString();
    final box = entityType == 'account'
        ? Hive.box<dynamic>(AppStrings.databaseAccounts)
        : entityType.endsWith('Category')
            ? Hive.box<dynamic>(AppStrings.databaseCategories)
            : Hive.box<dynamic>(AppStrings.databaseTransactions);
    final localEntry = _findLocalRecord(box, userId, clientId);

    if (keepLocal && serverData is Map && localEntry != null) {
      final serverVersion = conflict is Map
          ? conflict['version'] as int? ?? 0
          : 0;
      final local = Map<String, Object?>.from(localEntry.value as Map);
      final payload = Map<String, Object?>.from(entry['payload'] as Map);
      await queue.acknowledge(operationId);
      await box.put(localEntry.key, {
        ...local,
        'version': serverVersion,
        'syncStatus': 'pending',
        'localUpdatedAt': DateTime.now().toUtc().toIso8601String(),
      });
      await queue.enqueue(
        userId: userId,
        entityType: entityType,
        clientId: clientId,
        operation: entry['operation'] == 'DELETE' ? 'DELETE' : 'UPDATE',
        baseVersion: serverVersion,
        payload: payload,
      );
      await syncNow();
      return;
    }

    await queue.acknowledge(operationId);
    if (serverData is Map) {
      if (localEntry != null) {
        await box.put(localEntry.key, {
          ...Map<String, Object?>.from(localEntry.value as Map),
          'syncStatus': 'synced',
        });
      }
      await _mergeChange(userId, {
        'entityType': entityType,
        'clientId': clientId,
        'serverId': conflict is Map ? conflict['serverId'] : null,
        'operation': serverData['deletedAt'] != null ? 'DELETE' : 'UPSERT',
        'version': conflict is Map ? conflict['version'] : null,
        'serverUpdatedAt': serverData['updatedAt'],
        'data': serverData,
      });
    } else if (localEntry != null) {
      final local = Map<String, Object?>.from(localEntry.value as Map);
      await box.put(localEntry.key, {
        ...local,
        'syncStatus': 'synced',
        'deletedAt': DateTime.now().toUtc().toIso8601String(),
      });
    }
    _status = pendingCount == 0 ? 'synced' : 'pending';
    notifyListeners();
  }

  bool _isTransactionEntity(Object? entityType) {
    final s = entityType?.toString() ?? '';
    return s == 'incomeTransaction' || s == 'expenseTransaction';
  }

  Set<String> _unsyncedAccountClientIds(String userId) {
    final blocked = <String>{};
    for (final entry in queue.outbox.values.whereType<Map>()) {
      if (entry['userId'] != userId) continue;
      if (entry['entityType'] == 'account' &&
          entry['operation'] == 'CREATE' &&
          entry['status'] != syncSynced) {
        final cid = entry['clientId']?.toString();
        if (cid != null && cid.isNotEmpty) blocked.add(cid);
      }
    }
    return blocked;
  }

  Set<String> _unsyncedCategoryClientIds(String userId) {
    final blocked = <String>{};
    for (final entry in queue.outbox.values.whereType<Map>()) {
      if (entry['userId'] != userId) continue;
      final type = entry['entityType']?.toString() ?? '';
      if (type.endsWith('Category') &&
          entry['operation'] == 'CREATE' &&
          entry['status'] != syncSynced) {
        final cid = entry['clientId']?.toString();
        if (cid != null && cid.isNotEmpty) blocked.add(cid);
      }
    }
    return blocked;
  }

  Future<void> _push(String userId) async {
    while (true) {
      final allPending = queue.pendingForUser(userId);
      if (allPending.isEmpty) return;

      // Stage 1: Always synchronize categories and accounts before transactions
      // that reference them.
      final dependencies = allPending
          .where((op) => !_isTransactionEntity(op['entityType']))
          .toList(growable: false);
      final List<Map<String, Object?>> batch;
      if (dependencies.isNotEmpty) {
        batch = dependencies;
      } else {
        final blockedAccounts = _unsyncedAccountClientIds(userId);
        final blockedCategories = _unsyncedCategoryClientIds(userId);
        batch = allPending.where((op) {
          if (!_isTransactionEntity(op['entityType'])) return true;
          if (op['operation'] == 'DELETE') return true;
          final payload = op['payload'];
          if (payload is! Map) return true;
          final accCid = payload['accountClientId']?.toString();
          final catCid = payload['categoryClientId']?.toString();
          if (accCid != null && accCid.isNotEmpty && blockedAccounts.contains(accCid)) {
            return false; // Wait until account sync succeeds; do not discard.
          }
          if (catCid != null && catCid.isNotEmpty && blockedCategories.contains(catCid)) {
            return false;
          }
          return true;
        }).toList(growable: false);
      }

      if (batch.isEmpty) return;

      for (final operation in batch) {
        await queue.markSyncing(operation['operationId'] as String);
      }
      Map<String, dynamic> response;
      try {
        response = await api.pushSyncOperations(batch);
      } catch (error) {
        for (final operation in batch) {
          await queue.markFailed(operation['operationId'] as String, error);
        }
        rethrow;
      }
      final acknowledgements =
          response['results'] as List<dynamic>? ?? const [];
      var anyDependencySynced = false;
      for (final result in acknowledgements.whereType<Map>()) {
        final operationId = result['operationId']?.toString();
        if (operationId == null) continue;
        final status = result['status']?.toString();
        if (status == 'synced') {
          await queue.acknowledge(operationId);
          await _applyAcknowledgement(userId, result);
          await queue.rebasePendingOperations(
            userId: userId,
            entityType: result['entityType']?.toString() ?? '',
            clientId: result['clientId']?.toString() ?? '',
            serverVersion: result['version'] as int? ?? 0,
          );
          if (!_isTransactionEntity(result['entityType'])) {
            anyDependencySynced = true;
          }
        } else if (status == 'conflict') {
          await queue.markConflict(
            operationId,
            Map<String, Object?>.from(result),
          );
          _status = 'conflict';
        } else {
          await queue.markFailed(
            operationId,
            result['message'] ?? 'Server rejected operation.',
          );
        }
      }
      if (acknowledgements.isEmpty) return;
      if (dependencies.isNotEmpty && anyDependencySynced) {
        // Proceed immediately to push transactions whose dependencies just synced.
        continue;
      }
      if (acknowledgements.length < batch.length) return;
      if (queue.pendingForUser(userId).isNotEmpty) return;
    }
  }

  Future<void> _applyAcknowledgement(String userId, Map result) async {
    final entityType = result['entityType']?.toString();
    final clientId = result['clientId']?.toString();
    if (entityType == null || clientId == null) return;
    final box = _boxForEntity(entityType);
    final entry = _findLocalRecord(box, userId, clientId);
    if (entry == null ||
        entry.value is! Map ||
        entry.value['userId'] != userId) {
      return;
    }
    final record = entry.value as Map;
    final serverId = result['serverId']?.toString();
    final version =
        result['version'] as int? ?? (record['version'] as int? ?? 0);
    await box.put(entry.key, {
      ...Map<String, Object?>.from(record),
      'serverId': serverId ?? record['serverId'],
      'version': version,
      'syncStatus':
          queue
              .pendingForUser(userId)
              .any(
                (operation) =>
                    operation['entityType'] == entityType &&
                    operation['clientId'] == clientId,
              )
          ? 'pending'
          : 'synced',
      'serverUpdatedAt': result['serverUpdatedAt']?.toString(),
    });
  }

  Future<void> _pull(String userId) async {
    while (true) {
      final page = await api.pullSyncChanges(cursor: _cursor);
      final changes = page['changes'] as List<dynamic>? ?? const [];
      final changeMaps = changes.whereType<Map>().toList(growable: false);
      // Merge categories and accounts before transactions in the same page.
      for (final change in changeMaps.where(
        (c) => !_isTransactionEntity(c['entityType']),
      )) {
        await _mergeChange(userId, change);
      }
      for (final change in changeMaps.where(
        (c) => _isTransactionEntity(c['entityType']),
      )) {
        await _mergeChange(userId, change);
      }
      if (changes.isNotEmpty) onDataChanged?.call();
      final nextCursor = page['nextCursor']?.toString();
      if (nextCursor != null && nextCursor.isNotEmpty) {
        _cursor = nextCursor;
        await queue.writeCursor(userId, nextCursor);
      }
      if (page['hasMore'] != true || changes.isEmpty) return;
    }
  }

  Future<void> _mergeChange(String userId, Map change) async {
    final entityType = change['entityType']?.toString();
    final clientId = change['clientId']?.toString();
    if (entityType == null || clientId == null) return;
    final box = _boxForEntity(entityType);
    final localEntry = _findLocalRecord(box, userId, clientId);
    final existing = localEntry?.value;
    if (existing is Map && existing['userId'] != userId) return;
    final payload = change['data'];
    final incomingVersion = change['version'] as int? ?? 0;
    final localVersion = existing is Map
        ? (existing['version'] as int? ?? 0)
        : 0;
    if (existing is Map &&
        existing['syncStatus'] == 'pending' &&
        incomingVersion > localVersion) {
      _status = 'conflict';
      _lastError =
          'A remote change conflicts with a local pending edit ($clientId).';
      final pendingOperation = queue.operationForEntity(
        userId,
        entityType,
        clientId,
      );
      if (pendingOperation != null) {
        await queue.markConflict(pendingOperation['operationId'] as String, {
          'operationId': pendingOperation['operationId'],
          'entityType': entityType,
          'clientId': clientId,
          'status': 'conflict',
          'serverId': change['serverId'],
          'version': incomingVersion,
          'serverUpdatedAt': change['serverUpdatedAt'],
          'serverData': payload ?? Map<String, Object?>.from(existing),
          'deletedAt': change['deletedAt'],
          'message': change['operation'] == 'DELETE'
              ? 'This record was deleted on another device.'
              : 'This record changed on another device.',
        });
      }
      return;
    }
    if (change['operation'] == 'DELETE') {
      if (existing is Map && localEntry != null) {
        await box.put(localEntry.key, {
          ...Map<String, Object?>.from(existing),
          'syncStatus': 'synced',
          'deletedAt': change['deletedAt'] ?? change['serverUpdatedAt'],
          'version': incomingVersion,
          'serverUpdatedAt': change['serverUpdatedAt'],
        });
      }
      return;
    }
    if (payload is! Map) return;
    final localId = existing is Map
        ? existing['id']?.toString() ?? clientId
        : clientId;
    var localCategoryId = payload['categoryClientId']?.toString();
    if (entityType.endsWith('Transaction') &&
        localCategoryId == null &&
        payload['categoryId'] != null) {
      final categoryEntry = _findLocalRecordByServerId(
        Hive.box<dynamic>(AppStrings.databaseCategories),
        userId,
        payload['categoryId'].toString(),
      );
      if (categoryEntry?.value is Map) {
        localCategoryId = (categoryEntry!.value as Map)['id']?.toString();
      }
    }
    if (entityType.endsWith('Transaction') && localCategoryId != null) {
      final categoryEntry = _findLocalRecord(
        Hive.box<dynamic>(AppStrings.databaseCategories),
        userId,
        localCategoryId,
      );
      localCategoryId = categoryEntry?.value is Map
          ? (categoryEntry!.value as Map)['id']?.toString() ?? localCategoryId
          : localCategoryId;
    }
    // Phase 12 — resolve accountClientId / accountServerId → local accountId.
    String? localAccountId;
    String? accountClientId;
    String? accountServerId;
    if (entityType.endsWith('Transaction')) {
      accountClientId = payload['accountClientId']?.toString();
      accountServerId =
          payload['accountServerId']?.toString() ??
          payload['accountId']?.toString();
      final accountsBox = Hive.box<dynamic>(AppStrings.databaseAccounts);
      MapEntry<dynamic, dynamic>? accountEntry;
      if (accountClientId != null && accountClientId.isNotEmpty) {
        accountEntry = _findLocalRecord(accountsBox, userId, accountClientId);
      }
      if (accountEntry == null &&
          accountServerId != null &&
          accountServerId.isNotEmpty) {
        accountEntry = _findLocalRecordByServerId(
          accountsBox,
          userId,
          accountServerId,
        );
      }
      if (accountEntry?.value is Map) {
        final accountMap = accountEntry!.value as Map;
        localAccountId = accountMap['id']?.toString();
        accountClientId ??= accountMap['clientId']?.toString();
        accountServerId ??= accountMap['serverId']?.toString();
      }
    }
    final merged = {
      ...Map<String, Object?>.from(payload),
      'id': localId,
      'clientId': clientId,
      'serverId': change['serverId'],
      'userId': userId,
      'syncStatus': 'synced',
      'version': incomingVersion,
      'serverUpdatedAt': change['serverUpdatedAt'],
      'localUpdatedAt': DateTime.now().toUtc().toIso8601String(),
      if (entityType.endsWith('Category'))
        'type': entityType.startsWith('income') ? 'income' : 'expense',
      if (entityType.endsWith('Transaction') && localCategoryId != null)
        'categoryId': localCategoryId,
      // Phase 12
      if (entityType.endsWith('Transaction')) ...{
        'accountId': localAccountId,
        'accountClientId': accountClientId,
        'accountServerId': accountServerId,
      },
    };
    await box.put(localEntry?.key ?? localId, merged);
  }

  MapEntry<dynamic, dynamic>? _findLocalRecord(
    Box<dynamic> box,
    String userId,
    String clientId,
  ) {
    for (final entry in box.toMap().entries) {
      final value = entry.value;
      if (value is! Map || value['userId'] != userId) continue;
      if (value['clientId'] == clientId || value['id'] == clientId) {
        return MapEntry(entry.key, value);
      }
      if (value['isDefault'] == true && value['defaultKey'] != null) {
        final type = value['type']?.toString() ?? 'income';
        if ('$type:${value['defaultKey']}' == clientId) {
          return MapEntry(entry.key, value);
        }
      }
    }
    return null;
  }

  MapEntry<dynamic, dynamic>? _findLocalRecordByServerId(
    Box<dynamic> box,
    String userId,
    String serverId,
  ) {
    for (final entry in box.toMap().entries) {
      final value = entry.value;
      if (value is Map &&
          value['userId'] == userId &&
          value['serverId']?.toString() == serverId) {
        return MapEntry(entry.key, value);
      }
    }
    return null;
  }
}
