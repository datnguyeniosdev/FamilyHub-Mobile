import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The server answered with an error body `{"error":{"code","message","request_id"}}`.
class ApiException implements Exception {
  const ApiException(this.status, this.code, [this.requestId, this.details]);
  final int status;
  final String code;
  final String? requestId;

  /// Optional machine-readable context from the server (for example which plan limit was hit).
  final Map<String, dynamic>? details;
  @override
  String toString() => 'ApiException($status $code)';
}

/// Could not reach the server (offline, DNS, timeout, TLS). Safe to queue and retry.
class NetworkException implements Exception {
  const NetworkException([this.cause]);
  final Object? cause;
  @override
  String toString() => 'NetworkException($cause)';
}

/// Access/refresh token pair. ponytail: SharedPreferences is not secure storage. Move to Keychain/Keystore
/// (flutter_secure_storage) before release; the interface below is the only place that changes.
abstract interface class TokenStore {
  String? get access;
  String? get refresh;
  Future<void> save(String access, String refresh);
  Future<void> clear();
}

class PrefsTokenStore implements TokenStore {
  PrefsTokenStore(this._p);
  final SharedPreferences _p;
  @override
  String? get access => _p.getString('fh.access');
  @override
  String? get refresh => _p.getString('fh.refresh');
  @override
  Future<void> save(String access, String refresh) async {
    await _p.setString('fh.access', access);
    await _p.setString('fh.refresh', refresh);
  }

  @override
  Future<void> clear() async {
    await _p.remove('fh.access');
    await _p.remove('fh.refresh');
  }
}

/// Thin JSON client for the Family Hug server (docs/api/openapi.yaml in the server repo).
/// - Adds the bearer token; on 401 it rotates the refresh token ONCE (single-flight) and retries the request.
/// - A refresh token is never reused: the server revokes the whole session if a rotated token is replayed.
/// - Throws [ApiException] / [NetworkException]; repositories turn those into domain [Failure]s via [guard].
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokens,
    HttpClient? http,
    this.timeout = const Duration(seconds: 15),
  }) : _base = Uri.parse(
         baseUrl.endsWith('/')
             ? baseUrl.substring(0, baseUrl.length - 1)
             : baseUrl,
       ),
       _http =
           http ??
           (HttpClient()..connectionTimeout = const Duration(seconds: 8));

  final Uri _base;
  final HttpClient _http;
  final TokenStore tokens;
  final Duration timeout;
  Future<bool>? _refreshing;

  /// Called when the session can no longer be refreshed (revoked, expired). The app should return to sign-in.
  void Function()? onSignedOut;

  Future<Map<String, dynamic>?> get(String path, {bool auth = true}) =>
      request('GET', path, auth: auth);
  Future<Map<String, dynamic>?> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool auth = true,
  }) => request('POST', path, body: body, headers: headers, auth: auth);

  Future<Map<String, dynamic>?> request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool auth = true,
  }) async {
    try {
      return await _once(method, path, body, headers, auth);
    } on ApiException catch (e) {
      if (auth &&
          e.status == 401 &&
          e.code == 'UNAUTHORIZED' &&
          tokens.refresh != null) {
        if (await (_refreshing ??= _refresh().whenComplete(
          () => _refreshing = null,
        ))) {
          return _once(method, path, body, headers, auth);
        }
      }
      rethrow;
    }
  }

  Future<bool> _refresh() async {
    final rt = tokens.refresh;
    if (rt == null) return false;
    try {
      final r = await _once(
        'POST',
        '/auth/refresh',
        {'refresh_token': rt},
        null,
        false,
      );
      await tokens.save(
        r!['access_token'] as String,
        r['refresh_token'] as String,
      );
      return true;
    } on ApiException {
      await tokens
          .clear(); // revoked / reused / expired: the user must sign in again
      onSignedOut?.call();
      return false;
    } on NetworkException {
      return false; // keep tokens: this is just offline
    }
  }

  Future<Map<String, dynamic>?> _once(
    String method,
    String path,
    Object? body,
    Map<String, String>? headers,
    bool auth,
  ) async {
    try {
      final u = Uri.parse(path); // path may carry a query string
      final uri = _base.replace(
        path: '${_base.path}/v1${u.path}',
        query: u.hasQuery ? u.query : null,
      );
      final req = await _http.openUrl(method, uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (auth && tokens.access != null) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${tokens.access}',
        );
      }
      headers?.forEach(req.headers.set);
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(timeout);
      final text = await res.transform(utf8.decoder).join().timeout(timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return text.isEmpty ? null : jsonDecode(text) as Map<String, dynamic>;
      }
      String code = 'HTTP_${res.statusCode}';
      String? rid;
      Map<String, dynamic>? details;
      try {
        final e =
            (jsonDecode(text) as Map<String, dynamic>)['error']
                as Map<String, dynamic>;
        code = e['code'] as String;
        rid = e['request_id'] as String?;
        details = e['details'] as Map<String, dynamic>?;
      } catch (_) {}
      throw ApiException(res.statusCode, code, rid, details);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw NetworkException(e);
    } on TimeoutException catch (e) {
      throw NetworkException(e);
    } on HttpException catch (e) {
      throw NetworkException(e);
    } on HandshakeException catch (e) {
      throw NetworkException(e);
    }
  }
}

/// Server error code -> domain failure. Screens localize from these (no English parsing).
Failure failureFor(ApiException e) => switch (e.code) {
  'UNAUTHORIZED' ||
  'INVALID_CREDENTIALS' ||
  'REFRESH_TOKEN_REUSED' ||
  'FORBIDDEN' => PermissionFailure(e.code),
  'NOT_FOUND' => const NotFoundFailure(),
  'OCCURRENCE_EXPIRED' ||
  'OCCURRENCE_CLOSED' ||
  'PAIRING_INVALID' => const ExpiredFailure(),
  'OCCURRENCE_NOT_DUE' => const ValidationFailure('not_due'),
  'VALIDATION_FAILED' || 'IDENTIFIER_TAKEN' || 'IDEMPOTENCY_KEY_REUSED' => ValidationFailure(e.code),
  'PLAN_LIMIT_REACHED' => PlanLimitFailure(
    (e.details?['limit'] as String?) ?? 'unknown',
    max: (e.details?['max'] as num?)?.toInt(),
    used: (e.details?['used'] as num?)?.toInt(),
  ),
  'RATE_LIMITED' => const ServerFailure('rate_limited'),
  _ => ServerFailure(e.code),
};

/// Runs [body] and converts transport/API errors to [Err]. Unknown exceptions become [UnknownFailure].
Future<Result<T>> guard<T>(Future<T> Function() body) async {
  try {
    return Ok(await body());
  } on ApiException catch (e) {
    return Err(failureFor(e));
  } on NetworkException {
    return const Err(NetworkFailure());
  } catch (e) {
    return Err(UnknownFailure('$e'));
  }
}
