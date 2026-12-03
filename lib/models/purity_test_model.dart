import 'package:cloud_firestore/cloud_firestore.dart';

/// Enum for product types
enum ProductType { sealed, unsealed }

/// Enum for purity status
enum PurityStatus { pure, fake, mixed }

/// Model for storing purity test results
class PurityTestModel {
  final String id;
  final String productId;
  final String vendorId;
  final String productName;
  final ProductType productType; // sealed or unsealed
  final double ph; // pH test value (6.0 - 6.8 for pure milk)
  final double density; // Density (1.028 - 1.032 g/cm³ for pure milk)
  final double fat; // Fat content (3.0 - 4.0% for pure milk)
  final double protein; // Protein content (3.0 - 4.0% for pure milk)
  final double totalSolids; // Total solids (11.0 - 14.0% for pure milk)
  final double snf; // Solids-not-fat (8.0 - 10.0% for pure milk)
  final double acidity; // Acidity (0.13 - 0.17% for pure milk)
  final double purity; // Calculated purity percentage (0-100%)
  final PurityStatus status; // Pure, Fake, or Mixed
  final String notes; // Additional notes
  final DateTime testDate;
  final DateTime createdAt;

  PurityTestModel({
    required this.id,
    required this.productId,
    required this.vendorId,
    required this.productName,
    required this.productType,
    required this.ph,
    required this.density,
    required this.fat,
    required this.protein,
    required this.totalSolids,
    required this.snf,
    required this.acidity,
    required this.purity,
    required this.status,
    required this.notes,
    required this.testDate,
    required this.createdAt,
  });

  /// Convert model to JSON for Firestore
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productId': productId,
      'vendorId': vendorId,
      'productName': productName,
      'productType': productType.toString().split('.').last,
      'ph': ph,
      'density': density,
      'fat': fat,
      'protein': protein,
      'totalSolids': totalSolids,
      'snf': snf,
      'acidity': acidity,
      'purity': purity,
      'status': status.toString().split('.').last,
      'notes': notes,
      'testDate': Timestamp.fromDate(testDate),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Create model from JSON (Firestore)
  factory PurityTestModel.fromJson(Map<String, dynamic> json) {
    return PurityTestModel(
      id: json['id'] ?? '',
      productId: json['productId'] ?? '',
      vendorId: json['vendorId'] ?? '',
      productName: json['productName'] ?? '',
      productType: json['productType'] == 'sealed' ? ProductType.sealed : ProductType.unsealed,
      ph: (json['ph'] ?? 0.0).toDouble(),
      density: (json['density'] ?? 0.0).toDouble(),
      fat: (json['fat'] ?? 0.0).toDouble(),
      protein: (json['protein'] ?? 0.0).toDouble(),
      totalSolids: (json['totalSolids'] ?? 0.0).toDouble(),
      snf: (json['snf'] ?? 0.0).toDouble(),
      acidity: (json['acidity'] ?? 0.0).toDouble(),
      purity: (json['purity'] ?? 0.0).toDouble(),
      status: json['status'] == 'pure' ? PurityStatus.pure : json['status'] == 'fake' ? PurityStatus.fake : PurityStatus.mixed,
      notes: json['notes'] ?? '',
      testDate: (json['testDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Copy with method for immutability
  PurityTestModel copyWith({
    String? id,
    String? productId,
    String? vendorId,
    String? productName,
    ProductType? productType,
    double? ph,
    double? density,
    double? fat,
    double? protein,
    double? totalSolids,
    double? snf,
    double? acidity,
    double? purity,
    PurityStatus? status,
    String? notes,
    DateTime? testDate,
    DateTime? createdAt,
  }) {
    return PurityTestModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      vendorId: vendorId ?? this.vendorId,
      productName: productName ?? this.productName,
      productType: productType ?? this.productType,
      ph: ph ?? this.ph,
      density: density ?? this.density,
      fat: fat ?? this.fat,
      protein: protein ?? this.protein,
      totalSolids: totalSolids ?? this.totalSolids,
      snf: snf ?? this.snf,
      acidity: acidity ?? this.acidity,
      purity: purity ?? this.purity,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      testDate: testDate ?? this.testDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'PurityTestModel(id: $id, productName: $productName, purity: $purity%, status: $status)';
  }
}

/// Model for QR Code Data (sealed products)
class QRCodeDataModel {
  final String qrId;
  final String productId;
  final String productName;
  final String manufacturerId;
  final String manufacturerName;
  final PurityTestModel purityTest;
  final DateTime generatedAt;
  final String qrString; // The actual QR string to be encoded

  QRCodeDataModel({
    required this.qrId,
    required this.productId,
    required this.productName,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.purityTest,
    required this.generatedAt,
    required this.qrString,
  });

  /// Convert model to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'qrId': qrId,
      'productId': productId,
      'productName': productName,
      'manufacturerId': manufacturerId,
      'manufacturerName': manufacturerName,
      'purityTest': purityTest.toJson(),
      'generatedAt': Timestamp.fromDate(generatedAt),
      'qrString': qrString,
    };
  }

  /// Create model from JSON
  factory QRCodeDataModel.fromJson(Map<String, dynamic> json) {
    return QRCodeDataModel(
      qrId: json['qrId'] ?? '',
      productId: json['productId'] ?? '',
      productName: json['productName'] ?? '',
      manufacturerId: json['manufacturerId'] ?? '',
      manufacturerName: json['manufacturerName'] ?? '',
      purityTest: PurityTestModel.fromJson(json['purityTest'] ?? {}),
      generatedAt: (json['generatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      qrString: json['qrString'] ?? '',
    );
  }
}
