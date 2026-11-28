class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.iconCodePoint,
    required this.colorValue,
    required this.createdAt,
    this.isDefault = false,
    this.defaultKey,
    this.type = 'income',
    this.clientId,
    this.serverId,
    this.syncStatus = 'localOnly',
    this.localUpdatedAt,
    this.serverUpdatedAt,
    this.version = 0,
    this.deletedAt,
  });

  final String id;
  final String userId;
  final String name;
  final int iconCodePoint;
  final int colorValue;
  final DateTime createdAt;
  final bool isDefault;
  final String? defaultKey;
  final String type;
  final String? clientId;
  final String? serverId;
  final String syncStatus;
  final DateTime? localUpdatedAt;
  final DateTime? serverUpdatedAt;
  final int version;
  final DateTime? deletedAt;

  String get stableClientId => isDefault && defaultKey != null
      ? '${type.toLowerCase()}:$defaultKey'
      : clientId ?? id;

  Map<String, Object?> toJson() => {
    'id': id,
    'userId': userId,
    'name': name,
    'iconCodePoint': iconCodePoint,
    'colorValue': colorValue,
    'createdAt': createdAt.toIso8601String(),
    'isDefault': isDefault,
    'defaultKey': defaultKey,
    'type': type,
    'clientId': stableClientId,
    'serverId': serverId,
    'syncStatus': syncStatus,
    'localUpdatedAt': (localUpdatedAt ?? createdAt).toIso8601String(),
    'serverUpdatedAt': serverUpdatedAt?.toIso8601String(),
    'version': version,
    'deletedAt': deletedAt?.toIso8601String(),
  };

  factory CategoryModel.fromJson(Map<dynamic, dynamic> json) => CategoryModel(
    id: json['id'] as String,
    userId: json['userId'] as String,
    name: json['name'] as String,
    iconCodePoint: json['iconCodePoint'] as int,
    colorValue: json['colorValue'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String),
    isDefault: json['isDefault'] as bool? ?? false,
    defaultKey: json['defaultKey'] as String?,
    type: json['type'] as String? ?? 'income',
    clientId: json['clientId'] as String? ?? json['id'] as String,
    serverId: json['serverId'] as String?,
    syncStatus: json['syncStatus'] as String? ?? 'localOnly',
    localUpdatedAt: json['localUpdatedAt'] == null
        ? null
        : DateTime.tryParse(json['localUpdatedAt'] as String),
    serverUpdatedAt: json['serverUpdatedAt'] == null
        ? null
        : DateTime.tryParse(json['serverUpdatedAt'] as String),
    version: json['version'] as int? ?? 0,
    deletedAt: json['deletedAt'] == null
        ? null
        : DateTime.tryParse(json['deletedAt'] as String),
  );
}
