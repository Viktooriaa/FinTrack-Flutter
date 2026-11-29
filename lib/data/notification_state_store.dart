import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'budget_store.dart';
import 'goal_store.dart';
import 'transaction_store.dart';

/// Tracks whether the current in-app notices have been viewed.
class NotificationStateStore extends ChangeNotifier {
  NotificationStateStore._() {
    TransactionStore.instance.addListener(_refresh);
    BudgetStore.instance.addListener(_refresh);
    GoalStore.instance.addListener(_refresh);
  }

  static final NotificationStateStore instance = NotificationStateStore._();
  static const _storageKeyPrefix = 'fintrack.notifications.lastSeen.v1';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String _userId = 'signed-out';
  String _lastSeenSignature = '';

  String get _storageKey => '$_storageKeyPrefix.$_userId';
  bool get hasUnread =>
      _currentSignature.isNotEmpty && _currentSignature != _lastSeenSignature;

  Future<void> useUser(String userId) async {
    final nextUser = userId.trim().isEmpty ? 'signed-out' : userId.trim();
    if (_userId == nextUser) return;
    _userId = nextUser;
    try {
      _lastSeenSignature = await _storage.read(key: _storageKey) ?? '';
    } catch (_) {
      _lastSeenSignature = '';
    }
    notifyListeners();
  }

  Future<void> markViewed() async {
    _lastSeenSignature = _currentSignature;
    notifyListeners();
    try {
      await _storage.write(key: _storageKey, value: _lastSeenSignature);
    } catch (_) {
      // The current session still treats these notices as read.
    }
  }

  void _refresh() => notifyListeners();

  String get _currentSignature {
    final parts = <String>[];
    final transactions = TransactionStore.instance.newestFirst;
    parts.addAll(transactions.take(20).map((item) => 't:${item.id}'));

    for (final goal in GoalStore.instance.goals.where(
      (item) => item.isComplete,
    )) {
      parts.add('g:${goal.id}');
    }

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final nextMonth = DateTime(now.year, now.month + 1);
    for (final budget in BudgetStore.instance.budgets) {
      if (budget.limitCents <= 0) continue;
      final spent = transactions
          .where(
            (item) =>
                !item.isIncome &&
                item.category.toLowerCase() == budget.category.toLowerCase() &&
                !item.date.isBefore(monthStart) &&
                item.date.isBefore(nextMonth),
          )
          .fold<int>(0, (sum, item) => sum + item.amountCents);
      if (spent / budget.limitCents >= .8) {
        parts.add(
          'b:${budget.category.toLowerCase()}:${spent > budget.limitCents}',
        );
      }
    }

    parts.sort();
    return parts.join('|');
  }
}
