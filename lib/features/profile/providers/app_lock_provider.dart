import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../services/app_lock_service.dart';

class AppLockState {
  const AppLockState({
    this.userId,
    this.isEnabled = false,
    this.hasPin = false,
    this.lockedFlag = false,
    this.biometricEnabled = false,
    this.biometricAvailable = false,
  });

  final String? userId;
  final bool isEnabled;
  final bool hasPin;
  final bool lockedFlag;
  final bool biometricEnabled;
  final bool biometricAvailable;

  bool get isLocked => lockedFlag && isEnabled && hasPin;

  AppLockState copyWith({
    String? userId,
    bool clearUserId = false,
    bool? isEnabled,
    bool? hasPin,
    bool? lockedFlag,
    bool? biometricEnabled,
    bool? biometricAvailable,
  }) => AppLockState(
    userId: clearUserId ? null : (userId ?? this.userId),
    isEnabled: isEnabled ?? this.isEnabled,
    hasPin: hasPin ?? this.hasPin,
    lockedFlag: lockedFlag ?? this.lockedFlag,
    biometricEnabled: biometricEnabled ?? this.biometricEnabled,
    biometricAvailable: biometricAvailable ?? this.biometricAvailable,
  );
}

class AppLockController extends Notifier<AppLockState> {
  bool _suppressBackgroundLock = false;

  @override
  AppLockState build() => const AppLockState();

  AppLockService _serviceFor(String userId) => AppLockService(userId: userId);

  Future<void> syncForUser(String? userId, {bool lockIfEnabled = true}) async {
    if (userId == null || userId.isEmpty) {
      state = const AppLockState();
      return;
    }

    final userChanged = state.userId != userId;
    final service = _serviceFor(userId);
    final enabled = await service.isEnabled;
    final hasPin = await service.hasPin;
    final biometricEnabled = await service.biometricEnabled;
    final biometricAvailable = await service.canAuthenticateBiometrics();

    final shouldLock = userChanged
        ? (lockIfEnabled && enabled && hasPin)
        : (state.lockedFlag && enabled && hasPin);

    state = AppLockState(
      userId: userId,
      isEnabled: enabled,
      hasPin: hasPin,
      lockedFlag: shouldLock,
      biometricEnabled: biometricEnabled,
      biometricAvailable: biometricAvailable,
    );
  }

  Future<void> setPinAndEnable(String pin) async {
    final userId = state.userId ?? ref.read(authProvider).asData?.value?.id;
    if (userId == null) {
      throw StateError('Sign in before configuring app lock.');
    }
    final service = _serviceFor(userId);
    await service.setPin(pin);
    await service.enable();
    state = state.copyWith(
      userId: userId,
      isEnabled: true,
      hasPin: true,
      lockedFlag: false,
    );
    await _syncCloudSecurity();
  }

  Future<void> disable() async {
    final userId = state.userId ?? ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await _serviceFor(userId).disable();
    state = state.copyWith(
      isEnabled: false,
      hasPin: false,
      biometricEnabled: false,
      lockedFlag: false,
    );
    await _syncCloudSecurity();
  }

  Future<bool> toggleBiometric(bool value) async {
    final userId = state.userId ?? ref.read(authProvider).asData?.value?.id;
    if (userId == null) return false;
    final service = _serviceFor(userId);
    if (value) {
      _suppressBackgroundLock = true;
      try {
        final passed = await service.authenticateBiometric();
        if (!passed) return false;
      } finally {
        _suppressBackgroundLock = false;
      }
    }
    await service.setBiometricEnabled(value);
    state = state.copyWith(biometricEnabled: value);
    await _syncCloudSecurity();
    return true;
  }

  Future<bool> verifyAndUnlock(String pin) async {
    final userId = state.userId;
    if (userId == null) return false;
    final valid = await _serviceFor(userId).verifyPin(pin);
    if (valid) {
      state = state.copyWith(lockedFlag: false);
    }
    return valid;
  }

  Future<bool> unlockWithBiometrics() async {
    final userId = state.userId;
    if (userId == null) return false;
    _suppressBackgroundLock = true;
    try {
      final success = await _serviceFor(userId).authenticateBiometric();
      if (success) {
        state = state.copyWith(lockedFlag: false);
      }
      return success;
    } finally {
      _suppressBackgroundLock = false;
    }
  }

  void lockNow() {
    if (state.userId != null && state.isEnabled && state.hasPin) {
      state = state.copyWith(lockedFlag: true);
    }
  }

  void onAppBackgrounded() {
    if (_suppressBackgroundLock) return;
    if (state.userId != null &&
        state.isEnabled &&
        state.hasPin &&
        !state.lockedFlag) {
      state = state.copyWith(lockedFlag: true);
    }
  }

  Future<void> _syncCloudSecurity() async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null || !user.cloudAccount) return;
    try {
      await ref.read(finoraApiServiceProvider).updateSettings({
        'security': {
          'appLockEnabled': state.isEnabled,
          'biometricEnabled': state.biometricEnabled,
        },
      });
    } catch (_) {
      // App lock settings remain persisted locally even when offline.
    }
  }
}

final appLockProvider = NotifierProvider<AppLockController, AppLockState>(
  AppLockController.new,
);
