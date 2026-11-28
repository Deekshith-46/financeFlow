import 'dart:convert';
import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../models/user_model.dart';

class FinoraApiException implements Exception {
  const FinoraApiException(this.message, {this.statusCode, this.responseBody});

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? responseBody;
  bool get isNetworkFailure => statusCode == null;

  @override
  String toString() => message;
}

class FinoraApiSession {
  const FinoraApiSession({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
  });

  final UserModel user;
  final String accessToken;
  final String refreshToken;
}

class FinoraApiService {
  FinoraApiService({http.Client? client, FlutterSecureStorage? secureStorage})
    : _client = client ?? http.Client(),
      _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _accessTokenKey = 'finora_access_token';
  static const String _refreshTokenKey = 'finora_refresh_token';
  static const String _baseUrl = String.fromEnvironment(
    'FINORA_API_BASE_URL',
    defaultValue: 'http://localhost:8080/api/v1',
  );

  final http.Client _client;
  final FlutterSecureStorage _secureStorage;

  Future<FinoraApiSession> register({
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) async {
    final response = await _request(
      'POST',
      '/auth/register',
      body: {
        'username': username.trim(),
        'email': email.trim(),
        if (displayName != null && displayName.trim().isNotEmpty)
          'displayName': displayName.trim(),
        'password': password,
      },
    );

    final body = _readBody(response);
    final data = body['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const FinoraApiException('Registration failed.');
    }
    final user = _mapUser(data['user'] as Map<String, dynamic>? ?? {});
    final tokens = await _storeSession(
      accessToken: data['accessToken'] as String?,
      refreshToken: data['refreshToken'] as String?,
    );
    return FinoraApiSession(
      user: user,
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
  }

  Future<FinoraApiSession> login({
    required String identifier,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/auth/login',
      body: {'identifier': identifier.trim(), 'password': password},
    );

    final body = _readBody(response);
    final data = body['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const FinoraApiException('Login failed.');
    }
    final user = _mapUser(data['user'] as Map<String, dynamic>? ?? {});
    final tokens = await _storeSession(
      accessToken: data['accessToken'] as String?,
      refreshToken: data['refreshToken'] as String?,
    );
    return FinoraApiSession(
      user: user,
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
  }

  Future<UserModel> fetchProfile() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }

    final response = await _request(
      'GET',
      '/auth/me',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Profile could not be loaded.');
    }
    return _mapUser(data);
  }

  Future<UserModel> updateProfile(Map<String, dynamic> payload) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'PATCH',
      '/auth/me',
      body: payload,
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Profile update failed.');
    }
    return _mapUser(data);
  }

  Future<FinoraApiSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/auth/change-password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = _readBody(response)['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Password change failed.');
    }
    final userData = data['user'];
    if (userData is! Map<String, dynamic>) {
      throw const FinoraApiException('The server returned an invalid session.');
    }
    final tokens = await _storeSession(
      accessToken: data['accessToken'] as String?,
      refreshToken: data['refreshToken'] as String?,
    );
    return FinoraApiSession(
      user: _mapUser(userData),
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
  }

  Future<void> deleteAccount() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    await _request(
      'DELETE',
      '/auth/me',
      headers: {'Authorization': 'Bearer $token'},
    );
    await clearSession();
  }

  Future<Map<String, dynamic>> getSettings() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/settings',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Settings could not be loaded.');
    }
    return data;
  }

  Future<Map<String, dynamic>> updateSettings(
    Map<String, dynamic> payload,
  ) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'PATCH',
      '/settings',
      body: payload,
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Settings update failed.');
    }
    return data;
  }

  Future<Map<String, dynamic>> getDashboard() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/analytics/dashboard',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Dashboard data could not be loaded.');
    }
    return data;
  }

  Future<Map<String, dynamic>> getAnalyticsSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final query = <String, String>{};
    if (from != null) query['from'] = from.toUtc().toIso8601String();
    if (to != null) query['to'] = to.toUtc().toIso8601String();
    final response = await _request(
      'GET',
      '/analytics/summary',
      query: query,
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Summary data could not be loaded.');
    }
    return data;
  }

  Future<List<dynamic>> getIncomeCategories() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/income/categories',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! List) return const <dynamic>[];
    return data;
  }

  Future<Map<String, dynamic>> createIncomeCategory({
    required String name,
    required int iconCodePoint,
    required int colorValue,
  }) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/income/categories',
      body: {
        'name': name,
        'iconCodePoint': iconCodePoint,
        'colorValue': colorValue,
      },
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Income category creation failed.');
    }
    return data;
  }

  Future<List<dynamic>> getExpenseCategories() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/expense/categories',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! List) return const <dynamic>[];
    return data;
  }

  Future<Map<String, dynamic>> createExpenseCategory({
    required String name,
    required int iconCodePoint,
    required int colorValue,
  }) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/expense/categories',
      body: {
        'name': name,
        'iconCodePoint': iconCodePoint,
        'colorValue': colorValue,
      },
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Expense category creation failed.');
    }
    return data;
  }

  Future<Map<String, dynamic>> createIncomeTransaction(
    Map<String, dynamic> payload,
  ) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/income/transactions',
      body: payload,
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Income transaction creation failed.');
    }
    return data;
  }

  Future<Map<String, dynamic>> createExpenseTransaction(
    Map<String, dynamic> payload,
  ) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/expense/transactions',
      body: payload,
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Expense transaction creation failed.');
    }
    return data;
  }

  Future<Map<String, dynamic>> pushSyncOperations(
    List<Map<String, Object?>> operations,
  ) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/sync/push',
      body: {
        'operations': operations
            .map(
              (operation) => {
                'operationId': operation['operationId'],
                'clientId': operation['clientId'],
                'entityType': operation['entityType'],
                'operation': operation['operation'],
                'baseVersion': operation['baseVersion'],
                'payload': operation['payload'],
              },
            )
            .toList(growable: false),
      },
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = _readBody(response)['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Sync push returned an invalid response.');
    }
    return data;
  }

  Future<Map<String, dynamic>> pullSyncChanges({
    required String cursor,
    int limit = 200,
  }) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/sync/pull',
      query: {'cursor': cursor, 'limit': '$limit'},
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = _readBody(response)['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Sync pull returned an invalid response.');
    }
    return data;
  }

  // ── Accounts ──────────────────────────────────────────────────────────────

  /// Fetch all non-deleted accounts for the authenticated user.
  Future<List<dynamic>> getAccounts() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/accounts',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! List) return const <dynamic>[];
    return data;
  }

  /// Create a new account via the REST API (used for direct-write paths;
  /// normal flow goes through the sync queue).
  Future<Map<String, dynamic>> createAccount(
      Map<String, dynamic> payload) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'POST',
      '/accounts',
      body: payload,
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Account creation failed.');
    }
    return data;
  }

  /// Fetch the balance summary for a single account.
  Future<Map<String, dynamic>> getAccountSummary(String accountId) async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/accounts/$accountId/summary',
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _readBody(response);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException('Account summary could not be loaded.');
    }
    return data;
  }

  Future<Map<String, dynamic>> getSyncStatus() async {
    final token = await accessToken;
    if (token == null || token.isEmpty) {
      throw const FinoraApiException('No active session found.');
    }
    final response = await _request(
      'GET',
      '/sync/status',
      headers: {'Authorization': 'Bearer $token'},
    );
    final data = _readBody(response)['data'];
    if (data is! Map<String, dynamic>) {
      throw const FinoraApiException(
        'Sync status returned an invalid response.',
      );
    }
    return data;
  }

  Future<void> logout() async {
    final refreshToken = await this.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      try {
        await _request(
          'POST',
          '/auth/logout',
          body: {'refreshToken': refreshToken},
        );
      } catch (_) {
        // Ignore remote logout failures; local cleanup still must happen.
      }
    }
    await clearSession();
  }

  Future<void> clearSession() async {
    await _secureStorage.delete(key: _accessTokenKey);
    await _secureStorage.delete(key: _refreshTokenKey);
  }

  Future<UserModel?> restoreSession() async {
    final accessToken = await this.accessToken;
    if (accessToken == null || accessToken.isEmpty) return null;
    try {
      return await fetchProfile();
    } on FinoraApiException catch (error) {
      if (error.isNetworkFailure) rethrow;
      await clearSession();
      return null;
    }
  }

  Future<String?> get accessToken => _secureStorage.read(key: _accessTokenKey);
  Future<String?> get refreshToken =>
      _secureStorage.read(key: _refreshTokenKey);

  Future<_StoredTokens> _storeSession({
    required String? accessToken,
    required String? refreshToken,
  }) async {
    final safeAccessToken = accessToken ?? '';
    final safeRefreshToken = refreshToken ?? '';
    if (safeAccessToken.isEmpty) {
      throw const FinoraApiException(
        'The backend did not return an access token.',
      );
    }
    if (safeRefreshToken.isEmpty) {
      throw const FinoraApiException(
        'The backend did not return a refresh token.',
      );
    }
    await _secureStorage.write(key: _accessTokenKey, value: safeAccessToken);
    await _secureStorage.write(key: _refreshTokenKey, value: safeRefreshToken);
    return _StoredTokens(
      accessToken: safeAccessToken,
      refreshToken: safeRefreshToken,
    );
  }

  Future<http.Response> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$_baseUrl$path')
        .replace(queryParameters: {...?query});

    final requestHeaders = <String, String>{
      'Content-Type': 'application/json',
      ...?headers,
    };

    final encodedBody = body == null ? null : jsonEncode(body);
    final response = await _send(method, uri, requestHeaders, encodedBody);

    final authorization = requestHeaders['Authorization'];
    if (response.statusCode == 401 &&
        authorization != null &&
        path != '/auth/refresh' &&
        path != '/auth/login' &&
        path != '/auth/register') {
      final refreshedToken = await _refreshAccessToken();
      requestHeaders['Authorization'] = 'Bearer $refreshedToken';
      return _send(method, uri, requestHeaders, encodedBody);
    }

    if (response.statusCode >= 400) {
      final payload = _safeJson(response.body);
      final details = payload['error']?['details'];
      String? detailMessage;
      if (details is List && details.isNotEmpty && details.first is Map) {
        detailMessage = (details.first as Map)['message']?.toString();
      }
      final message =
          detailMessage ??
          payload['error']?['message'] as String? ??
          'Backend request failed (${response.statusCode}).';
      throw FinoraApiException(
        message,
        statusCode: response.statusCode,
        responseBody: payload,
      );
    }

    return response;
  }

  Future<http.Response> _send(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) async {
    try {
      switch (method) {
        case 'GET':
          return await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15));
        case 'POST':
          return await _client
              .post(uri, headers: headers, body: body)
              .timeout(const Duration(seconds: 15));
        case 'PATCH':
          return await _client
              .patch(uri, headers: headers, body: body)
              .timeout(const Duration(seconds: 15));
        case 'DELETE':
          return await _client
              .delete(uri, headers: headers, body: body)
              .timeout(const Duration(seconds: 15));
        default:
          throw FinoraApiException('Unsupported method: $method');
      }
    } on FinoraApiException {
      rethrow;
    } on Object {
      throw const FinoraApiException(
        'Could not reach the Finora server. Your local data is unchanged.',
      );
    }
  }

  Future<String> _refreshAccessToken() async {
    final token = await refreshToken;
    if (token == null || token.isEmpty) {
      await clearSession();
      throw const FinoraApiException(
        'Your session expired. Please sign in again.',
        statusCode: 401,
      );
    }
    try {
      final response = await _send(
        'POST',
        Uri.parse('$_baseUrl/auth/refresh'),
        const {'Content-Type': 'application/json'},
        jsonEncode({'refreshToken': token}),
      );
      if (response.statusCode >= 400) {
        await clearSession();
        throw FinoraApiException(
          'Your session expired. Please sign in again.',
          statusCode: response.statusCode,
        );
      }
      final data = _readBody(response)['data'];
      if (data is! Map<String, dynamic>) {
        await clearSession();
        throw const FinoraApiException(
          'The server returned an invalid refresh response.',
        );
      }
      final stored = await _storeSession(
        accessToken: data['accessToken'] as String?,
        refreshToken: data['refreshToken'] as String?,
      );
      return stored.accessToken;
    } on FinoraApiException {
      rethrow;
    }
  }

  Map<String, dynamic> _readBody(http.Response response) {
    final decoded = _safeJson(response.body);
    return decoded;
  }

  Map<String, dynamic> _safeJson(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
      return <String, dynamic>{'value': decoded};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  UserModel _mapUser(Map<String, dynamic> data) {
    final createdAtRaw =
        data['createdAt'] ??
        data['updatedAt'] ??
        DateTime.now().toUtc().toIso8601String();
    return UserModel(
      id: data['id'] as String? ?? '',
      username: data['username'] as String? ?? '',
      displayName:
          data['displayName'] as String? ?? data['username'] as String? ?? '',
      createdAt:
          DateTime.tryParse(createdAtRaw.toString()) ?? DateTime.now().toUtc(),
      profileImagePath:
          data['profileImageUrl'] as String? ??
          data['profileImagePath'] as String?,
      currencyCode:
          (data['settings'] as Map<String, dynamic>?)?['currencyCode']
              as String? ??
          'INR',
      dateFormat:
          (data['settings'] as Map<String, dynamic>?)?['dateFormat']
              as String? ??
          'dd/MM/yyyy',
      numberFormat:
          (data['settings'] as Map<String, dynamic>?)?['numberFormat']
              as String? ??
          'en_IN',
      languageCode:
          (data['settings'] as Map<String, dynamic>?)?['languageCode']
              as String? ??
          'en',
      themeMode:
          (data['settings'] as Map<String, dynamic>?)?['themeMode']
              as String? ??
          'system',
      cloudAccount: true,
    );
  }
}

class _StoredTokens {
  const _StoredTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;
}
