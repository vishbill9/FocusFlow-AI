import 'dart:convert';

import 'package:http/http.dart' as http;

import 'token_store.dart';

/// An error answer from the FocusFlow API, e.g. code `invalid_credentials`.
class ApiException implements Exception {
  const ApiException(this.status, this.code, [this.message = '']);

  final int status;
  final String code;
  final String message;

  bool get isNetwork => status == 0;

  @override
  String toString() => 'ApiException($status, $code)';
}

/// The signed-in account as the API reports it.
class ApiUser {
  const ApiUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.cloudSyncEnabled,
  });

  factory ApiUser.fromJson(Map<String, dynamic> j) => ApiUser(
        id: j['id'] as String,
        email: j['email'] as String,
        displayName: j['display_name'] as String,
        cloudSyncEnabled: j['cloud_sync_enabled'] as bool? ?? false,
      );

  final String id;
  final String email;
  final String displayName;
  final bool cloudSyncEnabled;
}

/// Thin client for the FocusFlow FastAPI backend (docs/API_SPECIFICATION.md).
/// Refreshes the access token once on a 401 and retries the call.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.tokens,
    http.Client? client,
    this.timeout = const Duration(seconds: 25),
  }) : _http = client ?? http.Client();

  final String baseUrl;
  final TokenStore tokens;
  final Duration timeout;
  final http.Client _http;

  Future<bool> get isSignedIn async => (await tokens.read()) != null;

  Future<ApiUser> register(String email, String password, String name) =>
      _signIn('/api/v1/auth/register', {
        'email': email,
        'password': password,
        'display_name': name,
      });

  Future<ApiUser> login(String email, String password) =>
      _signIn('/api/v1/auth/login', {'email': email, 'password': password});

  Future<void> logout() async {
    final t = await tokens.read();
    await tokens.clear();
    if (t == null) return;
    try {
      await _send('POST', '/api/v1/auth/logout',
          body: {'refresh_token': t.refreshToken}, auth: false);
    } on ApiException {
      // Signed out locally either way.
    }
  }

  Future<ApiUser> me() async =>
      ApiUser.fromJson(await _send('GET', '/api/v1/me') as Map<String, dynamic>);

  Future<ApiUser> setCloudSync(bool enabled) async => ApiUser.fromJson(
        await _send('PATCH', '/api/v1/me', body: {'cloud_sync_enabled': enabled})
            as Map<String, dynamic>,
      );

  Future<void> recordConsent(String kind, String version, bool granted) =>
      _send('POST', '/api/v1/me/consents',
          body: {'kind': kind, 'version': version, 'granted': granted});

  Future<void> putSession(String id, Map<String, dynamic> aggregate) =>
      _send('PUT', '/api/v1/sessions/$id', body: aggregate);

  Future<Map<String, dynamic>> sessionSummary(Map<String, dynamic> aggregate,
          {String? sessionId}) async =>
      await _send('POST', '/api/v1/ai/session-summary', body: {
        'session': aggregate,
        if (sessionId != null) 'session_id': sessionId,
      }) as Map<String, dynamic>;

  Future<Map<String, dynamic>> coachChat(String message,
          {Map<String, dynamic>? context}) async =>
      await _send('POST', '/api/v1/ai/coach-chat', body: {
        'message': message,
        if (context != null) 'context': context,
      }) as Map<String, dynamic>;

  Future<void> deleteAccount() async {
    await _send('DELETE', '/api/v1/me');
    await tokens.clear();
  }

  Future<ApiUser> _signIn(String path, Map<String, dynamic> body) async {
    final j = await _send('POST', path, body: body, auth: false)
        as Map<String, dynamic>;
    await tokens.write(AuthTokens(
      accessToken: j['access_token'] as String,
      refreshToken: j['refresh_token'] as String,
    ));
    return ApiUser.fromJson(j['user'] as Map<String, dynamic>);
  }

  Future<bool> _refresh() async {
    final t = await tokens.read();
    if (t == null) return false;
    try {
      final j = await _send('POST', '/api/v1/auth/refresh',
          body: {'refresh_token': t.refreshToken}, auth: false, retry: false)
          as Map<String, dynamic>;
      await tokens.write(AuthTokens(
        accessToken: j['access_token'] as String,
        refreshToken: j['refresh_token'] as String,
      ));
      return true;
    } on ApiException catch (e) {
      if (e.status == 401) await tokens.clear();
      return false;
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool retry = true,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (auth) {
      final t = await tokens.read();
      if (t == null) throw const ApiException(401, 'not_signed_in');
      headers['Authorization'] = 'Bearer ${t.accessToken}';
    }
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(
        await _http.send(request).timeout(timeout),
      );
    } catch (_) {
      throw const ApiException(0, 'network_error');
    }

    if (res.statusCode == 401 && auth && retry && await _refresh()) {
      return _send(method, path, body: body, auth: auth, retry: false);
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.body.isEmpty ? null : jsonDecode(res.body);
    }
    var code = 'http_${res.statusCode}';
    var message = '';
    try {
      final err = (jsonDecode(res.body) as Map<String, dynamic>)['error']
          as Map<String, dynamic>;
      code = err['code'] as String? ?? code;
      message = err['message'] as String? ?? '';
    } catch (_) {
      // Keep the status-based code.
    }
    throw ApiException(res.statusCode, code, message);
  }
}
