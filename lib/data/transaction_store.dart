import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'account_store.dart';
import 'api_client.dart';

enum TransactionType { income, expense }

class TransactionRecord {
  const TransactionRecord({
    required this.id,
    required this.title,
    required this.category,
    required this.amountCents,
    required this.type,
    required this.date,
    this.accountId,
    this.accountName,
    this.comment = '',
  });

  final String id;
  final String title;
  final String category;
  final int amountCents;
  final TransactionType type;
  final DateTime date;
  final String? accountId;
  final String? accountName;
  final String comment;

  bool get isIncome => type == TransactionType.income;

  factory TransactionRecord.fromApi(Map<String, dynamic> json) {
    final categoryData = apiMap(json['category']);
    final accountData = apiMap(json['account']);
    final category = (categoryData['name'] ?? 'Інше').toString();
    final comment = (json['comment'] ?? '').toString();
    return TransactionRecord(
      id: (json['id'] ?? '').toString(),
      title: comment.isEmpty ? category : comment,
      category: category,
      amountCents: (apiNumber(json['amount']) * 100).round(),
      type: json['type'] == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      date: DateTime.tryParse(
            (json['transaction_date'] ?? json['date'] ?? '').toString(),
          )?.toLocal() ??
          DateTime.now(),
      accountId: (json['account_id'] ?? accountData['id'])?.toString(),
      accountName: accountData['name']?.toString(),
      comment: comment,
    );
  }
}

class TransactionStore extends ChangeNotifier {
  TransactionStore._();

  static final TransactionStore instance = TransactionStore._();
  final List<TransactionRecord> _transactions = [];
  final Map<String, int> _categoryIds = {};
  String _userId = 'signed-out';
  bool _loaded = false;
  Future<void>? _loading;

  List<TransactionRecord> get transactions => List.unmodifiable(_transactions);

  List<TransactionRecord> get newestFirst {
    final ordered = _transactions.toList()
      ..sort((left, right) {
        final byDate = right.date.compareTo(left.date);
        return byDate != 0 ? byDate : right.id.compareTo(left.id);
      });
    return List.unmodifiable(ordered);
  }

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
    _transactions.clear();
    _categoryIds.clear();
    notifyListeners();
    await load();
  }

  Future<void> _load() async {
    try {
      await ApiClient.instance.initialize();
      if (_userId == 'signed-out' || !ApiClient.instance.isAuthenticated) {
        _transactions.clear();
      } else {
        final responses = await Future.wait([
          ApiClient.instance.dio.get<Object?>(
            'transactions',
            queryParameters: const {'page': 1, 'limit': 100},
          ),
          ApiClient.instance.dio.get<Object?>('categories'),
        ]);
        final categoryRows = apiMapList(responses[1].data);
        _categoryIds.clear();
        for (final category in categoryRows) {
          final id = int.tryParse((category['id'] ?? '').toString());
          final name = (category['name'] ?? '').toString();
          final type = (category['type'] ?? '').toString();
          if (id != null && name.isNotEmpty && type.isNotEmpty) {
            _categoryIds['$type:${name.toLowerCase()}'] = id;
          }
        }
        _transactions
          ..clear()
          ..addAll(apiMapList(responses[0].data).map(TransactionRecord.fromApi));
      }
    } on DioException catch (error) {
      debugPrint('Loading transactions failed: ${apiErrorMessage(error)}');
      _transactions.clear();
    } catch (_) {
      _transactions.clear();
    } finally {
      _loaded = true;
      _loading = null;
      notifyListeners();
    }
  }

  int sumBetween(
    DateTime start,
    DateTime end, {
    required TransactionType type,
  }) {
    return _transactions
        .where(
          (item) =>
              item.type == type &&
              !item.date.isBefore(start) &&
              item.date.isBefore(end),
        )
        .fold(0, (sum, item) => sum + item.amountCents);
  }

  Future<void> add(TransactionRecord transaction) async {
    if (!_loaded) await load();
    final accountId = int.tryParse(transaction.accountId ?? '');
    if (accountId == null) {
      throw StateError('Створи або вибери рахунок перед додаванням операції.');
    }
    final categoryId = await _resolveCategoryId(
      transaction.category,
      transaction.isIncome ? 'income' : 'expense',
    );
    final response = await ApiClient.instance.dio.post<Object?>(
      'transactions',
      data: {
        'account_id': accountId,
        if (categoryId != null) 'category_id': categoryId,
        'amount': transaction.amountCents / 100,
        'type': transaction.isIncome ? 'income' : 'expense',
        'transaction_date': transaction.date.toIso8601String(),
        if (transaction.comment.isNotEmpty) 'comment': transaction.comment,
      },
    );
    final created = apiMap(response.data);
    if (created.isNotEmpty) {
      _transactions.insert(0, TransactionRecord.fromApi(created));
    } else {
      _loaded = false;
    }
    notifyListeners();
    await AccountStore.instance.refresh();
  }

  Future<int?> _resolveCategoryId(String name, String type) async {
    final key = '$type:${name.toLowerCase()}';
    final knownId = _categoryIds[key];
    if (knownId != null) return knownId;
    final response = await ApiClient.instance.dio.post<Object?>(
      'categories',
      data: {'name': name, 'type': type},
    );
    final id = int.tryParse((apiMap(response.data)['id'] ?? '').toString());
    if (id != null) _categoryIds[key] = id;
    return id;
  }
}

