import '../models/gold_models.dart';

abstract class GoldRepository {
  Future<List<GoldPurchase>> loadPurchases();

  Future<void> addPurchase(GoldPurchase purchase);

  Future<void> updatePurchase(GoldPurchase purchase);

  Future<void> deletePurchase(String purchaseId);
}
