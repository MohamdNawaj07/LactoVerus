class VendorInventory {
  final String inventoryId;
  final String vendorId;
  final String productId;
  final String productName;
  final int quantity;
  final int minStockLevel;
  final double buyingPrice;
  final double sellingPrice;
  final DateTime lastUpdated;
  final String? location;

  VendorInventory({
    required this.inventoryId,
    required this.vendorId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.minStockLevel,
    required this.buyingPrice,
    required this.sellingPrice,
    required this.lastUpdated,
    this.location,
  });

  double get profit => (sellingPrice - buyingPrice) * quantity;
  bool get isLowStock => quantity <= minStockLevel;

  Map<String, dynamic> toJson() => {
    'inventoryId': inventoryId,
    'vendorId': vendorId,
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'minStockLevel': minStockLevel,
    'buyingPrice': buyingPrice,
    'sellingPrice': sellingPrice,
    'lastUpdated': lastUpdated,
    'location': location,
  };

  factory VendorInventory.fromJson(Map<String, dynamic> json) => VendorInventory(
    inventoryId: json['inventoryId'] ?? '',
    vendorId: json['vendorId'] ?? '',
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    quantity: json['quantity'] ?? 0,
    minStockLevel: json['minStockLevel'] ?? 5,
    buyingPrice: (json['buyingPrice'] ?? 0).toDouble(),
    sellingPrice: (json['sellingPrice'] ?? 0).toDouble(),
    lastUpdated: (json['lastUpdated'] as dynamic)?.toDate() ?? DateTime.now(),
    location: json['location'],
  );
}