String formatMoneyCents(
  int cents, {
  String groupSeparator = ',',
  String decimalSeparator = '.',
  bool showDecimals = true,
}) {
  final absoluteCents = cents.abs();
  final digits = (absoluteCents ~/ 100).toString();
  final whole = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      whole.write(groupSeparator);
    }
    whole.write(digits[index]);
  }
  final sign = cents < 0 ? '−' : '';
  if (!showDecimals) return '$sign$whole';
  final decimal = (absoluteCents % 100).toString().padLeft(2, '0');
  return '$sign$whole$decimalSeparator$decimal';
}

String? transactionIconAsset(TransactionRecord transaction) {
  final value = transaction.category.toLowerCase();
  if (transaction.isIncome) {
    return transaction.title.toLowerCase().contains('зарплат')
        ? 'assets/icons/zarplata.svg'
        : 'assets/icons/income.svg';
  }
  if (value.contains('продукт')) return 'assets/icons/products.svg';
  if (value.contains('каф') ||
      value.contains('ресторан') ||
      value.contains('їж')) {
    return 'assets/icons/restaurant.svg';
  }
  if (value.contains('транспорт')) return 'assets/icons/transport.svg';
  if (value.contains('покуп')) return 'assets/icons/shopping.svg';
  if (value.contains('здоров') || value.contains('аптек')) {
    return 'assets/icons/pharmacy.svg';
  }
  if (value.contains('розваг')) return 'assets/icons/entertainment.svg';
  return null;
}

IconData transactionIcon(TransactionRecord transaction) {
  if (transaction.isIncome) return Icons.savings_rounded;
  final value = transaction.category.toLowerCase();
  if (value.contains('транспорт')) return Icons.directions_car_filled_rounded;
  if (value.contains('здоров') || value.contains('аптек')) {
    return Icons.medication_outlined;
  }
  if (value.contains('каф') || value.contains('ресторан')) {
    return Icons.coffee_rounded;
  }
  if (value.contains('покуп')) return Icons.shopping_bag_outlined;
  if (value.contains('розваг')) return Icons.movie_outlined;
  return Icons.shopping_cart_outlined;
}

Color transactionTint(TransactionRecord transaction) {
  if (transaction.isIncome) return const Color(0xFFD5F8E8);
  final value = transaction.category.toLowerCase();
  if (value.contains('транспорт')) return const Color(0xFFE5F0FF);
  if (value.contains('розваг')) return const Color(0xFFF2E9FF);
  if (value.contains('продукт')) return const Color(0xFFFFF3C4);
  return const Color(0xFFFFF0F2);
}

String transactionDateLabel(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final localDate = DateTime(date.year, date.month, date.day);
  final todayDate = DateTime(today.year, today.month, today.day);
  final difference = todayDate.difference(localDate).inDays;
  final month = _ukrainianMonths[date.month - 1];
  final formattedDate = date.year == today.year
      ? '${date.day} $month'
      : '${date.day} $month ${date.year}';
  if (difference == 0) return 'Сьогодні, $formattedDate';
  if (difference == 1) return 'Вчора, $formattedDate';
  return formattedDate;
}

String transactionTimeLabel(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

const _ukrainianMonths = [
  'Січня',
  'Лютого',
  'Березня',
  'Квітня',
  'Травня',
  'Червня',
  'Липня',
  'Серпня',
  'Вересня',
  'Жовтня',
  'Листопада',
  'Грудня',
];
