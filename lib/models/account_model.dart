import 'package:flutter/material.dart';

/// Supported account types — mirrors the backend ACCOUNT_TYPES enum.
enum AccountType {
  savings('SAVINGS', 'Savings Account'),
  current('CURRENT', 'Current Account'),
  cashWallet('CASH_WALLET', 'Cash Wallet'),
  digitalWallet('DIGITAL_WALLET', 'Digital Wallet'),
  investment('INVESTMENT', 'Investment Account'),
  fixedDeposit('FIXED_DEPOSIT', 'Fixed Deposit'),
  custom('CUSTOM', 'Custom Account');

  const AccountType(this.value, this.label);
  final String value;
  final String label;

  static AccountType fromValue(String value) =>
      AccountType.values.firstWhere(
        (t) => t.value == value,
        orElse: () => AccountType.custom,
      );

  IconData get icon => switch (this) {
    AccountType.savings       => Icons.savings_rounded,
    AccountType.current       => Icons.account_balance_rounded,
    AccountType.cashWallet    => Icons.wallet_rounded,
    AccountType.digitalWallet => Icons.phone_android_rounded,
    AccountType.investment    => Icons.trending_up_rounded,
    AccountType.fixedDeposit  => Icons.lock_clock_rounded,
    AccountType.custom        => Icons.account_balance_wallet_rounded,
  };
}

/// Local-first account model.
///
/// Account balances are strictly transaction-based:
///   balance = totalIncome - totalExpenses + transfersIn - transfersOut + adjustments
/// Newly created accounts always start with a calculated balance of zero.
/// Monetary values use integer minor units (e.g. paise for INR) to avoid
/// floating-point drift. Never divide or multiply balances with doubles.
class AccountModel {
  const AccountModel({
    required this.id,
    required this.userId,
    required this.accountName,
    required this.accountType,
    required this.currency,
    required this.createdAt,
    required this.updatedAt,
    this.clientId,
    this.serverId,
    this.institutionName       = '',
    this.accountNumberLastFour,
    this.iconCodePoint         = 0xe559,  // Icons.account_balance_wallet_rounded
    this.colorValue            = 0xFF6EADE5,
    this.description           = '',
    this.notes                 = '',
    this.isActive              = true,
    this.isArchived            = false,
    this.syncStatus            = 'localOnly',
    this.localUpdatedAt,
    this.serverUpdatedAt,
    this.version               = 1,
    this.deletedAt,
  });

  final String      id;
  final String      userId;
  final String?     clientId;
  final String?     serverId;
  final String      accountName;
  final AccountType accountType;
  final String      institutionName;
  final String?     accountNumberLastFour;
  final String      currency;

  final int    iconCodePoint;
  final int    colorValue;
  final String description;
  final String notes;
  final bool   isActive;
  final bool   isArchived;

  // Sync metadata
  final String    syncStatus;
  final DateTime? localUpdatedAt;
  final DateTime? serverUpdatedAt;
  final int       version;
  final DateTime? deletedAt;
  final DateTime  createdAt;
  final DateTime  updatedAt;

  /// Stable cross-device identifier used by the sync engine.
  String get stableClientId => clientId ?? id;

  /// Masked account number for display (e.g. "•••• 4321").
  String? get maskedAccountNumber => accountNumberLastFour == null
      ? null
      : '•••• $accountNumberLastFour';

  Color get displayColor => Color(colorValue);

  // ── Serialisation ──────────────────────────────────────────────────────────

  Map<String, Object?> toJson() => {
    'id'                    : id,
    'userId'                : userId,
    'clientId'              : stableClientId,
    'serverId'              : serverId,
    'accountName'           : accountName,
    'accountType'           : accountType.value,
    'institutionName'       : institutionName,
    'accountNumberLastFour' : accountNumberLastFour,
    'currency'              : currency,
    'iconCodePoint'         : iconCodePoint,
    'colorValue'            : colorValue,
    'description'           : description,
    'notes'                 : notes,
    'isActive'              : isActive,
    'isArchived'            : isArchived,
    'syncStatus'            : syncStatus,
    'localUpdatedAt'        : (localUpdatedAt ?? updatedAt).toIso8601String(),
    'serverUpdatedAt'       : serverUpdatedAt?.toIso8601String(),
    'version'               : version,
    'deletedAt'             : deletedAt?.toIso8601String(),
    'createdAt'             : createdAt.toIso8601String(),
    'updatedAt'             : updatedAt.toIso8601String(),
  };

