import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/core/api/api_client.dart';
import 'package:focusflow_ai/core/api/token_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _user = {
  'id': 'u1',
  'email': 'judge@example.com',
  'display_name': 'Judge',
  'cloud_sync_enabled': false,
};

http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body), status,
    headers: {'content-type': 'application/json'});

void main() {
  test('sign-in stores both tokens and returns the user', () async {
    final store = MemoryTokenStore();
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: store,
      client: MockClient((req) async {
        expect(req.url.path, '/api/v1/auth/login');
        expect(req.headers.containsKey('Authorization'), false);
        return _json(
            {'access_token': 'a1', 'refresh_token': 'r1', 'user': _user});
      }),
    );
    final user = await api.login('judge@example.com', 'long-password-1');
    expect(user.displayName, 'Judge');
    expect((await store.read())!.refreshToken, 'r1');
  });

  test('a 401 refreshes once and retries with the new token', () async {
    final store = MemoryTokenStore()
      ..tokens = const AuthTokens(accessToken: 'old', refreshToken: 'r1');
    final seen = <String>[];
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: store,
      client: MockClient((req) async {
        seen.add('${req.url.path} ${req.headers['Authorization'] ?? '-'}');
        if (req.url.path == '/api/v1/auth/refresh') {
          return _json(
              {'access_token': 'new', 'refresh_token': 'r2', 'user': _user});
        }
        return req.headers['Authorization'] == 'Bearer new'
            ? _json(_user)
            : _json({'error': {'code': 'unauthorized'}}, 401);
      }),
    );
    final user = await api.me();
    expect(user.id, 'u1');
    expect(seen, [
      '/api/v1/me Bearer old',
      '/api/v1/auth/refresh -',
      '/api/v1/me Bearer new',
    ]);
    expect((await store.read())!.refreshToken, 'r2');
  });

  test('a refused refresh signs the phone out', () async {
    final store = MemoryTokenStore()
      ..tokens = const AuthTokens(accessToken: 'old', refreshToken: 'r1');
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: store,
      client: MockClient((_) async =>
          _json({'error': {'code': 'invalid_refresh_token'}}, 401)),
    );
    await expectLater(api.me(), throwsA(isA<ApiException>()));
    expect(await store.read(), isNull);
  });

  test('error envelope becomes a code; no token means not_signed_in', () async {
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: MemoryTokenStore(),
      client: MockClient((_) async =>
          _json({'error': {'code': 'email_taken', 'message': 'x'}}, 409)),
    );
    await expectLater(
      api.register('a@b.co', 'long-password-1', 'A'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'email_taken')),
    );
    await expectLater(
      api.me(),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'not_signed_in')),
    );
  });

  test('a dropped connection is a network_error', () async {
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: MemoryTokenStore(),
      client: MockClient((_) async => throw http.ClientException('down')),
    );
    await expectLater(
      api.login('a@b.co', 'x'),
      throwsA(isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', true)),
    );
  });
}
