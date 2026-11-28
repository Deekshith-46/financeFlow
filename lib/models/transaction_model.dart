/// Transaction model — local-first, precision-safe, sync-ready.
///
/// Phase 12: added [accountId], [accountClientId], [accountServerId], [accountSnapshotName].
/// Legacy records (created before Phase 12) have all four as null.
/// They remain fully functional — the account association is simply absent.
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.name,
    required this.amountMinorUnits,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    this.description        = '',
    this.notes              = '',
    this.type               = 'income',
    this.currency           = 'INR',
    this.clientId,
    this.serverId,
    this.syncStatus         = 'localOnly',
    this.localUpdatedAt,
    this.serverUpdatedAt,
    this.version            = 0,
    this.deletedAt,
    // ── Phase 12 ──────────────────────────────────────────────────────
    this.accountId,
    this.accountClientId,
    this.accountServerId,
    this.accountSnapshotName,
  });

  final String  id;
  final String  userId;
  final String  categoryId;
  final String  name;

  /// Monetary amount in integer minor units — no floating-point arithmetic.
  final int      amountMinorUnits;
  final DateTime date;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String   description;
  final String   notes;
  final String   type;
  final String   currency;
  final String?  clientId;
  final String?  serverId;
  final String   syncStatus;
  final DateTime? localUpdatedAt;
  final DateTime? serverUpdatedAt;
  final int      version;
  final DateTime? deletedAt;

  // ── Phase 12 fields ────────────────────────────────────────────────────────
  /// Local Hive key of the associated account. Null for legacy transactions.
  final String? accountId;

  /// Stable cross-device identifier of the account (syncs with server).
  final String? accountClientId;

  /// Server MongoDB identifier of the account, when synchronized.
  final String? accountServerId;

  /// Snapshot of the account name at the time of recording, for display on
  /// historical records even if the account is later renamed or deleted.
  final String? accountSnapshotName;

  // ── Helpers ────────────────────────────────────────────────────────────────

  String get stableClientId => clientId ?? id;

  /// Display-safe double. Use only for rendering — never for calculations.
  double get amount => amountMinorUnits / 100;

  bool get hasAccount => accountId != null;

  // ── Serialisation ──────────────────────────────────────────────────────────

  Map<String, Object?> toJson() => {
    'id'                  : id,
    'userId'              : userId,
    'categoryId'          : categoryId,
    'name'                : name,
    'amountMinorUnits'    : amountMinorUnits,
    'date'                : date.toIso8601String(),
    'createdAt'           : createdAt.toIso8601String(),
    'updatedAt'           : updatedAt.toIso8601String(),
    'description'         : description,
    'notes'               : notes,
    'type'                : type,
    'currency'            : currency,
    'clientId'            : stableClientId,
    'serverId'            : serverId,
    'syncStatus'          : syncStatus,
    'localUpdatedAt'      : (localUpdatedAt ?? updatedAt).toIso8601String(),
    'serverUpdatedAt'     : serverUpdatedAt?.toIso8601String(),
    'version'             : version,
    'deletedAt'           : deletedAt?.toIso8601String(),
    // Phase 12
    'accountId'           : accountId,
    'accountClientId'     : accountClientId,
    'accountServerId'     : accountServerId,
    'accountSnapshotName' : accountSnapshotName,
  };

  factory TransactionModel.fromJson(Map<dynamic, dynamic> json) =>
      TransactionModel(
        id              : json['id']     as String,
        userId          : json['userId'] as String,
        categoryId      : json['categoryId'] as String,
        name            : json['name']   as String,
        amountMinorUnits:
            json['amountMinorUnits'] as int? ??
            (((json['amount'] as num?)?.toDouble() ?? 0) * 100).round(),
        date       : DateTime.parse(json['date']      as String),
        createdAt  : DateTime.parse(json['createdAt'] as String),
        updatedAt  : DateTime.parse(json['updatedAt'] as String),
        description: json['description'] as String? ?? '',
        notes      : json['notes']       as String? ?? '',
        type       : json['type']        as String? ?? 'income',
        currency   : json['currency']    as String? ?? 'INR',
        clientId   : json['clientId']    as String? ?? json['id'] as String,
        serverId   : json['serverId']    as String?,
        syncStatus : json['syncStatus']  as String? ?? 'localOnly',
        localUpdatedAt: json['localUpdatedAt'] == null
            ? null
            : DateTime.tryParse(json['localUpdatedAt'] as String),
        serverUpdatedAt: json['serverUpdatedAt'] == null
            ? null
            : DateTime.tryParse(json['serverUpdatedAt'] as String),
        version  : json['version']   as int? ?? 0,
        deletedAt: json['deletedAt'] == null
            ? null
            : DateTime.tryParse(json['deletedAt'] as String),
        // Phase 12 — null-safe; old records simply won't have these keys.
        accountId          : json['accountId']           as String?,
        accountClientId    : json['accountClientId']     as String?,
        accountServerId    : json['accountServerId']     as String?,
        accountSnapshotName: json['accountSnapshotName'] as String?,
      );

  TransactionModel copyWith({
    String?  id,
    String?  userId,
    String?  categoryId,
    String?  name,
    int?     amountMinorUnits,
    DateTime? date,
    DateTime? createdAt,
    DateTime? updatedAt,
    String?  description,
    String?  notes,
    String?  type,
    String?  currency,
    String?  clientId,
    String?  serverId,
    String?  syncStatus,
    DateTime? localUpdatedAt,
    DateTime? serverUpdatedAt,
    int?     version,
    DateTime? deletedAt,
    Object?  accountId            = _sentinel,
    Object?  accountClientId      = _sentinel,
    Object?  accountServerId      = _sentinel,
    Object?  accountSnapshotName  = _sentinel,
  }) => TransactionModel(
    id               : id              ?? this.id,
    userId           : userId          ?? this.userId,
    categoryId       : categoryId      ?? this.categoryId,
    name             : name            ?? this.name,
    amountMinorUnits : amountMinorUnits ?? this.amountMinorUnits,
    date             : date            ?? this.date,
    createdAt        : createdAt       ?? this.createdAt,
    updatedAt        : updatedAt       ?? this.updatedAt,
    description      : description     ?? this.description,
    notes            : notes           ?? this.notes,
    type             : type            ?? this.type,
    currency         : currency        ?? this.currency,
    clientId         : clientId        ?? this.clientId,
    serverId         : serverId        ?? this.serverId,
    syncStatus       : syncStatus      ?? this.syncStatus,
    localUpdatedAt   : localUpdatedAt  ?? this.localUpdatedAt,
    serverUpdatedAt  : serverUpdatedAt ?? this.serverUpdatedAt,
    version          : version         ?? this.version,
    deletedAt        : deletedAt       ?? this.deletedAt,
    accountId           : accountId          == _sentinel ? this.accountId          : accountId          as String?,
    accountClientId     : accountClientId    == _sentinel ? this.accountClientId    : accountClientId    as String?,
    accountServerId     : accountServerId    == _sentinel ? this.accountServerId    : accountServerId    as String?,
    accountSnapshotName : accountSnapshotName == _sentinel ? this.accountSnapshotName : accountSnapshotName as String?,
  );

  static const Object _sentinel = Object();
}