  factory AccountModel.fromJson(Map<dynamic, dynamic> json) {
    final typeStr = json['accountType'] as String? ?? 'CUSTOM';
    return AccountModel(
      id              : json['id']       as String,
      userId          : json['userId']   as String,
      clientId        : json['clientId'] as String? ?? json['id'] as String,
      serverId        : json['serverId'] as String?,
      accountName     : json['accountName']   as String,
      accountType     : AccountType.fromValue(typeStr),
      institutionName : json['institutionName']  as String? ?? '',
      accountNumberLastFour: json['accountNumberLastFour'] as String?,
      currency        : json['currency'] as String? ?? 'INR',
      iconCodePoint   : _parseInt(json['iconCodePoint'], fallback: 0xe559),
      colorValue      : _parseInt(json['colorValue'],    fallback: 0xFF6EADE5),
      description     : json['description'] as String? ?? '',
      notes           : json['notes']       as String? ?? '',
      isActive        : json['isActive']   as bool? ?? true,
      isArchived      : json['isArchived'] as bool? ?? false,
      syncStatus      : json['syncStatus'] as String? ?? 'localOnly',
      localUpdatedAt  : _tryParseDate(json['localUpdatedAt']   as String?),
      serverUpdatedAt : _tryParseDate(json['serverUpdatedAt']  as String?),
      version         : _parseInt(json['version'], fallback: 1),
      deletedAt       : _tryParseDate(json['deletedAt']        as String?),
      createdAt       : _parseDate(json['createdAt']  as String? ?? DateTime.now().toIso8601String()),
      updatedAt       : _parseDate(json['updatedAt']  as String? ?? DateTime.now().toIso8601String()),
    );
  }

  AccountModel copyWith({
    String?      id,
    String?      userId,
    String?      clientId,
    String?      serverId,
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
    String?      syncStatus,
    DateTime?    localUpdatedAt,
    DateTime?    serverUpdatedAt,
    int?         version,
    DateTime?    deletedAt,
    DateTime?    createdAt,
    DateTime?    updatedAt,
  }) => AccountModel(
    id                    : id              ?? this.id,
    userId                : userId          ?? this.userId,
    clientId              : clientId        ?? this.clientId,
    serverId              : serverId        ?? this.serverId,
    accountName           : accountName     ?? this.accountName,
    accountType           : accountType     ?? this.accountType,
    institutionName       : institutionName ?? this.institutionName,
    accountNumberLastFour : accountNumberLastFour ?? this.accountNumberLastFour,
    currency              : currency        ?? this.currency,
    iconCodePoint         : iconCodePoint   ?? this.iconCodePoint,
    colorValue            : colorValue      ?? this.colorValue,
    description           : description     ?? this.description,
    notes                 : notes           ?? this.notes,
    isActive              : isActive        ?? this.isActive,
    isArchived            : isArchived      ?? this.isArchived,
    syncStatus            : syncStatus      ?? this.syncStatus,
    localUpdatedAt        : localUpdatedAt  ?? this.localUpdatedAt,
    serverUpdatedAt       : serverUpdatedAt ?? this.serverUpdatedAt,
    version               : version         ?? this.version,
    deletedAt             : deletedAt       ?? this.deletedAt,
    createdAt             : createdAt       ?? this.createdAt,
    updatedAt             : updatedAt       ?? this.updatedAt,
  );

  // ── Private helpers ────────────────────────────────────────────────────────

  static int _parseInt(dynamic value, {int fallback = 0}) {
    if (value is int)    return value;
    if (value is double) return value.round();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static DateTime _parseDate(String s) =>
      DateTime.tryParse(s)?.toLocal() ?? DateTime.now();

  static DateTime? _tryParseDate(String? s) =>
      s == null ? null : DateTime.tryParse(s)?.toLocal();
}

/// Computed balance summary returned by the repository.
/// All values are in minor units — never use floating-point for arithmetic.
class AccountBalanceSummary {
  const AccountBalanceSummary({
    required this.accountId,
    required this.totalIncomeMinorUnits,
    required this.totalExpenseMinorUnits,
    required this.transfersInMinorUnits,
    required this.transfersOutMinorUnits,
    this.adjustmentsMinorUnits = 0,
    required this.incomeCount,
    required this.expenseCount,
    required this.transactionCount,
  });

