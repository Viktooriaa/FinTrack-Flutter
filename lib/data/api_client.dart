import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  ApiClient._() {
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://fintrack-backend-production-acac21c8.up.railway.app/api/',
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        headers: const {'Content-Type': 'application/json'},
      ),
    )..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final token = _accessToken;
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
            handler.next(options);
          },
        ),
      );
  }

  static final ApiClient instance = ApiClient._();
  static const _tokenKey = 'fintrack.api.accessToken.v1';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  late final Dio dio;
  String? _accessToken;
  Future<void>? _initializing;

  String? get accessToken => _accessToken;
  bool get isAuthenticated => _accessToken?.isNotEmpty == true;

  Future<void> initialize() => _initializing ??= _restoreToken();

  Future<void> _restoreToken() async {
    try {
      _accessToken = await _storage.read(key: _tokenKey);
    } catch (_) {
      _accessToken = null;
    }
  }

  Future<void> setAccessToken(String token) async {
    _accessToken = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearAccessToken() async {
    _accessToken = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {
      // The in-memory session is still cleared if secure storage is unavailable.
    }
  }
}

Map<String, dynamic> apiMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> apiMapList(Object? value) {
  if (value is List) {
    return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }
  final map = apiMap(value);
  for (final key in const ['data', 'items', 'results', 'rows']) {
    if (map[key] is List) return apiMapList(map[key]);
  }
  return const [];
}

double apiNumber(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

String apiErrorMessage(
  Object? error, {
  String fallback = 'Не вдалося зв’язатися із сервером.',
}) {
  if (error is DioException) {
    final data = error.response?.data;
    final map = apiMap(data);
    final nestedError = apiMap(map['error']);
    final message = map['message'] ??
        map['detail'] ??
        nestedError['message'] ??
        (map['error'] is String ? map['error'] : null);
    if (message is List) {
      return message.map((item) => item.toString()).join('\n');
    }
    if (message is String && message.trim().isNotEmpty) return message.trim();
    if (data is String && data.trim().isNotEmpty) {
      final missingRoute = RegExp(
        r'Cannot\s+POST\s+([^<\s]+)',
        caseSensitive: false,
      ).firstMatch(data);
      if (missingRoute != null) {
        return 'Не вдалося увійти. Перезапусти застосунок і спробуй ще раз.';
      }
      return data.replaceAll(RegExp(r'<[^>]*>'), ' ').trim();
    }

    final status = error.response?.statusCode;
    if (status != null) {
      return switch (status) {
        400 => 'Сервер відхилив дані входу (400). Перевір введені дані.',
        401 => 'Сервер не прийняв облікові дані (401). Перевір пошту, пароль або налаштування Google-входу.',
        403 => 'Сервер заборонив вхід (403). Перевір доступ цього акаунта.',
        404 => 'Сервер не знайшов маршрут авторизації (404). Повідом бекенд-розробника.',
        >= 500 => 'На сервері сталася помилка ($status). Спробуй пізніше або надішли цей код бекенд-розробнику.',
        _ => 'Сервер повернув помилку ($status).',
      };
    }
    if (error.response == null) {
      return 'Немає відповіді від сервера. Перевір інтернет і доступність API.';
    }
  }
  return fallback;
}
