import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'auth_service.dart';

class AppleAuthService {
  AppleAuthService._();

  static const _serviceId = String.fromEnvironment('APPLE_SERVICE_ID');
  static const _redirectUri = String.fromEnvironment('APPLE_REDIRECT_URI');

  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get isConfigured =>
      isSupportedPlatform &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          (_serviceId.isNotEmpty && _redirectUri.isNotEmpty));

  static Future<AppleSignInCredential?> authenticate() async {
    if (!isSupportedPlatform) {
      throw const AuthException(
        'Вхід через Apple доступний у версіях FinTrack для iOS та Android.',
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android && !isConfigured) {
      throw const AuthException(
        'Apple-вхід на Android ще не налаштований. Додайте Apple Service ID і HTTPS callback URL за інструкцією в docs/firebase_auth_setup.md.',
      );
    }

    final rawNonce = generateNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
    final state = generateNonce();

    try {
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
        state: state,
        webAuthenticationOptions:
            defaultTargetPlatform == TargetPlatform.android
            ? WebAuthenticationOptions(
                clientId: _serviceId,
                redirectUri: Uri.parse(_redirectUri),
              )
            : null,
      );

      if (appleCredential.state != state) {
        throw const AuthException(
          'Не вдалося перевірити відповідь Apple. Спробуйте ввійти ще раз.',
        );
      }

      final idToken = appleCredential.identityToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException('Apple не повернув токен входу.');
      }

      final givenName = appleCredential.givenName?.trim();
      final familyName = appleCredential.familyName?.trim();
      return AppleSignInCredential(
        idToken: idToken,
        rawNonce: rawNonce,
        firstName: givenName == null || givenName.isEmpty ? null : givenName,
        lastName: familyName == null || familyName.isEmpty ? null : familyName,
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) return null;
      throw const AuthException(
        'Apple-вхід не завершився. Перевірте налаштування Apple та спробуйте ще раз.',
      );
    } on SignInWithAppleNotSupportedException {
      throw const AuthException('Цей пристрій не підтримує вхід через Apple.');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Не вдалося під’єднатися до Apple. Перевірте налаштування входу та інтернет.',
      );
    }
  }
}

class AppleSignInCredential {
  const AppleSignInCredential({
    required this.idToken,
    required this.rawNonce,
    this.firstName,
    this.lastName,
  });

  final String idToken;
  final String rawNonce;
  final String? firstName;
  final String? lastName;
}
