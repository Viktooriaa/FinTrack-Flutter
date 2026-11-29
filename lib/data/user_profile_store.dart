import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'account_store.dart';
import 'auth_service.dart';
import 'budget_store.dart';
import 'goal_store.dart';
import 'notification_state_store.dart';
import 'transaction_store.dart';

class UserProfileStore extends ChangeNotifier {
  UserProfileStore._();

  static final UserProfileStore instance = UserProfileStore._();

  static const _nameKey = 'profile.displayName';
  static const _emailKey = 'profile.email';
  static const _phoneKey = 'profile.phoneNumber';
  static const _uidKey = 'profile.uid';
  static const _signedOutOwner = 'signed-out';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String _displayName = '';
  String _email = '';
  String _phoneNumber = '';
  String _uid = '';
  Future<void>? _loading;

  String get displayName => _displayName;
  String get email => _email;
  String get phoneNumber => _phoneNumber;
  String get uid => _uid;

  String get firstName {
    final name = _displayName.trim();
    return name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
  }

  String get initial =>
      firstName.isEmpty ? 'F' : firstName.substring(0, 1).toUpperCase();

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final values = await Future.wait([
        _storage.read(key: _nameKey),
        _storage.read(key: _emailKey),
        _storage.read(key: _phoneKey),
        _storage.read(key: _uidKey),
      ]);
      _displayName = values[0] ?? '';
      _email = values[1] ?? '';
      _phoneNumber = values[2] ?? '';
      _uid = values[3] ?? '';
    } catch (_) {
      // The app can still use the in-memory profile if secure storage is unavailable.
    }
    await _selectDataOwner(_uid.isEmpty ? _signedOutOwner : _uid);
    notifyListeners();
  }

  Future<void> saveSession(AuthSession session) async {
    await load();
    final email = session.email?.trim() ?? '';
    final phoneNumber = session.phoneNumber?.trim() ?? '';
    final uid = session.uid.trim();
    final accountChanged = _uid != uid;
    final providedName = session.displayName?.trim() ?? '';
    final name = providedName.isNotEmpty
        ? providedName
        : accountChanged || _displayName.isEmpty
        ? _fallbackName(email)
        : _displayName;

    _displayName = name;
    _email = email;
    if (accountChanged) _phoneNumber = '';
    if (phoneNumber.isNotEmpty) _phoneNumber = phoneNumber;
    _uid = uid;
    notifyListeners();

    try {
      await Future.wait([
        _storage.write(key: _nameKey, value: name),
        _storage.write(key: _emailKey, value: email),
        _storage.write(key: _phoneKey, value: _phoneNumber),
        _storage.write(key: _uidKey, value: uid),
      ]);
    } catch (_) {
      // Keep the profile available for this app session even if persistence fails.
    }
    if (accountChanged) await _selectDataOwner(uid);
  }

  Future<void> clear() async {
    _displayName = '';
    _email = '';
    _phoneNumber = '';
    _uid = '';
    notifyListeners();
    try {
      await Future.wait([
        _storage.delete(key: _nameKey),
        _storage.delete(key: _emailKey),
        _storage.delete(key: _phoneKey),
        _storage.delete(key: _uidKey),
      ]);
    } catch (_) {
      // The next successful sign-in replaces the in-memory profile.
    }
    await _selectDataOwner(_signedOutOwner);
  }

  Future<void> setPhoneNumber(String phoneNumber) async {
    await load();
    _phoneNumber = phoneNumber.trim();
    notifyListeners();
    try {
      await _storage.write(key: _phoneKey, value: _phoneNumber);
    } catch (_) {
      // Keep the updated number for this app session if secure storage is unavailable.
    }
  }

  Future<void> _selectDataOwner(String owner) async {
    await Future.wait<void>([
      TransactionStore.instance.useUser(owner),
      AccountStore.instance.useUser(owner),
      BudgetStore.instance.useUser(owner),
      GoalStore.instance.useUser(owner),
      NotificationStateStore.instance.useUser(owner),
    ]);
  }

  String _fallbackName(String email) {
    final localPart = email.split('@').first.trim();
    if (localPart.isEmpty) return 'Користувач';
    return localPart
        .replaceAll(RegExp(r'[._-]+'), ' ')
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}
