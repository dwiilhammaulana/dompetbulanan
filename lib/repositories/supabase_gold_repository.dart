import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gold_models.dart';
import 'gold_repository.dart';

class SupabaseGoldRepository implements GoldRepository {
  SupabaseGoldRepository(this.client);

  static const _columns =
      'id,product_type,weight_grams,total_price,purchase_date';
  static const _pageSize = 1000;

  final SupabaseClient client;

  String get _userId {
    final id = client.auth.currentUser?.id;
    if (id == null) throw StateError('Silakan masuk terlebih dahulu.');
    return id;
  }

  @override
  Future<List<GoldPurchase>> loadPurchases() async {
    final purchases = <GoldPurchase>[];
    var from = 0;
    while (true) {
      final rows = await client
          .from('gold_purchases')
          .select(_columns)
          .eq('user_id', _userId)
          .order('purchase_date', ascending: false)
          .order('created_at', ascending: false)
          .range(from, from + _pageSize - 1);
      purchases.addAll(rows.map(GoldPurchase.fromMap));
      if (rows.length < _pageSize) break;
      from += _pageSize;
    }
    return List.unmodifiable(purchases);
  }

  @override
  Future<void> addPurchase(GoldPurchase purchase) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await client.from('gold_purchases').upsert({
      ..._purchaseMap(purchase),
      'user_id': _userId,
      'created_at': now,
      'updated_at': now,
    }, onConflict: 'id');
  }

  @override
  Future<void> updatePurchase(GoldPurchase purchase) async {
    await client
        .from('gold_purchases')
        .update({
          ..._purchaseMap(purchase)..remove('id'),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', purchase.id)
        .eq('user_id', _userId);
  }

  @override
  Future<void> deletePurchase(String purchaseId) async {
    await client
        .from('gold_purchases')
        .delete()
        .eq('id', purchaseId)
        .eq('user_id', _userId);
  }

  Map<String, dynamic> _purchaseMap(GoldPurchase purchase) => {
    'id': purchase.id,
    'product_type': purchase.productType.databaseValue,
    'weight_grams': purchase.weightGrams,
    'total_price': purchase.totalPrice,
    'purchase_date': _dateString(purchase.purchaseDate),
  };

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
