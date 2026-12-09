import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

class CategoryBudget {
  const CategoryBudget({required this.category, required this.limitCents});

  final String category;
  final int limitCents;

  factory CategoryBudget.fromApi(Map<String, dynamic> json) {
    final categoryData = apiMap(json['category']);
    return CategoryBudget(
      category: (categoryData['name'] ?? json['category_name'] ?? json['name'] ?? 'Інше').toString(),
      limitCents: (apiNumber(
        json['limit_amount'] ?? json['limit'] ?? json['amount'],
      ) * 100).round(),
    );
  }
}

class BudgetStore extends ChangeNotifier {
  BudgetStore._();

  static final BudgetStore instance = BudgetStore._();
  final List<CategoryBudget> _budgets = [];
  final Map<String, int> _categoryIds = {};
  String _userId = 'signed-out';
  bool _loaded = false;
  Future<void>? _loading;
  int? _budgetId;

  List<CategoryBudget> get budgets => List.unmodifiable(_budgets);
  int get totalLimitCents =>
      _budgets.fold(0, (total, budget) => total + budget.limitCents);

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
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
    _budgetId = null;
    _budgets.clear();
    _categoryIds.clear();
    notifyListeners();
    await load();
  }

  Future<void> _load() async {
    try {
      await ApiClient.instance.initialize();
      if (_userId == 'signed-out' || !ApiClient.instance.isAuthenticated) {
        _budgets.clear();
        _budgetId = null;
      } else {
        final results = await Future.wait([
          ApiClient.instance.dio.get<Object?>('budgets/current'),
          ApiClient.instance.dio.get<Object?>('categories', queryParameters: const {'type': 'expense'}),
        ]);
        _readBudget(results.first.data);
        _categoryIds.clear();
        for (final category in apiMapList(results.last.data)) {
          final id = int.tryParse((category['id'] ?? '').toString());
          final name = (category['name'] ?? '').toString();
          if (id != null && name.isNotEmpty) {
            _categoryIds[name.toLowerCase()] = id;
          }
        }
      }
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        _budgets.clear();
        _budgetId = null;
      } else {
        debugPrint('Loading budgets failed: ${apiErrorMessage(error)}');
        _budgets.clear();
      }
    } catch (_) {
      _budgets.clear();
      _budgetId = null;
    } finally {
      _loaded = true;
      _loading = null;
      notifyListeners();
    }
  }

  void _readBudget(Object? value) {
    final map = apiMap(value);
    if (map.isEmpty) {
      _budgets.clear();
      _budgetId = null;
      return;
    }
    final list = apiMapList(value);
    final budget = list.isNotEmpty ? list.first : map;
    _budgetId = int.tryParse((budget['id'] ?? '').toString());
    final categoryRows = apiMapList(
      budget['categories'] ?? budget['category_limits'] ?? budget['limits'],
    );
    _budgets
      ..clear()
      ..addAll(categoryRows.map(CategoryBudget.fromApi));
  }

  Future<void> upsert(CategoryBudget budget) async {
    if (!_loaded) await load();
    final index = _budgets.indexWhere(
      (item) => item.category.toLowerCase() == budget.category.toLowerCase(),
    );
    if (index == -1) {
      _budgets.add(budget);
    } else {
      _budgets[index] = budget;
    }
    _budgets.sort((left, right) => left.category.compareTo(right.category));
    await _save();
  }

  Future<void> remove(String category) async {
    if (!_loaded) await load();
    _budgets.removeWhere(
      (item) => item.category.toLowerCase() == category.toLowerCase(),
    );
    await _save();
  }

  Future<void> _save() async {
    if (_budgets.isEmpty) {
      final id = _budgetId;
      if (id != null) {
        await ApiClient.instance.dio.delete<void>('budgets/$id');
      }
      _budgetId = null;
      notifyListeners();
      return;
    }

    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    final end = DateTime(now.year, now.month + 1).subtract(const Duration(days: 1));
    final limits = <Map<String, Object>>[];
    for (final item in _budgets) {
      final categoryId = await _resolveCategoryId(item.category);
      if (categoryId == null) {
        throw StateError('Не знайдено категорію «${item.category}» на сервері.');
      }
      limits.add({
        'category_id': categoryId,
        'limit_amount': item.limitCents / 100,
      });
    }
    final payload = {
      'name': 'Бюджет на ${_monthName(now.month)} ${now.year}',
      'total_limit': totalLimitCents / 100,
      'start_date': _dateOnly(start),
      'end_date': _dateOnly(end),
      'categories': limits,
    };
    final id = _budgetId;
    final response = id == null
        ? await ApiClient.instance.dio.post<Object?>('budgets', data: payload)
        : await ApiClient.instance.dio.patch<Object?>(
            'budgets/$id',
            data: payload,
          );
    final returned = apiMap(response.data);
    _budgetId ??= int.tryParse((returned['id'] ?? '').toString());
    _loaded = true;
    notifyListeners();
    if (_budgetId == null) {
      _loaded = false;
      _loading = null;
      await load();
    }
  }

  Future<int?> _resolveCategoryId(String name) async {
    final key = name.toLowerCase();
    if (_categoryIds[key] != null) return _categoryIds[key];
    final response = await ApiClient.instance.dio.get<Object?>(
      'categories',
      queryParameters: {'type': 'expense', 'search': name},
    );
    final match = apiMapList(response.data).where(
      (category) => (category['name'] ?? '').toString().toLowerCase() == key,
    );
    if (match.isNotEmpty) {
      final id = int.tryParse((match.first['id'] ?? '').toString());
      if (id != null) _categoryIds[key] = id;
      return id;
    }
    return null;
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _monthName(int month) => const [
    'січень', 'лютий', 'березень', 'квітень', 'травень', 'червень',
    'липень', 'серпень', 'вересень', 'жовтень', 'листопад', 'грудень',
  ][month - 1];
}
