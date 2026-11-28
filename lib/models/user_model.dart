class UserModel {
  const UserModel({
    required this.id,
    required this.username,
    required this.displayName,
    required this.createdAt,
    this.profileImagePath,
    this.currencyCode = 'INR',
    this.dateFormat = 'dd/MM/yyyy',
    this.numberFormat = 'en_IN',
    this.languageCode = 'en',
    this.themeMode = 'system',
    this.cloudAccount = false,
  });

  final String id;
  final String username;
  final String displayName;
  final DateTime createdAt;
  final String? profileImagePath;
  final String currencyCode;
  final String dateFormat;
  final String numberFormat;
  final String languageCode;
  final String themeMode;
  final bool cloudAccount;

  UserModel copyWith({
    String? username,
    String? displayName,
    String? profileImagePath,
    bool clearProfileImagePath = false,
    String? currencyCode,
    String? dateFormat,
    String? numberFormat,
    String? languageCode,
    String? themeMode,
    bool? cloudAccount,
  }) => UserModel(
    id: id,
    username: username ?? this.username,
    displayName: displayName ?? this.displayName,
    createdAt: createdAt,
    profileImagePath: clearProfileImagePath
        ? null
        : profileImagePath ?? this.profileImagePath,
    currencyCode: currencyCode ?? this.currencyCode,
    dateFormat: dateFormat ?? this.dateFormat,
    numberFormat: numberFormat ?? this.numberFormat,
    languageCode: languageCode ?? this.languageCode,
    themeMode: themeMode ?? this.themeMode,
    cloudAccount: cloudAccount ?? this.cloudAccount,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'username': username,
    'displayName': displayName,
    'createdAt': createdAt.toIso8601String(),
    'profileImagePath': profileImagePath,
    'currencyCode': currencyCode,
    'dateFormat': dateFormat,
    'numberFormat': numberFormat,
    'languageCode': languageCode,
    'themeMode': themeMode,
    'cloudAccount': cloudAccount,
  };

  factory UserModel.fromJson(Map<dynamic, dynamic> json) => UserModel(
    id: json['id'] as String,
    username: json['username'] as String,
    displayName: json['displayName'] as String? ?? json['username'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    profileImagePath: json['profileImagePath'] as String?,
    currencyCode: json['currencyCode'] as String? ?? 'INR',
    dateFormat: json['dateFormat'] as String? ?? 'dd/MM/yyyy',
    numberFormat: json['numberFormat'] as String? ?? 'en_IN',
    languageCode: json['languageCode'] as String? ?? 'en',
    themeMode: json['themeMode'] as String? ?? 'system',
    cloudAccount: json['cloudAccount'] as bool? ?? false,
  );
}
