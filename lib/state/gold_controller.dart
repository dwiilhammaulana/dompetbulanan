import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/gold_models.dart';
import '../repositories/gold_repository.dart';

class GoldController extends ChangeNotifier {
  GoldController(this.repository);

  final GoldRepository repository;
  final Random _random = Random.secure();

  bool _loading = true;
  bool _mutating = false;
  bool _disposed = false;
  String? _error;
  List<GoldPurchase> _purchases = const [];
  double _totalInvested = 0;
  double _totalWeightGrams = 0;

  bool get loading => _loading;
  String? get error => _error;
  List<GoldPurchase> get purchases => _purchases;
  double get totalInvested => _totalInvested;
  double get totalWeightGrams => _totalWeightGrams;
  double get averagePricePerGram =>
      _totalWeightGrams <= 0 ? 0 : _totalInvested / _totalWeightGrams;

  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      _setPurchases(await repository.loadPurchases());
    } catch (error) {
      _error = _friendlyError(error);
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<String?> addPurchase({
    required GoldProductType productType,
    required double weightGrams,
    required double totalPrice,
    required DateTime purchaseDate,
  }) {
    final validation = _validate(weightGrams, totalPrice);
    if (validation != null) return Future.value(validation);
    final purchase = GoldPurchase(
      id: _newId(),
      productType: productType,
      weightGrams: weightGrams,
      totalPrice: totalPrice,
      purchaseDate: _dateOnly(purchaseDate),
    );
    return _optimisticMutate(
      next: [purchase, ..._purchases],
      persist: () => repository.addPurchase(purchase),
    );
  }

  Future<String?> updatePurchase({
    required GoldPurchase purchase,
    required GoldProductType productType,
    required double weightGrams,
    required double totalPrice,
    required DateTime purchaseDate,
  }) {
    final validation = _validate(weightGrams, totalPrice);
    if (validation != null) return Future.value(validation);
    final updated = purchase.copyWith(
      productType: productType,
      weightGrams: weightGrams,
      totalPrice: totalPrice,
      purchaseDate: _dateOnly(purchaseDate),
    );
    return _optimisticMutate(
      next: [
        for (final item in _purchases)
          if (item.id == purchase.id) updated else item,
      ],
      persist: () => repository.updatePurchase(updated),
    );
  }

  Future<String?> deletePurchase(String purchaseId) => _optimisticMutate(
    next: _purchases
        .where((item) => item.id != purchaseId)
        .toList(growable: false),
    persist: () => repository.deletePurchase(purchaseId),
  );

  String? _validate(double weightGrams, double totalPrice) {
    if (!weightGrams.isFinite || weightGrams <= 0) {
      return 'Berat emas harus lebih dari nol.';
    }
    if (!totalPrice.isFinite || totalPrice <= 0) {
      return 'Harga pembelian harus lebih dari nol.';
    }
    return null;
  }

  Future<String?> _optimisticMutate({
    required List<GoldPurchase> next,
    required Future<void> Function() persist,
  }) async {
    if (_mutating) return 'Tunggu proses sebelumnya selesai.';
    final previous = _purchases;
    _mutating = true;
    _setPurchases(next);
    _notify();
    try {
      await persist();
      _error = null;
      return null;
    } catch (error) {
      _setPurchases(previous);
      _notify();
      return _friendlyError(error);
    } finally {
      _mutating = false;
    }
  }

  void _setPurchases(List<GoldPurchase> purchases) {
    final sorted = List<GoldPurchase>.of(purchases)
      ..sort((a, b) {
        final dateResult = b.purchaseDate.compareTo(a.purchaseDate);
        return dateResult != 0 ? dateResult : b.id.compareTo(a.id);
      });
    _purchases = List.unmodifiable(sorted);
    var invested = 0.0;
    var weight = 0.0;
    for (final purchase in _purchases) {
      invested += purchase.totalPrice;
      weight += purchase.weightGrams;
    }
    _totalInvested = invested;
    _totalWeightGrams = weight;
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  String _newId() =>
      'gold-${DateTime.now().microsecondsSinceEpoch}-'
      '${_random.nextInt(0x7fffffff).toRadixString(36)}';

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    final lower = message.toLowerCase();
    if (message.contains('PGRST205') ||
        lower.contains('gold_purchases') && lower.contains('schema cache')) {
      return 'Penyimpanan Tabungan Emas belum diaktifkan di Supabase.';
    }
    if (lower.contains('socketexception') || lower.contains('failed host')) {
      return 'Tidak dapat terhubung ke internet. Data tetap aman di ponsel.';
    }
    return message.replaceFirst('Bad state: ', '');
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
