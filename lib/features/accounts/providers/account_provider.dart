import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/database_service.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/sync/providers/sync_provider.dart';
import '../../../models/account_model.dart';
import '../repositories/account_repository.dart';

// ── Repository provider ───────────────────────────────────────────────────────

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  final userId = ref.watch(authProvider).asData?.value?.id ?? '';
  return AccountRepository(
    userId   : userId,
    syncQueue: ref.watch(syncQueueServiceProvider),
  );
});

// ── State ─────────────────────────────────────────────────────────────────────

class AccountState {
  const AccountState({
    required this.accounts,
    required this.isLoading,
    this.error,
  });

  final List<AccountModel> accounts;
  final bool               isLoading;
  final Object?            error;

  /// All non-deleted, non-archived active accounts.
  List<AccountModel> get active =>
      accounts.where((a) => !a.isArchived && a.deletedAt == null).toList();

  /// Archived accounts (not deleted).
  List<AccountModel> get archived =>
      accounts.where((a) => a.isArchived && a.deletedAt == null).toList();

  /// Total balance across active accounts in the given currency.
  int totalBalanceMinorUnits(AccountRepository repo, String currency) =>
      repo.totalBalanceMinorUnits(currency: currency);

  AccountState copyWith({
    List<AccountModel>? accounts,
    bool?               isLoading,
    Object?             error,
  }) => AccountState(
    accounts : accounts  ?? this.accounts,
    isLoading: isLoading ?? this.isLoading,
    error    : error,
  );
}

// ── Notifier ──────────────────────────────────────────────────────────────────

class AccountNotifier extends AsyncNotifier<AccountState> {
  @override
  Future<AccountState> build() async {
    return _load();
  }

  AccountRepository get _repo => ref.read(accountRepositoryProvider);

  AccountState _load() {
    // Synchronous because Hive is in-memory.
    if (!DatabaseService.isInitialized) {
      return const AccountState(accounts: [], isLoading: false);
    }
    final accounts = _repo.all(includeArchived: true);
    return AccountState(accounts: accounts, isLoading: false);
  }

  void _reload() => state = AsyncData(_load());

  // ── CRUD ──────────────────────────────────────────────────────────────────

  Future<AccountModel> createAccount({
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
    final account = await _repo.create(
      accountName              : accountName,
      accountType              : accountType,
      currency                 : currency,
      institutionName          : institutionName,
      accountNumberLastFour    : accountNumberLastFour,
      iconCodePoint            : iconCodePoint,
      colorValue               : colorValue,
      description              : description,
      notes                    : notes,
    );
    _reload();
    return account;
  }

  Future<AccountModel> updateAccount(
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
    final account = await _repo.update(
      id,
      accountName              : accountName,
      accountType              : accountType,
      institutionName          : institutionName,
      accountNumberLastFour    : accountNumberLastFour,
      currency                 : currency,
      iconCodePoint            : iconCodePoint,
      colorValue               : colorValue,
      description              : description,
      notes                    : notes,
      isActive                 : isActive,
      isArchived               : isArchived,
    );
    _reload();
    return account;
  }

  Future<void> archiveAccount(String id) async {
    await _repo.archive(id);
    _reload();
  }

  Future<void> restoreAccount(String id) async {
    await _repo.restore(id);
    _reload();
  }

  Future<bool> deleteAccount(String id) async {
    final deleted = await _repo.delete(id);
    _reload();
    return deleted;
  }

  Future<void> refresh() async {
    _reload();
  }

  AccountBalanceSummary balanceSummary(String accountId) {
    final account = _repo.byId(accountId);
    if (account == null) return AccountBalanceSummary.zero;
    return _repo.balanceSummary(account);
  }

  List<AccountBalanceMigrationBackup> pendingMigrationReport() =>
      _repo.pendingMigrationReport();

  Future<void> acknowledgeMigrationReport() async {
    await _repo.acknowledgeMigrationReport();
    _reload();
  }
}

// ── Public provider ───────────────────────────────────────────────────────────

final accountProvider =
    AsyncNotifierProvider<AccountNotifier, AccountState>(AccountNotifier.new);
