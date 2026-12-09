import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

class AccountRecord {
  const AccountRecord({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.balanceCents,
  });

  final String id;
  final String name;
  final String subtitle;
  final int balanceCents;

  factory AccountRecord.fromApi(Map<String, dynamic> json) => AccountRecord(
    id: (json['id'] ?? json['account_id'] ?? '').toString(),
    name: (json['name'] ?? 'Рахунок').toString(),
    subtitle: (json['description'] ?? json['type'] ?? 'Картка').toString(),
    balanceCents: (apiNumber(json['balance']) * 100).round(),
  );
}

class AccountStore extends ChangeNotifier {
  AccountStore._();

  static final AccountStore instance = AccountStore._();
  final List<AccountRecord> _accounts = [];
  String _userId = 'signed-out';
  bool _loaded = false;
  Future<void>? _loading;

  List<AccountRecord> get accounts => List.unmodifiable(_accounts);
  int get totalBalanceCents =>
      _accounts.fold<int>(0, (total, account) => total + account.balanceCents);

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> refresh() async {
    _loaded = false;
    _loading = null;
    await load();
  }

  Future<void> useUser(String userId) async {
    final nextUserId = userId.trim().isEmpty ? 'signed-out' : userId.trim();
    if (_userId == nextUserId) {
      if (!_loaded) await load();
      return;
    }
    _userId = nextUserId;
    _loaded = false;
    _loading = null;
    _accounts.clear();
    notifyListeners();
    await load();
  }

  Future<void> _load() async {
    try {
      await ApiClient.instance.initialize();
      if (_userId == 'signed-out' || !ApiClient.instance.isAuthenticated) {
        _accounts.clear();
      } else {
        final response = await ApiClient.instance.dio.get<Object?>('accounts');
        _accounts
          ..clear()
          ..addAll(apiMapList(response.data).map(AccountRecord.fromApi));
      }
    } on DioException catch (error) {
      debugPrint('GET /accounts failed: ${apiErrorMessage(error)}');
      _accounts.clear();
    } finally {
      _loaded = true;
      _loading = null;
      notifyListeners();
    }
  }

  Future<void> add(AccountRecord account) async {
    await ApiClient.instance.initialize();
    final type = account.subtitle.toLowerCase().contains('готів')
        ? 'cash'
        : 'card';
    final response = await ApiClient.instance.dio.post<Object?>(
      'accounts',
      data: {
        'name': account.name,
        'balance': account.balanceCents / 100,
        'currency': 'UAH',
        'type': type,
        'description': account.subtitle,
      },
    );
    final created = apiMap(response.data);
    if (created['id'] != null) {
      _accounts.add(AccountRecord.fromApi(created));
      _loaded = true;
      notifyListeners();
    } else {
      await refresh();
    }
  }

  Future<void> update(AccountRecord account) async {
    await ApiClient.instance.dio.patch<Object?>(
      'accounts/${account.id}',
      data: {
        'name': account.name,
        'description': account.subtitle,
      },
    );
    await refresh();
  }

  Future<void> remove(String id) async {
    await ApiClient.instance.dio.delete<void>('accounts/$id');
    _accounts.removeWhere((account) => account.id == id);
    notifyListeners();
  }
}
