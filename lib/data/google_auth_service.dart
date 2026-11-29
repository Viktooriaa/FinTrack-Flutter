import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_service.dart';

class GoogleAuthService {
  GoogleAuthService._();

  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static const _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  static Future<void>? _initialization;

  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get isConfigured =>
      isSupportedPlatform &&
      _serverClientId.isNotEmpty &&
      (defaultTargetPlatform != TargetPlatform.iOS || _iosClientId.isNotEmpty);

  static Future<String?> authenticate() async {
    if (!isSupportedPlatform) {
      throw const AuthException(
        'Вхід через Google зараз доступний у версіях для Android та iOS.',
      );
    }
    if (!isConfigured) {
      throw const AuthException(
        'Google-вхід ще не налаштований. Додайте OAuth Client ID згідно з docs/firebase_auth_setup.md.',
      );
    }

    try {
      _initialization ??= _googleSignIn.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? _iosClientId
            : null,
        serverClientId: _serverClientId,
      );
      await _initialization;

      if (!_googleSignIn.supportsAuthenticate()) {
        throw const AuthException(
          'Цей пристрій не підтримує вхід через Google у застосунку.',
        );
      }

      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          'Google не повернув токен входу. Перевірте OAuth Client ID.',
        );
      }
      return idToken;
    } on AuthException {
      rethrow;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const AuthException(
          'Не вдалося налаштувати Google-вхід. Перевірте OAuth Client ID, package name та SHA-1 у Firebase.',
        );
      }
      if (error.code == GoogleSignInExceptionCode.uiUnavailable) {
        throw const AuthException(
          'Google-вхід недоступний на цьому пристрої. Перевірте Google Play Services.',
        );
      }
      throw const AuthException(
        'Не вдалося ввійти через Google. Спробуйте ще раз.',
      );
    } catch (_) {
      throw const AuthException(
        'Не вдалося під’єднати Google-вхід. Перевірте OAuth Client ID та підключення до інтернету.',
      );
    }
  }
}
