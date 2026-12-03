import 'package:cloud_firestore/cloud_firestore.dart';

/// Product Type Enum
enum ProductType { milk, yogurt, ghee, paneer, cheese }

/// Product Model for storing dairy product information
class ProductModel {
  final String id;
  final String ownerId;
  final String productName;
  final String batch;
  final DateTime manufacturingDate;
  final double price;
  final String qrCode; // Product ID encoded as QR
  final ProductType productType;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String addedBy; // 'manufacturer' or 'local_vendor'
  final String createdBy; // User ID of who created the product
  
  // Purity testing sensor data
  final double? ph; // pH level (optimal: 6.5-6.8)
  final double? tds; // Total Dissolved Solids (mg/L)
  final double? temperature; // Temperature in Celsius
  final double? fat; // Fat content percentage
  final String? verificationStatus; // Fresh, Adulterated, or Spoiled
  final DateTime? sensorTestDate; // When the purity test was conducted

  ProductModel({
    required this.id,
    required this.ownerId,
    required this.productName,
    required this.batch,
    required this.manufacturingDate,
    required this.price,
    required this.qrCode,
    required this.productType,
    required this.createdAt,
    required this.updatedAt,
    required this.addedBy,
    required this.createdBy,
    this.ph,
    this.tds,
    this.temperature,
    this.fat,
    this.verificationStatus,
    this.sensorTestDate,
  });

  /// Convert model to JSON for Firestore
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ownerId': ownerId,
      'productName': productName,
      'batch': batch,
      'manufacturingDate': Timestamp.fromDate(manufacturingDate),
      'price': price,
      'qrCode': qrCode,
      'productType': productType.toString().split('.').last,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'addedBy': addedBy,
      'createdBy': createdBy,
      // Sensor data
      if (ph != null) 'ph': ph,
      if (tds != null) 'tds': tds,
      if (temperature != null) 'temperature': temperature,
      if (fat != null) 'fat': fat,
      if (verificationStatus != null) 'verificationStatus': verificationStatus,
      if (sensorTestDate != null) 'sensorTestDate': Timestamp.fromDate(sensorTestDate!),
    };
  }

  /// Create model from JSON (Firestore)
  factory ProductModel.fromJson(Map<String, dynamic> json) {
    String typeStr = (json['productType'] ?? 'milk').toString().toLowerCase();
    ProductType type;
    try {
      type = ProductType.values.firstWhere((e) => e.toString().split('.').last == typeStr);
    } catch (_) {
      type = ProductType.milk;
    }
    
    return ProductModel(
      id: json['id'] ?? '',
      ownerId: json['ownerId'] ?? '',
      productName: json['productName'] ?? '',
      batch: json['batch'] ?? '',
      manufacturingDate: (json['manufacturingDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      price: (json['price'] ?? 0.0).toDouble(),
      qrCode: json['qrCode'] ?? '',
      productType: type,
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (json['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      addedBy: json['addedBy'] ?? 'local_vendor',
      createdBy: json['createdBy'] ?? json['ownerId'] ?? '',
      ph: (json['ph'] as num?)?.toDouble(),
      tds: (json['tds'] as num?)?.toDouble(),
      temperature: (json['temperature'] as num?)?.toDouble(),
      fat: (json['fat'] as num?)?.toDouble(),
      verificationStatus: json['verificationStatus'] as String?,
      sensorTestDate: (json['sensorTestDate'] as Timestamp?)?.toDate(),
    );
  }

  /// Copy with method for immutability
  ProductModel copyWith({
    String? id,
    String? ownerId,
    String? productName,
    String? batch,
    DateTime? manufacturingDate,
    double? price,
    String? qrCode,
    ProductType? productType,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? addedBy,
    String? createdBy,
    double? ph,
    double? tds,
    double? temperature,
    double? fat,
    String? verificationStatus,
    DateTime? sensorTestDate,
  }) {
    return ProductModel(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      productName: productName ?? this.productName,
      batch: batch ?? this.batch,
      manufacturingDate: manufacturingDate ?? this.manufacturingDate,
      price: price ?? this.price,
      qrCode: qrCode ?? this.qrCode,
      productType: productType ?? this.productType,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      addedBy: addedBy ?? this.addedBy,
      createdBy: createdBy ?? this.createdBy,
      ph: ph ?? this.ph,
      tds: tds ?? this.tds,
      temperature: temperature ?? this.temperature,
      fat: fat ?? this.fat,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      sensorTestDate: sensorTestDate ?? this.sensorTestDate,
    );
  }

  @override
  String toString() {
    return 'ProductModel(id: $id, productName: $productName, batch: $batch, price: $price, purity: $verificationStatus)';
  }

  /// Check if product has purity test data
  bool get hasPurityTest => ph != null && tds != null && temperature != null && fat != null;
}
