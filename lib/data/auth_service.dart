import 'package:dio/dio.dart';

import 'api_client.dart';

/// Authentication backed by the FinTrack NestJS API.
class AuthService {
  AuthService._();

  static final _api = ApiClient.instance;
  static bool get isConfigured => true;

  static Future<AuthSession> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _post('auth/register', {
      'full_name': name.trim(),
      'email': email.trim(),
      'password': password,
    });
    final token = _tokenFrom(response);
    if (token != null) {
      await _api.setAccessToken(token);
      return AuthSession.fromMap(response, fallbackEmail: email.trim(), fallbackName: name.trim());
    }

    // Some NestJS register handlers return only the created user. Log in to
    // obtain the JWT required by all protected endpoints.
    return signIn(email: email, password: password);
  }

  static Future<AuthSession> signIn({
    String? email,
    String? phone,
    required String password,
  }) async {
    final response = await _post('auth/login', {
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'password': password,
    });
    final token = _tokenFrom(response);
    if (token == null) {
      throw const AuthException('Сервер не повернув токен доступу.');
    }
    await _api.setAccessToken(token);
    return AuthSession.fromMap(
      response,
      fallbackEmail: email?.trim(),
      fallbackPhone: phone?.trim(),
    );
  }

  static Future<AuthSession> signInWithGoogleIdToken(String googleIdToken) async {
    final response = await _post('auth/google', {'id_token': googleIdToken});
    final token = _tokenFrom(response);
    if (token == null) {
      throw const AuthException('Сервер не повернув токен доступу.');
    }
    await _api.setAccessToken(token);
    return AuthSession.fromMap(response);
  }

  static Future<AuthSession> signInWithAppleIdToken({
    required String appleIdToken,
    required String rawNonce,
    String? firstName,
    String? lastName,
  }) async {
    throw const AuthException(
      'Вхід через Apple ще не підтримується API. Попросіть бекенд додати POST /api/auth/apple.',
    );
  }

  static Future<Map<String, dynamic>> getMe() async {
    await _api.initialize();
    if (!_api.isAuthenticated) {
      throw const AuthException('Сесія завершилася. Увійдіть знову.');
    }
    try {
      final response = await _api.dio.get<Object?>('users/me');
      final root = apiMap(response.data);
      return apiMap(root['user']).isNotEmpty ? apiMap(root['user']) : root;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) await _api.clearAccessToken();
      throw AuthException(apiErrorMessage(error));
    }
  }

  static Future<void> sendPasswordReset(String email) async {
    await _post('auth/forgot-password', {'email': email.trim()});
  }

  /// The NestJS API currently issues a session directly and has no email
  /// verification endpoints.
  static Future<void> sendVerificationEmail(AuthSession session) async {}
  static Future<bool> isEmailVerified(AuthSession session) async => true;

  static Future<void> signOut() async {
    await _api.clearAccessToken();
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> body,
  ) async {
    await _api.initialize();
    try {
      final response = await _api.dio.post<Object?>(path, data: body);
      return apiMap(response.data);
    } on DioException catch (error) {
      throw AuthException(apiErrorMessage(error, fallback: 'Помилка авторизації.'));
    }
  }

  static String? _tokenFrom(Map<String, dynamic> data) {
    final nestedUser = apiMap(data['user']);
    final token = data['access_token'] ??
        data['accessToken'] ??
        data['token'] ??
        nestedUser['access_token'] ??
        nestedUser['accessToken'];
    return token is String && token.isNotEmpty ? token : null;
  }
}

class AuthSession {
  const AuthSession({
    required this.email,
    required this.uid,
    required this.idToken,
    this.displayName,
    this.phoneNumber,
  });

  final String? email;
  final String uid;
  /// JWT access token used in the Authorization: Bearer header.
  final String idToken;
  final String? displayName;
  final String? phoneNumber;

  factory AuthSession.fromMap(
    Map<String, dynamic> data, {
    String? fallbackEmail,
    String? fallbackPhone,
    String? fallbackName,
  }) {
    final user = apiMap(data['user']).isNotEmpty ? apiMap(data['user']) : data;
    final rawId = user['id'] ?? user['user_id'] ?? user['uid'];
    final token = AuthService._tokenFrom(data);
    if (token == null) {
      throw const AuthException('Сервер не повернув токен доступу.');
    }
    final name = user['full_name'] ?? user['displayName'] ?? user['name'];
    final email = user['email'] ?? fallbackEmail;
    final phone = user['phone'] ?? user['phone_number'] ?? fallbackPhone;
    return AuthSession(
      email: email is String ? email : null,
      uid: (rawId ?? email ?? phone ?? 'user').toString(),
      idToken: token,
      displayName: name is String && name.trim().isNotEmpty
          ? name.trim()
          : fallbackName,
      phoneNumber: phone is String ? phone : null,
    );
  }
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
