import 'dart:convert';

import 'package:bcrypt/bcrypt.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../models/user_model.dart';

abstract interface class SessionStore {
  Future<String?> readUserId();
  Future<void> writeUserId(String userId);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'financeflow_authenticated_user_id';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readUserId() => _storage.read(key: _sessionKey);

  @override
  Future<void> writeUserId(String userId) =>
      _storage.write(key: _sessionKey, value: userId);

  @override
  Future<void> clear() => _storage.delete(key: _sessionKey);
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Local account repository. Passwords are stored only as salted bcrypt hashes.
class AuthRepository {
  AuthRepository({
    required this.users,
    required this.sessionStore,
    this.categoriesBox,
    this.transactionsBox,
  });

  static const int _bcryptCost = 10;
  static const Uuid _uuid = Uuid();
  final Box<dynamic> users;
  final SessionStore sessionStore;
  final Box<dynamic>? categoriesBox;
  final Box<dynamic>? transactionsBox;

  Future<UserModel> register({
    required String username,
    required String password,
  }) async {
    final normalizedUsername = username.trim();
    if (normalizedUsername.isEmpty) {
      throw const AuthException('Enter a username.');
    }
    if (normalizedUsername.length < 3 ||
        normalizedUsername.length > 24 ||
        !RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(normalizedUsername)) {
      throw const AuthException(
        'Enter a valid username (3–24 letters, numbers, dots, or underscores).',
      );
    }
    if (password.length < 8 ||
        utf8.encode(password).length > 72 ||
        !RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      throw const AuthException(
        'Use 8–72 UTF-8 bytes, including at least one letter and one number.',
      );
    }
    if (_findRecord(normalizedUsername) != null) {
      throw const AuthException('That username is already registered.');
    }

    final passwordHash = await compute(_hashPassword, password);
    // Re-check after async hashing to prevent concurrent duplicate usernames.
    if (_findRecord(normalizedUsername) != null) {
      throw const AuthException('That username is already registered.');
    }
    final user = UserModel(
      id: _uuid.v4(),
      username: normalizedUsername,
      displayName: normalizedUsername,
      createdAt: DateTime.now().toUtc(),
    );
    await users.put(user.id, {...user.toJson(), 'passwordHash': passwordHash});
    return user;
  }

  Future<UserModel> login({
    required String username,
    required String password,
  }) async {
    final record = _findRecord(username.trim());
    if (record == null) {
      throw const AuthException('Incorrect username or password.');
    }

    final encodedHash = record['passwordHash'];
    if (encodedHash is! String ||
        !await _verifyPassword(password, encodedHash)) {
      throw const AuthException('Incorrect username or password.');
    }

    final user = UserModel.fromJson(record);
    await sessionStore.writeUserId(user.id);
    return user;
  }

  Future<UserModel?> restoreSession() async {
    final userId = await sessionStore.readUserId();
    if (userId == null) return null;

    final record = users.get(userId);
    if (record is Map) return UserModel.fromJson(record);

    await sessionStore.clear();
    return null;
  }

  Future<void> logout() => sessionStore.clear();

  Future<void> cacheCloudSession(UserModel user) async {
    final existing = users.get(user.id);
    final record = <String, Object?>{
      if (existing is Map) ...Map<String, Object?>.from(existing),
      ...user.toJson(),
      'profileImagePath': user.profileImagePath,
      'cloudAccount': true,
    };
    record.remove('passwordHash');
    await users.put(user.id, record);
    await sessionStore.writeUserId(user.id);
  }

