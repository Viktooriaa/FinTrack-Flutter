import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/apple_auth_service.dart';
import '../../data/auth_service.dart';
import '../../data/google_auth_service.dart';
import '../../data/user_profile_store.dart';
import '../../widgets/primary_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _sendingReset = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  SizedBox(
                    height: 40,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Назад до вступу',
                        onPressed: () => context.go('/onboarding'),
                        icon: const Icon(Icons.arrow_back_rounded),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),

                  // =========================
                  // LOGO
                  // =========================
                  Image.asset(
                    'assets/icons/logo_fintrack.png',
                    width: 68,
                    height: 68,
                  ),

                  const SizedBox(height: 22),

                  // =========================
                  // TITLE
                  // =========================
                  Text(
                    'Вітаємо в FinTrack!',
                    style: AppTextStyles.h3.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 18),

                  Text(
                    'Увійдіть у свій акаунт',
                    style: AppTextStyles.bodySmall.copyWith(fontSize: 14.6),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 32),

                  // =========================
                  // EMAIL
                  // =========================
                  _buildTextField(
                    controller: _emailController,
                    hintText: 'Електронна пошта',
                    keyboardType: TextInputType.emailAddress,
                    validator: _validateEmail,
                  ),

                  const SizedBox(height: 16),

                  // =========================
                  // PASSWORD
                  // =========================
                  _buildTextField(
                    controller: _passwordController,
                    hintText: 'Пароль',
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    validator: (value) =>
                        (value ?? '').isEmpty ? 'Введи пароль' : null,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.inactive,
                      ),
                    ),
                  ),

                  // =========================
                  // FORGOT PASSWORD
                  // =========================
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _sendingReset ? null : _sendPasswordReset,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Забули пароль?',
                        style: AppTextStyles.labelSmall.copyWith(
                          fontSize: 14,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  // LOGIN
                  PrimaryButton(
                    text: _submitting ? 'Входимо…' : 'Увійти',
                    onPressed: _submitting ? null : _submit,
                  ),

                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => context.push('/phone-login'),
                    icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                    label: const Text('Увійти за номером телефону'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // OR
                  Row(
                    children: [
                      Expanded(
                        child: Divider(color: AppColors.border, thickness: 1),
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'або',
                          style: AppTextStyles.bodySmall.copyWith(fontSize: 14),
                        ),
                      ),

                      Expanded(
                        child: Divider(color: AppColors.border, thickness: 1),
                      ),
                    ],
                  ),

                  // Відступ до Apple / Google
                  const SizedBox(height: 32),

                  // =========================
                  // APPLE
                  // =========================
                  _buildSocialButton(
                    iconPath: 'assets/icons/Apple.svg',
                    text: 'Продовжити з Apple',
                    onPressed: _submitting ? null : _signInWithApple,
                  ),

                  const SizedBox(height: 8),

                  // =========================
                  // GOOGLE
                  // =========================
                  _buildSocialButton(
                    iconPath: 'assets/icons/Google.svg',
                    text: 'Продовжити з Google',
                    onPressed: _submitting ? null : _signInWithGoogle,
                  ),

                  const SizedBox(height: 14),

                  // =========================
                  // SIGN UP
                  // =========================
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Немає акаунту? ',
                        style: AppTextStyles.bodySmall.copyWith(fontSize: 15),
                      ),
                      GestureDetector(
                        onTap: () {
                          context.go('/sign-up');
                        },
                        child: Text(
                          'Зареєструватися',
                          style: AppTextStyles.labelSmall.copyWith(
                            fontSize: 15,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _validateEmail(String? value) {
    final input = (value ?? '').trim();
    if (input.isEmpty) return 'Введи електронну пошту';
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(input)
        ? null
        : 'Перевір формат електронної пошти';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!AuthService.isConfigured) {
      _showMessage(
        'Firebase не налаштований. Перевірте конфігурацію FlutterFire та Email/Password у Firebase Console.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final session = await AuthService.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      await _continueWithSession(session);
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim();
    if (_validateEmail(email) != null) {
      _showMessage('Спочатку введи коректну електронну пошту.');
      return;
    }
    if (!AuthService.isConfigured) {
      _showMessage(
        'Firebase не налаштований. Перевірте конфігурацію FlutterFire та Email/Password у Firebase Console.',
      );
      return;
    }
    setState(() => _sendingReset = true);
    try {
      await AuthService.sendPasswordReset(email);
      if (mounted) {
        _showMessage('Надіслали лист для відновлення пароля на $email.');
      }
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _sendingReset = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_submitting) return;
    if (!AuthService.isConfigured) {
      _showMessage(
        'Firebase не налаштований. Перевірте конфігурацію FlutterFire та ввімкніть Google-вхід у Firebase Console.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final googleIdToken = await GoogleAuthService.authenticate();
      if (googleIdToken == null) return;

      final session = await AuthService.signInWithGoogleIdToken(googleIdToken);
      await _continueWithSession(session);
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _signInWithApple() async {
    if (_submitting) return;
    if (!AuthService.isConfigured) {
      _showMessage(
        'Firebase не налаштований. Перевірте конфігурацію FlutterFire та ввімкніть відповідний спосіб входу у Firebase Console.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final appleCredential = await AppleAuthService.authenticate();
      if (appleCredential == null) return;

      final session = await AuthService.signInWithAppleIdToken(
        appleIdToken: appleCredential.idToken,
        rawNonce: appleCredential.rawNonce,
        firstName: appleCredential.firstName,
        lastName: appleCredential.lastName,
      );
      await _continueWithSession(session);
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _continueWithSession(AuthSession session) async {
    await UserProfileStore.instance.saveSession(session);
    if (!mounted) return;
    final isVerified = await AuthService.isEmailVerified(session);
    if (!mounted) return;
    if (!isVerified) {
      context.go('/verify-email', extra: session);
      return;
    }
    context.go('/home');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // =========================
  // TEXT FIELD
  // =========================

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    bool obscureText = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    String? Function(String?)? validator,
    Widget? suffixIcon,
  }) {
    return SizedBox(
      width: double.infinity,
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        validator: validator,
        style: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: AppColors.textPrimary,
          ),
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: AppColors.background,
          errorStyle: const TextStyle(fontSize: 10, height: 1),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1),
          ),
        ),
      ),
    );
  }

  // =========================
  // SOCIAL BUTTON
  // =========================

  Widget _buildSocialButton({
    required String iconPath,
    required String text,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(iconPath, width: 18, height: 18),

            const SizedBox(width: 10),

            Text(
              text,
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