  final String accountId;
  final int    totalIncomeMinorUnits;
  final int    totalExpenseMinorUnits;
  final int    transfersInMinorUnits;
  final int    transfersOutMinorUnits;
  final int    adjustmentsMinorUnits;
  final int    incomeCount;
  final int    expenseCount;
  final int    transactionCount;

  /// currentBalance = income + transfersIn - expenses - transfersOut + adjustments
  int get currentBalanceMinorUnits =>
      totalIncomeMinorUnits +
      transfersInMinorUnits -
      totalExpenseMinorUnits -
      transfersOutMinorUnits +
      adjustmentsMinorUnits;

  double get currentBalanceAmount => currentBalanceMinorUnits / 100;

  static const zero = AccountBalanceSummary(
    accountId              : '',
    totalIncomeMinorUnits  : 0,
    totalExpenseMinorUnits : 0,
    transfersInMinorUnits  : 0,
    transfersOutMinorUnits : 0,
    adjustmentsMinorUnits  : 0,
    incomeCount            : 0,
    expenseCount           : 0,
    transactionCount       : 0,
  );

  factory AccountBalanceSummary.fromJson(Map<String, dynamic> json) =>
      AccountBalanceSummary(
        accountId              : json['accountId']              as String? ?? '',
        totalIncomeMinorUnits  : AccountModel._parseInt(json['totalIncomeMinorUnits']),
        totalExpenseMinorUnits : AccountModel._parseInt(json['totalExpenseMinorUnits']),
        transfersInMinorUnits  : AccountModel._parseInt(json['transfersInMinorUnits']),
        transfersOutMinorUnits : AccountModel._parseInt(json['transfersOutMinorUnits']),
        adjustmentsMinorUnits  : AccountModel._parseInt(json['adjustmentsMinorUnits']),
        incomeCount            : AccountModel._parseInt(json['incomeCount']),
        expenseCount           : AccountModel._parseInt(json['expenseCount']),
        transactionCount       : AccountModel._parseInt(json['transactionCount']),
      );
}

/// Recoverable migration record created when an account's legacy
/// opening-balance fields are archived into backup storage.
class AccountBalanceMigrationBackup {
  const AccountBalanceMigrationBackup({
    required this.accountId,
    required this.userId,
    required this.accountName,
    required this.currency,
    required this.previousBalanceMinorUnits,
    required this.newBalanceMinorUnits,
    required this.linkedIncomeMinorUnits,
    required this.linkedExpenseMinorUnits,
    required this.linkedTransactionCount,
    required this.migratedAt,
    required this.acknowledged,
  });

  final String accountId;
  final String userId;
  final String accountName;
  final String currency;
  final int previousBalanceMinorUnits;
  final int newBalanceMinorUnits;
  final int linkedIncomeMinorUnits;
  final int linkedExpenseMinorUnits;
  final int linkedTransactionCount;
  final DateTime migratedAt;
  final bool acknowledged;

  int get balanceDeltaMinorUnits =>
      newBalanceMinorUnits - previousBalanceMinorUnits;

  factory AccountBalanceMigrationBackup.fromJson(Map<dynamic, dynamic> json) =>
      AccountBalanceMigrationBackup(
        accountId: json['accountId'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        accountName: json['accountName'] as String? ?? 'Account',
        currency: json['currency'] as String? ?? 'INR',
        previousBalanceMinorUnits: AccountModel._parseInt(
          json['previousCalculatedBalanceMinorUnits'],
        ),
        newBalanceMinorUnits: AccountModel._parseInt(
          json['newTransactionBasedBalanceMinorUnits'],
        ),
        linkedIncomeMinorUnits: AccountModel._parseInt(
          json['linkedIncomeMinorUnits'],
        ),
        linkedExpenseMinorUnits: AccountModel._parseInt(
          json['linkedExpenseMinorUnits'],
        ),
        linkedTransactionCount: AccountModel._parseInt(
          json['linkedTransactionCount'],
        ),
        migratedAt: AccountModel._parseDate(
          json['backedUpAt'] as String? ?? DateTime.now().toIso8601String(),
        ),
        acknowledged: json['acknowledged'] as bool? ?? false,
      );
}