  Future<UserModel> updateProfile({
    required String userId,
    required String username,
    required String displayName,
    String? profileImagePath,
    bool clearProfileImagePath = false,
    String? currencyCode,
    String? dateFormat,
    String? numberFormat,
    String? languageCode,
    String? themeMode,
  }) async {
    final record = users.get(userId);
    if (record is! Map) {
      throw const AuthException('This account is unavailable.');
    }
    final normalizedUsername = username.trim();
    if (normalizedUsername.length < 3 ||
        normalizedUsername.length > 24 ||
        !RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(normalizedUsername)) {
      throw const AuthException(
        'Enter a valid username (3–24 letters, numbers, dots, or underscores).',
      );
    }
    final normalizedName = displayName.trim();
    if (normalizedName.isEmpty || normalizedName.length > 60) {
      throw const AuthException('Enter a name of 1–60 characters.');
    }
    final duplicate = _findRecord(normalizedUsername);
    if (duplicate != null && duplicate['id'] != userId) {
      throw const AuthException('That username is already registered.');
    }
    final current = UserModel.fromJson(record);
    final updated = current.copyWith(
      username: normalizedUsername,
      displayName: normalizedName,
      profileImagePath: profileImagePath,
      clearProfileImagePath: clearProfileImagePath,
      currencyCode: currencyCode,
      dateFormat: dateFormat,
      numberFormat: numberFormat,
      languageCode: languageCode,
      themeMode: themeMode,
    );
    await users.put(userId, {...record, ...updated.toJson()});
    return updated;
  }

  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    final record = users.get(userId);
    if (record is! Map || record['passwordHash'] is! String) {
      throw const AuthException('This account is unavailable.');
    }
    final oldHash = record['passwordHash'] as String;
    if (!await _verifyPassword(currentPassword, oldHash)) {
      throw const AuthException('Current password is incorrect.');
    }
    if (newPassword == currentPassword) {
      throw const AuthException(
        'New password must differ from the current password.',
      );
    }
    _validatePassword(newPassword);
    final newHash = await compute(_hashPassword, newPassword);
    final latest = users.get(userId);
    if (latest is! Map || latest['passwordHash'] != oldHash) {
      throw const AuthException('Account credentials changed. Please retry.');
    }
    await users.put(userId, {...latest, 'passwordHash': newHash});
  }

  Future<bool> verifyPassword(String userId, String password) async {
    final record = users.get(userId);
    final hash = record is Map ? record['passwordHash'] : null;
    return hash is String && await _verifyPassword(password, hash);
  }

  Future<void> deleteAccountAndLocalData(String userId) async {
    final record = users.get(userId);
    if (record is! Map) {
      throw const AuthException('This account is unavailable.');
    }
    final scopedBoxes = [categoriesBox, transactionsBox];
    if (scopedBoxes.any((box) => box == null)) {
      throw StateError(
        'Category and transaction storage is required for account deletion.',
      );
    }
    for (final box in scopedBoxes.cast<Box<dynamic>>()) {
      final keys = box
          .toMap()
          .entries
          .where(
            (entry) => entry.value is Map && entry.value['userId'] == userId,
          )
          .map((entry) => entry.key)
          .toList();
      for (final key in keys) {
        await box.delete(key);
      }
    }
    await users.delete(userId);
    if (await sessionStore.readUserId() == userId) {
      await sessionStore.clear();
    }
  }

  Map<dynamic, dynamic>? _findRecord(String username) {
    final normalized = username.toLowerCase();
    for (final value in users.values) {
      if (value is Map &&
          (value['username'] as String?)?.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }

  void _validatePassword(String password) {
    if (password.length < 8 ||
        utf8.encode(password).length > 72 ||
        !RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      throw const AuthException(
        'Use 8–72 UTF-8 bytes, including at least one letter and one number.',
      );
    }
  }

  Future<bool> _verifyPassword(String password, String encodedHash) async {
    final parts = encodedHash.split(r'$');
    final cost = parts.length > 2 ? int.tryParse(parts[2]) : null;
    if (parts.length != 4 ||
        !const {'2a', '2b', '2y'}.contains(parts[1]) ||
        cost == null ||
        cost < 10 ||
        cost > 14) {
      return false;
    }
    try {
      return await compute(_verifyBcryptPassword, {
        'password': password,
        'encodedHash': encodedHash,
      });
    } on Object {
      return false;
    }
  }
}

String _hashPassword(String password) => BCrypt.hashpw(
  password,
  BCrypt.gensalt(logRounds: AuthRepository._bcryptCost),
);

bool _verifyBcryptPassword(Map<String, String> input) {
  final actual = BCrypt.hashpw(input['password']!, input['encodedHash']!);
  final expected = input['encodedHash']!;
  if (actual.length != expected.length) return false;

  var difference = 0;
  for (var index = 0; index < actual.length; index++) {
    difference |= actual.codeUnitAt(index) ^ expected.codeUnitAt(index);
  }
  return difference == 0;
}
