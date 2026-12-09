import 'package:dompet_bulanan/models/gold_models.dart';
import 'package:dompet_bulanan/repositories/gold_repository.dart';
import 'package:dompet_bulanan/state/gold_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('menghitung total modal, gram, dan rata-rata harga per gram', () async {
    final repository = _MemoryGoldRepository([
      _purchase('antam', GoldProductType.antam, 2, 2400000),
      _purchase('jewelry', GoldProductType.jewelry, 3, 3000000),
    ]);
    final controller = GoldController(repository);

    await controller.load();

    expect(controller.totalInvested, 5400000);
    expect(controller.totalWeightGrams, 5);
    expect(controller.averagePricePerGram, 1080000);
    expect(controller.purchases.first.id, 'jewelry');
  });

  test('harga per gram dihitung untuk setiap pembelian fisik', () {
    final purchase = _purchase('antam', GoldProductType.antam, 2, 2500000);

    expect(purchase.pricePerGram, 1250000);
  });

  test('pembelian dapat ditambah, diedit, lalu dihapus', () async {
    final repository = _MemoryGoldRepository();
    final controller = GoldController(repository);
    await controller.load();

    expect(
      await controller.addPurchase(
        productType: GoldProductType.antam,
        weightGrams: 2,
        totalPrice: 2600000,
        purchaseDate: DateTime(2026, 12, 8),
      ),
      isNull,
    );
    final purchase = controller.purchases.single;
    expect(controller.totalInvested, 2600000);
    expect(repository.purchases, hasLength(1));

    expect(
      await controller.updatePurchase(
        purchase: purchase,
        productType: GoldProductType.jewelry,
        weightGrams: 2.5,
        totalPrice: 3000000,
        purchaseDate: DateTime(2026, 12, 9),
      ),
      isNull,
    );
    expect(controller.purchases.single.productType, GoldProductType.jewelry);
    expect(controller.totalWeightGrams, 2.5);

    expect(await controller.deletePurchase(purchase.id), isNull);
    expect(controller.purchases, isEmpty);
    expect(controller.totalInvested, 0);
  });

  test('berat dan harga nol ditolak', () async {
    final controller = GoldController(_MemoryGoldRepository());
    await controller.load();

    expect(
      await controller.addPurchase(
        productType: GoldProductType.antam,
        weightGrams: 0,
        totalPrice: 1000000,
        purchaseDate: DateTime(2026, 12, 9),
      ),
      contains('Berat emas'),
    );
    expect(controller.purchases, isEmpty);
  });
}

GoldPurchase _purchase(
  String id,
  GoldProductType type,
  double grams,
  double price,
) => GoldPurchase(
  id: id,
  productType: type,
  weightGrams: grams,
  totalPrice: price,
  purchaseDate: id == 'jewelry' ? DateTime(2026, 12, 9) : DateTime(2026, 12, 8),
);

class _MemoryGoldRepository implements GoldRepository {
  _MemoryGoldRepository([List<GoldPurchase> purchases = const []])
    : purchases = [...purchases];

  final List<GoldPurchase> purchases;

  @override
  Future<List<GoldPurchase>> loadPurchases() async => [...purchases];

  @override
  Future<void> addPurchase(GoldPurchase purchase) async {
    purchases.removeWhere((item) => item.id == purchase.id);
    purchases.add(purchase);
  }

  @override
  Future<void> updatePurchase(GoldPurchase purchase) async {
    await addPurchase(purchase);
  }

  @override
  Future<void> deletePurchase(String purchaseId) async {
    purchases.removeWhere((item) => item.id == purchaseId);
  }
}
