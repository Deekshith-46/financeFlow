import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

const syncLocalOnly = 'localOnly';
const syncPending = 'pending';
const syncSyncing = 'syncing';
const syncFailed = 'failed';
const syncConflict = 'conflict';
const syncSynced = 'synced';

class SyncQueueService {
  SyncQueueService({required this.outbox});

  static const Uuid _uuid = Uuid();
  final Box<dynamic> outbox;

  Future<String> enqueue({
    required String userId,
    required String entityType,
    required String clientId,
    required String operation,
    required Map<String, Object?> payload,
    int baseVersion = 0,
  }) async {
    final existing =
        outbox.values
            .whereType<Map>()
            .where(
              (entry) =>
                  entry['userId'] == userId &&
                  entry['entityType'] == entityType &&
                  entry['clientId'] == clientId &&
                  entry['status'] != syncConflict &&
                  entry['status'] != syncSyncing,
            )
            .toList()
          ..sort(
            (a, b) => (a['sequence'] as int? ?? 0).compareTo(
              b['sequence'] as int? ?? 0,
            ),
          );

    final createOp = existing
        .where((entry) => entry['operation'] == 'CREATE')
        .firstOrNull;
    if (operation == 'UPDATE' && createOp != null) {
      await outbox.put(createOp['operationId'], {
        ...Map<String, Object?>.from(createOp),
        'payload': payload,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
      return createOp['operationId'] as String;
    }
    if (operation == 'DELETE' && createOp != null) {
      for (final entry in existing) {
        await outbox.delete(entry['operationId']);
      }
      return '';
    }

    final operationId = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final sequenceKey = 'meta:sequence';
    final sequence = ((outbox.get(sequenceKey) as int?) ?? 0) + 1;
    await outbox.put(sequenceKey, sequence);
    await outbox.put(operationId, {
      'operationId': operationId,
      'sequence': sequence,
      'userId': userId,
      'entityType': entityType,
      'clientId': clientId,
      'operation': operation,
      'baseVersion': baseVersion,
      'payload': payload,
      'createdAt': now,
      'updatedAt': now,
      'retryCount': 0,
      'lastError': null,
      'status': syncPending,
    });
    return operationId;
  }

  List<Map<String, Object?>> pendingForUser(String userId, {int limit = 100}) {
    final entries =
        outbox.values
            .whereType<Map>()
            .where(
              (entry) =>
                  entry['userId'] == userId &&
                  (entry['status'] == syncPending ||
                      entry['status'] == syncFailed ||
                      entry['status'] == syncSyncing),
            )
            .map((entry) => Map<String, Object?>.from(entry))
            .toList()
          ..sort(
            (a, b) => (a['sequence'] as int? ?? 0).compareTo(
              b['sequence'] as int? ?? 0,
            ),
          );
    return entries.take(limit).toList(growable: false);
  }

  Future<void> markSyncing(String operationId) async {
    final entry = outbox.get(operationId);
    if (entry is! Map) return;
    await outbox.put(operationId, {
      ...Map<String, Object?>.from(entry),
      'status': syncSyncing,
      'lastError': null,
    });
  }

  Future<void> markFailed(String operationId, Object error) async {
    final entry = outbox.get(operationId);
    if (entry is! Map) return;
    await outbox.put(operationId, {
      ...Map<String, Object?>.from(entry),
      'status': syncFailed,
      'retryCount': ((entry['retryCount'] as int?) ?? 0) + 1,
      'lastError': error.toString(),
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> markConflict(
    String operationId,
    Map<String, Object?> conflict,
  ) async {
    final entry = outbox.get(operationId);
    if (entry is! Map) return;
    await outbox.put(operationId, {
      ...Map<String, Object?>.from(entry),
      'status': syncConflict,
      'conflict': conflict,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> acknowledge(String operationId) => outbox.delete(operationId);

  Future<void> rebasePendingOperations({
    required String userId,
    required String entityType,
    required String clientId,
    required int serverVersion,
  }) async {
    for (final entry in outbox.toMap().entries) {
      final value = entry.value;
      if (value is Map &&
          value['userId'] == userId &&
          value['entityType'] == entityType &&
          value['clientId'] == clientId &&
          value['operation'] == 'UPDATE') {
        await outbox.put(entry.key, {
          ...Map<String, Object?>.from(value),
          'baseVersion': serverVersion,
          'status': syncPending,
        });
      }
    }
  }

  int pendingCount(String userId) => outbox.values
      .whereType<Map>()
      .where(
        (entry) =>
            entry['userId'] == userId &&
            entry['operationId'] != null &&
            entry['status'] != syncSynced,
      )
      .length;

  List<Map<String, Object?>> conflictsForUser(String userId) => outbox.values
      .whereType<Map>()
      .where(
        (entry) => entry['userId'] == userId && entry['status'] == syncConflict,
      )
      .map((entry) => Map<String, Object?>.from(entry))
      .toList(growable: false);

  bool hasPendingEntity(String userId, String entityType, String clientId) =>
      outbox.values.whereType<Map>().any(
        (entry) =>
            entry['userId'] == userId &&
            entry['entityType'] == entityType &&
            entry['clientId'] == clientId,
      );

  Map<String, Object?>? operationForEntity(
    String userId,
    String entityType,
    String clientId,
  ) {
    for (final entry in outbox.values.whereType<Map>()) {
      if (entry['userId'] == userId &&
          entry['entityType'] == entityType &&
          entry['clientId'] == clientId &&
          entry['operationId'] != null) {
        return Map<String, Object?>.from(entry);
      }
    }
    return null;
  }

  String readCursor(String userId) => outbox.get('cursor:$userId') is Map
      ? ((outbox.get('cursor:$userId') as Map)['cursor']?.toString() ?? '0')
      : '0';

  Future<void> writeCursor(String userId, String cursor) => outbox.put(
    'cursor:$userId',
    {'userId': userId, 'kind': 'cursor', 'cursor': cursor},
  );

  Future<void> clearUser(String userId) async {
    final keys = outbox
        .toMap()
        .entries
        .where((entry) => entry.value is Map && entry.value['userId'] == userId)
        .map((entry) => entry.key)
        .toList();
    for (final key in keys) {
      await outbox.delete(key);
    }
  }

  static Map<String, Object?> recordMetadata(
    Map<String, Object?> json, {
    required String clientId,
    String syncStatus = syncPending,
    String? serverId,
    DateTime? localUpdatedAt,
    DateTime? serverUpdatedAt,
    int version = 0,
    DateTime? deletedAt,
  }) => {
    ...json,
    'clientId': clientId,
    'serverId': serverId,
    'syncStatus': syncStatus,
    'localUpdatedAt': (localUpdatedAt ?? DateTime.now().toUtc())
        .toIso8601String(),
    'serverUpdatedAt': serverUpdatedAt?.toIso8601String(),
    'version': version,
    'deletedAt': deletedAt?.toIso8601String(),
  };
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}

Map<String, Object?> syncPayloadFromRecord(Map<String, Object?> record) =>
    Map<String, Object?>.from(jsonDecode(jsonEncode(record)) as Map);
