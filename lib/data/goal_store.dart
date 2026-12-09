import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.emoji,
    required this.targetCents,
    this.savedCents = 0,
  });

  final String id;
  final String name;
  final String emoji;
  final int targetCents;
  final int savedCents;

  int get remainingCents =>
      (targetCents - savedCents).clamp(0, targetCents).toInt();
  int get progressPercent => targetCents == 0
      ? 0
      : (savedCents * 100 / targetCents).round().clamp(0, 100).toInt();
  bool get isComplete => savedCents >= targetCents;

  factory SavingsGoal.fromApi(Map<String, dynamic> json) => SavingsGoal(
    id: (json['id'] ?? '').toString(),
    name: (json['title'] ?? json['name'] ?? 'Ціль').toString(),
    emoji: (json['icon'] ?? json['emoji'] ?? '🎯').toString(),
    targetCents: (apiNumber(json['target_amount'] ?? json['target']) * 100)
        .round(),
    savedCents: (apiNumber(
      json['current_amount'] ?? json['saved_amount'] ?? json['saved'],
    ) * 100).round(),
  );
}

class GoalStore extends ChangeNotifier {
  GoalStore._();

  static final GoalStore instance = GoalStore._();
  final List<SavingsGoal> _goals = [];
  String _userId = 'signed-out';
  bool _loaded = false;
  Future<void>? _loading;

  List<SavingsGoal> get goals => List.unmodifiable(_goals);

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
    _goals.clear();
    notifyListeners();
    await load();
  }

  Future<void> _load() async {
    try {
      await ApiClient.instance.initialize();
      if (_userId == 'signed-out' || !ApiClient.instance.isAuthenticated) {
        _goals.clear();
      } else {
        final response = await ApiClient.instance.dio.get<Object?>('goals');
        _goals
          ..clear()
          ..addAll(apiMapList(response.data).map(SavingsGoal.fromApi));
      }
    } on DioException catch (error) {
      debugPrint('Loading goals failed: ${apiErrorMessage(error)}');
      _goals.clear();
    } finally {
      _loaded = true;
      _loading = null;
      notifyListeners();
    }
  }

  Future<void> add(SavingsGoal goal) async {
    final response = await ApiClient.instance.dio.post<Object?>(
      'goals',
      data: {
        'title': goal.name,
        'target_amount': goal.targetCents / 100,
        'current_amount': goal.savedCents / 100,
        'icon': goal.emoji,
      },
    );
    final created = apiMap(response.data);
    if (created['id'] != null) {
      _goals.insert(0, SavingsGoal.fromApi(created));
      _loaded = true;
      notifyListeners();
    } else {
      await refresh();
    }
  }

  Future<void> contribute(String id, int amountCents) async {
    if (amountCents <= 0) return;
    await ApiClient.instance.dio.post<Object?>(
      'goals/$id/contributions',
      data: {'amount': amountCents / 100},
    );
    await refresh();
  }

  Future<void> remove(String id) async {
    await ApiClient.instance.dio.delete<void>('goals/$id');
    _goals.removeWhere((goal) => goal.id == id);
    notifyListeners();
  }
}
