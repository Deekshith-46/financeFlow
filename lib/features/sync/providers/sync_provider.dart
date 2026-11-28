import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/database_service.dart';
import '../../../core/services/sync_coordinator.dart';
import '../../../core/services/sync_queue_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../accounts/providers/account_provider.dart';
import '../../income/providers/income_provider.dart';
import '../../expense/providers/expense_provider.dart';

final syncQueueServiceProvider = Provider<SyncQueueService>((ref) {
  return SyncQueueService(outbox: DatabaseService.syncOutbox);
});

final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final coordinator = SyncCoordinator(
    queue: ref.watch(syncQueueServiceProvider),
    api: ref.watch(finoraApiServiceProvider),
    onDataChanged: () {
      ref.invalidate(accountProvider);
      ref.invalidate(incomeProvider);
      ref.invalidate(expenseProvider);
    },
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});
