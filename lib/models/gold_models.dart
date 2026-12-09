enum GoldProductType {
  antam,
  jewelry;

  String get databaseValue => name;

  String get label => this == antam ? 'Antam' : 'Perhiasan';

  static GoldProductType fromValue(String value) =>
      value == 'jewelry' ? GoldProductType.jewelry : GoldProductType.antam;
}

class GoldPurchase {
  const GoldPurchase({
    required this.id,
    required this.productType,
    required this.weightGrams,
    required this.totalPrice,
    required this.purchaseDate,
  });

  final String id;
  final GoldProductType productType;
  final double weightGrams;
  final double totalPrice;
  final DateTime purchaseDate;

  double get pricePerGram => weightGrams <= 0 ? 0 : totalPrice / weightGrams;

  GoldPurchase copyWith({
    GoldProductType? productType,
    double? weightGrams,
    double? totalPrice,
    DateTime? purchaseDate,
  }) => GoldPurchase(
    id: id,
    productType: productType ?? this.productType,
    weightGrams: weightGrams ?? this.weightGrams,
    totalPrice: totalPrice ?? this.totalPrice,
    purchaseDate: purchaseDate ?? this.purchaseDate,
  );

  factory GoldPurchase.fromMap(Map<String, dynamic> map) => GoldPurchase(
    id: map['id'] as String,
    productType: GoldProductType.fromValue(map['product_type'] as String),
    weightGrams: _toDouble(map['weight_grams']),
    totalPrice: _toDouble(map['total_price']),
    purchaseDate: DateTime.parse(map['purchase_date'] as String),
  );
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
