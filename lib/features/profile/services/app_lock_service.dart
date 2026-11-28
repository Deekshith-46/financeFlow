// ignore_for_file: curly_braces_in_flow_control_structures

import 'package:bcrypt/bcrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLockService {
  AppLockService({
    FlutterSecureStorage? storage,
    LocalAuthentication? localAuth,
    this.userId = 'device',
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _localAuth = localAuth ?? LocalAuthentication();

  final String userId;
  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;

  String get _enabledKey => 'finora_app_lock_${userId}_enabled';
  String get _pinKey => 'finora_app_lock_${userId}_pin_hash';
  String get _biometricKey => 'finora_app_lock_${userId}_biometric_enabled';

  Future<String?> _read(String key) async {
    try {
      final secure = await _storage.read(key: key);
      if (secure != null) return secure;
    } on Object {
      // Fall back to SharedPreferences when platform keychain/WebCrypto is unavailable.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } on Object {
      return null;
    }
  }

  Future<void> _write(String key, String value) async {
    var wroteSecure = false;
    try {
      await _storage.write(key: key, value: value);
      final verified = await _storage.read(key: key);
      wroteSecure = verified == value;
    } on Object {
      wroteSecure = false;
    }
    if (!wroteSecure) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    }
  }

  Future<void> _delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on Object {
      // Ignore secure storage delete failure and clean fallback store too.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } on Object {
      // No-op when preferences are unavailable.
    }
  }

  Future<bool> get isEnabled async => (await _read(_enabledKey)) == 'true';

  Future<bool> get biometricEnabled async =>
      (await _read(_biometricKey)) == 'true';

  Future<bool> get hasPin async => (await _read(_pinKey)) != null;

  Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{6}$').hasMatch(pin))
      throw const FormatException('PIN must be six digits.');
    await _write(_pinKey, BCrypt.hashpw(pin, BCrypt.gensalt(logRounds: 10)));
  }

  Future<bool> verifyPin(String pin) async {
    final hash = await _read(_pinKey);
    if (hash == null || !RegExp(r'^\d{6}$').hasMatch(pin)) return false;
    try {
      return BCrypt.checkpw(pin, hash);
    } on Object {
      return false;
    }
  }

  Future<void> enable() async {
    if (!await hasPin) throw StateError('Set a PIN before enabling app lock.');
    await _write(_enabledKey, 'true');
  }

  Future<void> disable() async {
    await _write(_enabledKey, 'false');
    await _write(_biometricKey, 'false');
    await _delete(_pinKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !await canAuthenticateBiometrics()) {
      throw StateError(
        'Biometric authentication is not available on this device.',
      );
    }
    await _write(_biometricKey, enabled ? 'true' : 'false');
  }

  Future<bool> canAuthenticateBiometrics() async {
    try {
      return await _localAuth.isDeviceSupported() &&
          await _localAuth.canCheckBiometrics &&
          (await _localAuth.getAvailableBiometrics()).isNotEmpty;
    } on Object {
      return false;
    }
  }

  Future<bool> authenticateBiometric() async {
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your Finora financial data',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      return false;
    }
  }
}
