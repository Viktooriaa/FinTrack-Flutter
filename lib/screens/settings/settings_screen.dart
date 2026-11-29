import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/app_settings_store.dart';
import '../../widgets/page_back_button.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _biometrics = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final store = AppSettingsStore.instance;
    final values = await Future.wait([
      store.readPushNotifications(),
      store.readBiometrics(),
    ]);
    if (!mounted) return;
    setState(() {
      _pushNotifications = values[0] ?? true;
      _biometrics = values[1] ?? false;
    });
  }

  Future<void> _setPush(bool value) async {
    setState(() => _pushNotifications = value);
    await AppSettingsStore.instance.setPushNotifications(value);
  }

  Future<void> _setBiometrics(bool value) async {
    setState(() => _biometrics = value);
    await AppSettingsStore.instance.setBiometrics(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Center(
                      child: Text(
                        'Налаштування',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: PageBackButton(
                        color: AppColors.textPrimary,
                        iconSize: 20,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    const _UnavailableSettingRow(),
                    const Divider(height: 1, thickness: 0.5),
                    _SettingsRow(
                      title: 'Push-сповіщення',
                      value: _pushNotifications,
                      onChanged: _setPush,
                    ),
                    const Divider(height: 1, thickness: 0.5),
                    _SettingsRow(
                      title: 'Face ID / Touch ID',
                      value: _biometrics,
                      onChanged: _setBiometrics,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Темна тема поки недоступна. Попередження про бюджетні ліміти видно у сповіщеннях застосунку.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnavailableSettingRow extends StatelessWidget {
  const _UnavailableSettingRow();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 42,
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Темна тема',
              style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            ),
          ),
          Text(
            'Поки недоступно',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Transform.scale(
            scale: 0.7,
            alignment: Alignment.centerRight,
            child: CupertinoSwitch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
