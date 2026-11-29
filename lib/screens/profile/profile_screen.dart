import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../data/user_profile_store.dart';
import '../../widgets/page_back_button.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance;
    return AnimatedBuilder(
      animation: profile,
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 34,
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: const PageBackButton(fallbackRoute: '/more'),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 82,
                      height: 82,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        profile.initial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 29,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      profile.displayName.isEmpty
                          ? 'Профіль FinTrack'
                          : profile.displayName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Особистий профіль',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          _ProfileInfoRow(
                            title: 'Електронна пошта',
                            value: profile.email.isEmpty
                                ? 'Не вказано'
                                : profile.email,
                          ),
                          const Divider(height: 1, thickness: 0.5),
                          _ProfileInfoRow(
                            title: 'Телефон',
                            value: profile.phoneNumber.isEmpty
                                ? 'Не вказано'
                                : profile.phoneNumber,
                            onTap: () => _editPhone(context, profile),
                            trailing: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: AppColors.inactive,
                            ),
                          ),
                          const Divider(height: 1, thickness: 0.5),
                          const _ProfileInfoRow(
                            title: 'Валюта за замовчуванням',
                            value: 'UAH (₴)',
                            valueColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: TextButton(
                        onPressed: () async {
                          try {
                            await FirebaseAuth.instance.signOut();
                          } catch (_) {
                            // Still clear the local session so the user can leave.
                          }
                          await UserProfileStore.instance.clear();
                          if (context.mounted) context.go('/login');
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xFFFFF0F2),
                          foregroundColor: AppColors.expense,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Вийти з акаунту'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editPhone(
    BuildContext context,
    UserProfileStore profile,
  ) async {
    final phone = await showDialog<String>(
      context: context,
      builder: (_) => _PhoneNumberDialog(initialValue: profile.phoneNumber),
    );
    if (phone != null) await profile.setPhoneNumber(phone);
  }
}

class _PhoneNumberDialog extends StatefulWidget {
  const _PhoneNumberDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_PhoneNumberDialog> createState() => _PhoneNumberDialogState();
}

class _PhoneNumberDialogState extends State<_PhoneNumberDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Номер телефону'),
    content: TextField(
      controller: _controller,
      keyboardType: TextInputType.phone,
      decoration: const InputDecoration(
        hintText: '+380…',
        helperText: 'Залиш поле порожнім, щоб прибрати номер.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Скасувати'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Зберегти'),
      ),
    ],
  );
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.title,
    required this.value,
    this.valueColor = AppColors.textPrimary,
    this.onTap,
    this.trailing,
  });

  final String title;
  final String value;
  final Color valueColor;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
          ],
        ),
      ),
    );
  }
}
