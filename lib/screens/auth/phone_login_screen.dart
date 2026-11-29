import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../data/auth_service.dart';
import '../../data/user_profile_store.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/page_back_button.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _auth = FirebaseAuth.instance;
  String? _verificationId;
  ConfirmationResult? _webConfirmation;
  bool _sending = false;
  bool _confirming = false;

  bool get _codeSent => _verificationId != null || _webConfirmation != null;

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        leading: const PageBackButton(fallbackRoute: '/login'),
        title: const Text('Вхід за телефоном'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _codeSent ? 'Введи код із SMS' : 'Вкажи свій номер телефону',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _codeSent
                    ? 'Ми надіслали код на ${_phoneController.text.trim()}.'
                    : 'Надішлемо SMS для підтвердження номера.',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _phoneController,
                enabled: !_codeSent && !_sending,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                decoration: _decoration('Номер телефону, наприклад +380…'),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  maxLength: 6,
                  decoration: _decoration('Код підтвердження'),
                ),
              ],
              const SizedBox(height: 10),
              PrimaryButton(
                text: _codeSent
                    ? (_confirming ? 'Перевіряємо…' : 'Підтвердити код')
                    : (_sending ? 'Надсилаємо код…' : 'Надіслати код'),
                onPressed: _sending || _confirming
                    ? null
                    : _codeSent
                    ? _confirmCode
                    : _sendCode,
              ),
              if (_codeSent)
                TextButton(
                  onPressed: _sending || _confirming
                      ? null
                      : () => setState(() {
                          _verificationId = null;
                          _webConfirmation = null;
                          _codeController.clear();
                        }),
                  child: const Text('Змінити номер'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.primary),
    ),
  );

  Future<void> _sendCode() async {
    final phone = _phoneController.text.replaceAll(RegExp(r'[\s().-]'), '');
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
      _showMessage('Введи номер у міжнародному форматі, наприклад +380…');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _sending = true);
    try {
      if (kIsWeb) {
        _webConfirmation = await _auth.signInWithPhoneNumber(phone);
        if (mounted) setState(() => _sending = false);
        return;
      }
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (credential) async {
          await _completeSignIn(() => _auth.signInWithCredential(credential));
        },
        verificationFailed: (error) {
          if (mounted) {
            setState(() => _sending = false);
            _showMessage(_authError(error));
          }
        },
        codeSent: (verificationId, _) {
          if (mounted) {
            setState(() {
              _verificationId = verificationId;
              _sending = false;
            });
          }
        },
        codeAutoRetrievalTimeout: (verificationId) {
          _verificationId = verificationId;
        },
      );
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        _showMessage(_authError(error));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        _showMessage(
          'Не вдалося надіслати SMS. Перевір налаштування Firebase.',
        );
      }
    }
  }

  Future<void> _confirmCode() async {
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Введи шестизначний код із SMS.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _confirming = true);
    try {
      if (_webConfirmation != null) {
        await _completeSignIn(() => _webConfirmation!.confirm(code));
        return;
      }
      final verificationId = _verificationId;
      if (verificationId == null) {
        _showMessage('Запроси новий код підтвердження.');
        return;
      }
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: code,
      );
      await _completeSignIn(() => _auth.signInWithCredential(credential));
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(_authError(error));
    } catch (_) {
      if (mounted) _showMessage('Не вдалося підтвердити код. Спробуй ще раз.');
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _completeSignIn(Future<UserCredential> Function() signIn) async {
    try {
      final credential = await signIn();
      final user = credential.user;
      if (user == null)
        throw const AuthException('Firebase не повернув профіль.');
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException('Firebase не повернув токен входу.');
      }
      final session = AuthSession(
        email: user.email ?? '',
        uid: user.uid,
        idToken: idToken,
        displayName: user.displayName,
        phoneNumber: user.phoneNumber ?? _phoneController.text.trim(),
      );
      await UserProfileStore.instance.saveSession(session);
      if (mounted) context.go('/home');
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(_authError(error));
    } catch (error) {
      if (mounted) {
        _showMessage(
          error is AuthException
              ? error.message
              : 'Не вдалося увійти. Спробуй ще раз.',
        );
      }
    }
  }

  String _authError(FirebaseAuthException error) => switch (error.code) {
    'invalid-phone-number' => 'Перевір формат номера телефону.',
    'invalid-verification-code' =>
      'Неправильний код. Перевір SMS і спробуй ще раз.',
    'session-expired' => 'Код застарів. Запроси новий SMS.',
    'too-many-requests' => 'Забагато спроб. Спробуй пізніше.',
    'quota-exceeded' => 'Вичерпано ліміт SMS Firebase. Спробуй пізніше.',
    'operation-not-allowed' =>
      'У Firebase Console не ввімкнено вхід за телефоном.',
    'app-not-authorized' =>
      'Додай SHA-1/SHA-256 сертифікати Android у Firebase.',
    _ => 'Помилка Firebase Auth: ${error.message ?? error.code}',
  };

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}
