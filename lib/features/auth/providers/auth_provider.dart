import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/database_service.dart';
import '../../../core/services/finora_api_service.dart';
import '../../../features/profile/services/profile_image_service.dart';
import '../../../models/user_model.dart';
import '../repositories/auth_repository.dart';

final sessionStoreProvider = Provider<SessionStore>((ref) {
  return SecureSessionStore();
});

final finoraApiServiceProvider = Provider<FinoraApiService>((ref) {
  return FinoraApiService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    users: DatabaseService.users,
    sessionStore: ref.watch(sessionStoreProvider),
    categoriesBox: DatabaseService.categories,
    transactionsBox: DatabaseService.transactions,
  );
});

final authProvider = AsyncNotifierProvider<AuthController, UserModel?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<UserModel?> {
  @override
  Future<UserModel?> build() async {
    final api = ref.watch(finoraApiServiceProvider);
    final local = ref.watch(authRepositoryProvider);
    try {
      final remoteUser = await api.restoreSession();
      if (remoteUser != null) {
        await local.cacheCloudSession(remoteUser);
        return remoteUser;
      }
    } on FinoraApiException catch (error) {
      if (!error.isNetworkFailure) rethrow;
    }
    return local.restoreSession();
  }

  Future<UserModel> register({
    required String username,
    required String password,
  }) async {
    try {
      final session = await ref
          .read(finoraApiServiceProvider)
          .register(
            username: username,
            email: '${username.trim()}@finora.local',
            password: password,
          );
      await ref.read(authRepositoryProvider).cacheCloudSession(session.user);
      state = AsyncData(session.user);
      return session.user;
    } on FinoraApiException catch (error) {
      if (!error.isNetworkFailure) rethrow;
      return ref
          .read(authRepositoryProvider)
          .register(username: username, password: password);
    }
  }

  Future<UserModel> login({
    required String username,
    required String password,
  }) async {
    try {
      final session = await ref
          .read(finoraApiServiceProvider)
          .login(identifier: username, password: password);
      await ref.read(authRepositoryProvider).cacheCloudSession(session.user);
      state = AsyncData(session.user);
      return session.user;
    } on FinoraApiException catch (error) {
      if (!error.isNetworkFailure) rethrow;
      final user = await ref
          .read(authRepositoryProvider)
          .login(username: username, password: password);
      state = AsyncData(user);
      return user;
    }
  }

  Future<UserModel> updateProfile({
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
    final current = state.asData?.value;
    final userId = current?.id;
    if (current == null || userId == null) {
      throw StateError('Sign in before editing your profile.');
    }

    final normalizedUsername = username.trim();
    final normalizedDisplayName = displayName.trim();
    final effectivePhoto = clearProfileImagePath
        ? null
        : (profileImagePath ?? current.profileImagePath);
    final hasSettingsUpdate = currencyCode != null ||
        dateFormat != null ||
        numberFormat != null ||
        languageCode != null ||
        themeMode != null;

    if (current.cloudAccount) {
      try {
        final uploadablePhoto = clearProfileImagePath
            ? null
            : await ProfileImageService.toUploadableDataUri(effectivePhoto);
        final payload = <String, dynamic>{
          'username': normalizedUsername,
          'displayName': normalizedDisplayName,
          if (clearProfileImagePath)
            'profileImageUrl': null
          else
            'profileImageUrl': ?uploadablePhoto,
        };
        final remoteProfile = await ref
            .read(finoraApiServiceProvider)
            .updateProfile(payload);
        if (hasSettingsUpdate) {
          await ref.read(finoraApiServiceProvider).updateSettings({
            'currencyCode': ?currencyCode,
            'dateFormat': ?dateFormat,
            'numberFormat': ?numberFormat,
            'languageCode': ?languageCode,
            'themeMode': ?themeMode,
          });
        }
        final updatedUser = remoteProfile.copyWith(
          profileImagePath: clearProfileImagePath
              ? null
              : (effectivePhoto ?? remoteProfile.profileImagePath),
          clearProfileImagePath: clearProfileImagePath,
          currencyCode: currencyCode ??
              (remoteProfile.currencyCode != 'INR'
                  ? remoteProfile.currencyCode
                  : current.currencyCode),
          dateFormat: dateFormat ?? current.dateFormat,
          numberFormat: numberFormat ?? current.numberFormat,
          languageCode: languageCode ?? current.languageCode,
          themeMode: themeMode ?? current.themeMode,
          cloudAccount: true,
        );
        await ref.read(authRepositoryProvider).cacheCloudSession(updatedUser);
        state = AsyncData(updatedUser);
        return updatedUser;
      } on FinoraApiException catch (error) {
        if (!error.isNetworkFailure) rethrow;
      }
    }

    final user = await ref
        .read(authRepositoryProvider)
        .updateProfile(
          userId: userId,
          username: normalizedUsername,
          displayName: normalizedDisplayName,
          profileImagePath: effectivePhoto,
          clearProfileImagePath: clearProfileImagePath,
          currencyCode: currencyCode,
          dateFormat: dateFormat,
          numberFormat: numberFormat,
          languageCode: languageCode,
          themeMode: themeMode,
        );
    state = AsyncData(user);
    return user;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = state.asData?.value;
    final userId = user?.id;
    if (user == null || userId == null) {
      throw StateError('Sign in before changing your password.');
    }
    if (user.cloudAccount) {
      final session = await ref
          .read(finoraApiServiceProvider)
          .changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      final merged = session.user.copyWith(
        profileImagePath: user.profileImagePath ?? session.user.profileImagePath,
        currencyCode: user.currencyCode,
        dateFormat: user.dateFormat,
        numberFormat: user.numberFormat,
        languageCode: user.languageCode,
        themeMode: user.themeMode,
        cloudAccount: true,
      );
      await ref.read(authRepositoryProvider).cacheCloudSession(merged);
      state = AsyncData(merged);
    } else {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            userId: userId,
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
    }
  }

  Future<bool> verifyPassword(String password) async {
    final user = state.asData?.value;
    final userId = user?.id;
    if (user == null || userId == null) return false;
    if (user.cloudAccount) {
      try {
        await ref.read(finoraApiServiceProvider).login(
          identifier: user.username,
          password: password,
        );
        return true;
      } on FinoraApiException catch (error) {
        if (error.statusCode == 401) return false;
        return ref.read(authRepositoryProvider).verifyPassword(userId, password);
      }
    }
    return ref.read(authRepositoryProvider).verifyPassword(userId, password);
  }

  Future<void> deleteAccount() async {
    final userId = state.asData?.value?.id;
    if (userId == null) {
      throw StateError('Sign in before deleting your account.');
    }
    final user = state.asData?.value;
    if (user?.cloudAccount ?? false) {
      await ref.read(finoraApiServiceProvider).deleteAccount();
    }
    await ref.read(authRepositoryProvider).deleteAccountAndLocalData(userId);
    state = const AsyncData(null);
  }

  Future<void> logout() async {
    state = const AsyncLoading();
    try {
      await ref.read(finoraApiServiceProvider).logout();
      await ref.read(authRepositoryProvider).logout();
      state = const AsyncData(null);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }
}
