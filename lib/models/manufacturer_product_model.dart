import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

class ManufacturerProduct {
  final String productId;
  final String manufacturerId;
  final String productName;
  final String description;
  final double price;
  final String batch;
  final DateTime manufacturingDate;
  final DateTime expiryDate;
  final int quantity;
  final String category;
  final bool isCertified;
  final DateTime createdAt;
  final DateTime updatedAt;

  ManufacturerProduct({
    required this.productId,
    required this.manufacturerId,
    required this.productName,
    required this.description,
    required this.price,
    required this.batch,
    required this.manufacturingDate,
    required this.expiryDate,
    required this.quantity,
    required this.category,
    required this.isCertified,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'manufacturerId': manufacturerId,
    'productName': productName,
    'description': description,
    'price': price,
    'batch': batch,
    'manufacturingDate': manufacturingDate,
    'expiryDate': expiryDate,
    'quantity': quantity,
    'category': category,
    'isCertified': isCertified,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  factory ManufacturerProduct.fromJson(Map<String, dynamic> json) => ManufacturerProduct(
    productId: json['productId'] ?? '',
    manufacturerId: json['manufacturerId'] ?? '',
    productName: json['productName'] ?? '',
    description: json['description'] ?? '',
    price: (json['price'] ?? 0).toDouble(),
    batch: json['batch'] ?? '',
    manufacturingDate: (json['manufacturingDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    expiryDate: (json['expiryDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    quantity: json['quantity'] ?? 0,
    category: json['category'] ?? '',
    isCertified: json['isCertified'] ?? false,
    createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    updatedAt: (json['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
  );
}

/// Secure QR Code Model with SHA256 Hashing
class SecureQRCode {
  final String qrId;
  final String productId;
  final String manufacturerId;
  final String productName;
  final String batch;
  final String qrDataHash; // SHA256 hash of QR data
  final String qrString; // Encrypted/Hashed QR content
  final int hashVersion; // Version of hashing algorithm
  final DateTime generatedAt;
  final bool isVerified;
  final String? verificationNotes;

  SecureQRCode({
    required this.qrId,
    required this.productId,
    required this.manufacturerId,
    required this.productName,
    required this.batch,
    required this.qrDataHash,
    required this.qrString,
    required this.hashVersion,
    required this.generatedAt,
    required this.isVerified,
    this.verificationNotes,
  });

  /// Generate secure QR string with SHA256 hashing
  static String generateSecureQRString({
    required String productId,
    required String manufacturerId,
    required String batch,
    required DateTime timestamp,
  }) {
    final qrData = {
      'pid': productId,
      'mid': manufacturerId,
      'batch': batch,
      'ts': timestamp.millisecondsSinceEpoch,
    };
    
    final jsonString = jsonEncode(qrData);
    final bytes = utf8.encode(jsonString);
    final sha256Hash = sha256.convert(bytes).toString();
    
    return sha256Hash;
  }

  /// Generate QR data hash
  static String generateQRDataHash({
    required String productId,
    required String manufacturerId,
    required String batch,
  }) {
    final data = '$productId:$manufacturerId:$batch';
    final bytes = utf8.encode(data);
    return sha256.convert(bytes).toString();
  }

  /// Verify QR integrity
  bool verifyQRIntegrity({
    required String productId,
    required String manufacturerId,
    required String batch,
  }) {
    final expectedHash = generateQRDataHash(
      productId: productId,
      manufacturerId: manufacturerId,
      batch: batch,
    );
    return qrDataHash == expectedHash;
  }

  Map<String, dynamic> toJson() => {
    'qrId': qrId,
    'productId': productId,
    'manufacturerId': manufacturerId,
    'productName': productName,
    'batch': batch,
    'qrDataHash': qrDataHash,
    'qrString': qrString,
    'hashVersion': hashVersion,
    'generatedAt': generatedAt,
    'isVerified': isVerified,
    'verificationNotes': verificationNotes,
  };

  factory SecureQRCode.fromJson(Map<String, dynamic> json) => SecureQRCode(
    qrId: json['qrId'] ?? '',
    productId: json['productId'] ?? '',
    manufacturerId: json['manufacturerId'] ?? '',
    productName: json['productName'] ?? '',
    batch: json['batch'] ?? '',
    qrDataHash: json['qrDataHash'] ?? '',
    qrString: json['qrString'] ?? '',
    hashVersion: json['hashVersion'] ?? 1,
    generatedAt: (json['generatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    isVerified: json['isVerified'] ?? false,
    verificationNotes: json['verificationNotes'],
  );
}

enum VendorRequestResponseStatus { pending, approved, rejected, partiallyApproved }

class VendorRequestResponse {
  final String responseId;
  final String requestId;
  final String vendorId;
  final String vendorName;
  final String manufacturerId;
  final List<ApprovedItem> approvedItems;
  final List<RejectedItem> rejectedItems;
  final VendorRequestResponseStatus status;
  final String? notes;
  final DateTime respondedAt;
  final DateTime? expectedShipmentDate;

  VendorRequestResponse({
    required this.responseId,
    required this.requestId,
    required this.vendorId,
    required this.vendorName,
    required this.manufacturerId,
    required this.approvedItems,
    required this.rejectedItems,
    required this.status,
    this.notes,
    required this.respondedAt,
    this.expectedShipmentDate,
  });

  Map<String, dynamic> toJson() => {
    'responseId': responseId,
    'requestId': requestId,
    'vendorId': vendorId,
    'vendorName': vendorName,
    'manufacturerId': manufacturerId,
    'approvedItems': approvedItems.map((item) => item.toJson()).toList(),
    'rejectedItems': rejectedItems.map((item) => item.toJson()).toList(),
    'status': status.name,
    'notes': notes,
    'respondedAt': respondedAt,
    'expectedShipmentDate': expectedShipmentDate,
  };

  factory VendorRequestResponse.fromJson(Map<String, dynamic> json) => VendorRequestResponse(
    responseId: json['responseId'] ?? '',
    requestId: json['requestId'] ?? '',
    vendorId: json['vendorId'] ?? '',
    vendorName: json['vendorName'] ?? '',
    manufacturerId: json['manufacturerId'] ?? '',
    approvedItems: (json['approvedItems'] as List?)?.map((item) => ApprovedItem.fromJson(item)).toList() ?? [],
    rejectedItems: (json['rejectedItems'] as List?)?.map((item) => RejectedItem.fromJson(item)).toList() ?? [],
    status: VendorRequestResponseStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => VendorRequestResponseStatus.pending,
    ),
    notes: json['notes'],
    respondedAt: (json['respondedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    expectedShipmentDate: (json['expectedShipmentDate'] as Timestamp?)?.toDate(),
  );
}

class ApprovedItem {
  final String productId;
  final String productName;
  final int requestedQuantity;
  final int approvedQuantity;
  final double pricePerUnit;

  ApprovedItem({
    required this.productId,
    required this.productName,
    required this.requestedQuantity,
    required this.approvedQuantity,
    required this.pricePerUnit,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'requestedQuantity': requestedQuantity,
    'approvedQuantity': approvedQuantity,
    'pricePerUnit': pricePerUnit,
  };

  factory ApprovedItem.fromJson(Map<String, dynamic> json) => ApprovedItem(
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    requestedQuantity: json['requestedQuantity'] ?? 0,
    approvedQuantity: json['approvedQuantity'] ?? 0,
    pricePerUnit: (json['pricePerUnit'] ?? 0).toDouble(),
  );
}

class RejectedItem {
  final String productId;
  final String productName;
  final int requestedQuantity;
  final String reason;

  RejectedItem({
    required this.productId,
    required this.productName,
    required this.requestedQuantity,
    required this.reason,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'requestedQuantity': requestedQuantity,
    'reason': reason,
  };

  factory RejectedItem.fromJson(Map<String, dynamic> json) => RejectedItem(
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    requestedQuantity: json['requestedQuantity'] ?? 0,
    reason: json['reason'] ?? '',
  );
}
