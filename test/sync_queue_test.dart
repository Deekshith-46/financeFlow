import 'dart:io';

import 'package:financeflow/core/services/sync_queue_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Box<dynamic> outbox;
  late SyncQueueService queue;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('finora_sync_test_');
    Hive.init(directory.path);
    outbox = await Hive.openBox<dynamic>('sync_outbox');
    queue = SyncQueueService(outbox: outbox);
  });

  tearDown(() async {
    await Hive.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test(
    'outbox stores pending writes, retries, and is isolated by user',
    () async {
      final operationId = await queue.enqueue(
        userId: 'user-a',
        entityType: 'incomeTransaction',
        clientId: 'stable-tx-id',
        operation: 'CREATE',
        payload: {'name': 'Paycheck', 'amountMinorUnits': 250000},
      );
      expect(queue.pendingCount('user-a'), 1);
      expect(queue.pendingForUser('user-b'), isEmpty);

      await queue.markSyncing(operationId);
      await queue.markFailed(operationId, Exception('offline'));
      final retry = queue.pendingForUser('user-a').single;
      expect(retry['operationId'], operationId);
      expect(retry['retryCount'], 1);
      expect(retry['status'], syncFailed);

      await outbox.close();
      outbox = await Hive.openBox<dynamic>('sync_outbox');
      queue = SyncQueueService(outbox: outbox);
      expect(queue.pendingForUser('user-a').single['clientId'], 'stable-tx-id');
      expect(queue.pendingCount('user-b'), 0);
    },
  );

  test(
    'pending create absorbs edits and is cancelled by an offline delete',
    () async {
      final firstId = await queue.enqueue(
        userId: 'user-a',
        entityType: 'expenseTransaction',
        clientId: 'stable-expense',
        operation: 'CREATE',
        payload: {'name': 'Lunch', 'amountMinorUnits': 1200},
      );
      final coalescedId = await queue.enqueue(
        userId: 'user-a',
        entityType: 'expenseTransaction',
        clientId: 'stable-expense',
        operation: 'UPDATE',
        payload: {'name': 'Lunch', 'amountMinorUnits': 1500},
      );
      expect(coalescedId, firstId);
      expect(queue.pendingForUser('user-a').single['operation'], 'CREATE');
      expect(
        (queue.pendingForUser('user-a').single['payload']
            as Map)['amountMinorUnits'],
        1500,
      );

      await queue.enqueue(
        userId: 'user-a',
        entityType: 'expenseTransaction',
        clientId: 'stable-expense',
        operation: 'DELETE',
        payload: const {},
      );
      expect(queue.pendingForUser('user-a'), isEmpty);
      expect(queue.pendingCount('user-a'), 0);
    },
  );

  test('conflicts remain queued and cursor is durable per account', () async {
    final operationId = await queue.enqueue(
      userId: 'user-a',
      entityType: 'incomeCategory',
      clientId: 'category-a',
      operation: 'UPDATE',
      baseVersion: 2,
      payload: {'name': 'Salary'},
    );
    await queue.markConflict(operationId, {
      'version': 3,
      'serverData': {'name': 'Payroll'},
    });
    await queue.writeCursor('user-a', '42');
    await queue.writeCursor('user-b', '7');

    expect(queue.conflictsForUser('user-a').single['operationId'], operationId);
    expect(queue.conflictsForUser('user-b'), isEmpty);
    expect(queue.readCursor('user-a'), '42');
    expect(queue.readCursor('user-b'), '7');
  });
}
