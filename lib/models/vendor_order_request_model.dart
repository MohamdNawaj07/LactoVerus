import 'package:cloud_firestore/cloud_firestore.dart';

/// Order Status Enum - Complete lifecycle
enum OrderStatus {
  pending,           // Initial order placed
  approved,          // Manufacturer/Distributor approved
  processing,        // Being processed
  assigned,          // Distributor assigned
  in_transit,        // In transit to vendor
  delivered,         // Delivered to vendor
  completed,         // Final completion with QR verification
  cancelled          // Cancelled order
}

extension OrderStatusExtension on OrderStatus {
  String get displayName {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending Approval';
      case OrderStatus.approved:
        return 'Approved';
      case OrderStatus.processing:
        return 'Processing';
      case OrderStatus.assigned:
        return 'Assigned to Distributor';
      case OrderStatus.in_transit:
        return 'In Transit';
      case OrderStatus.delivered:
        return 'Delivered to Vendor';
      case OrderStatus.completed:
        return 'Order Complete';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  String get icon {
    switch (this) {
      case OrderStatus.pending:
        return '⏳';
      case OrderStatus.approved:
        return '✅';
      case OrderStatus.processing:
        return '⚙️';
      case OrderStatus.assigned:
        return '📦';
      case OrderStatus.in_transit:
        return '🚚';
      case OrderStatus.delivered:
        return '📍';
      case OrderStatus.completed:
        return '🎉';
      case OrderStatus.cancelled:
        return '❌';
    }
  }
}

/// Vendor Order Request Model - Local vendor requests from manufacturer
class VendorOrderRequest {
  final String requestId;
  final String vendorId;
  final String vendorName;
  final String manufacturerId;
  final String manufacturerName;
  final String distributorId;
  final String distributorName;
  final List<OrderItem> items;
  final OrderStatus status;
  final DateTime requestDate;
  final DateTime? approvalDate;
  final DateTime? deliveredDate;
  
  // OTP Approval Fields
  final String? approvalOTP;
  final DateTime? otpGeneratedTime;
  final bool isOTPApproved;
  
  // QR Verification Fields
  final bool qrVerified;
  final DateTime? qrVerificationDate;
  final String? qrVerificationNotes;
  
  // Status tracking through chain
  final String? manufacturerStatus;
  final String? distributorStatus;
  final DateTime? manufacturerCompletedDate;
  final DateTime? distributorCompletedDate;
  
  final String? notes;
  final double totalAmount;

  VendorOrderRequest({
    required this.requestId,
    required this.vendorId,
    required this.vendorName,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.distributorId,
    required this.distributorName,
    required this.items,
    required this.status,
    required this.requestDate,
    this.approvalDate,
    this.deliveredDate,
    this.approvalOTP,
    this.otpGeneratedTime,
    this.isOTPApproved = false,
    this.qrVerified = false,
    this.qrVerificationDate,
    this.qrVerificationNotes,
    this.manufacturerStatus,
    this.distributorStatus,
    this.manufacturerCompletedDate,
    this.distributorCompletedDate,
    this.notes,
    required this.totalAmount,
  });

  Map<String, dynamic> toJson() => {
    'requestId': requestId,
    'vendorId': vendorId,
    'vendorName': vendorName,
    'manufacturerId': manufacturerId,
    'manufacturerName': manufacturerName,
    'distributorId': distributorId,
    'distributorName': distributorName,
    'items': items.map((item) => item.toJson()).toList(),
    'status': status.name,
    'requestDate': Timestamp.fromDate(requestDate),
    'approvalDate': approvalDate != null ? Timestamp.fromDate(approvalDate!) : null,
    'deliveredDate': deliveredDate != null ? Timestamp.fromDate(deliveredDate!) : null,
    'approvalOTP': approvalOTP,
    'otpGeneratedTime': otpGeneratedTime != null ? Timestamp.fromDate(otpGeneratedTime!) : null,
    'isOTPApproved': isOTPApproved,
    'qrVerified': qrVerified,
    'qrVerificationDate': qrVerificationDate != null ? Timestamp.fromDate(qrVerificationDate!) : null,
    'qrVerificationNotes': qrVerificationNotes,
    'manufacturerStatus': manufacturerStatus,
    'distributorStatus': distributorStatus,
    'manufacturerCompletedDate': manufacturerCompletedDate != null ? Timestamp.fromDate(manufacturerCompletedDate!) : null,
    'distributorCompletedDate': distributorCompletedDate != null ? Timestamp.fromDate(distributorCompletedDate!) : null,
    'notes': notes,
    'totalAmount': totalAmount,
  };

  factory VendorOrderRequest.fromJson(Map<String, dynamic> json) {
    return VendorOrderRequest(
      requestId: json['requestId'] ?? '',
      vendorId: json['vendorId'] ?? '',
      vendorName: json['vendorName'] ?? '',
      manufacturerId: json['manufacturerId'] ?? '',
      manufacturerName: json['manufacturerName'] ?? '',
      distributorId: json['distributorId'] ?? '',
      distributorName: json['distributorName'] ?? '',
      items: (json['items'] as List?)
          ?.map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
          .toList() ??
          [],
      status: OrderStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => OrderStatus.pending,
      ),
      requestDate: (json['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      approvalDate: (json['approvalDate'] as Timestamp?)?.toDate(),
      deliveredDate: (json['deliveredDate'] as Timestamp?)?.toDate(),
      approvalOTP: json['approvalOTP'],
      otpGeneratedTime: (json['otpGeneratedTime'] as Timestamp?)?.toDate(),
      isOTPApproved: json['isOTPApproved'] ?? false,
      qrVerified: json['qrVerified'] ?? false,
      qrVerificationDate: (json['qrVerificationDate'] as Timestamp?)?.toDate(),
      qrVerificationNotes: json['qrVerificationNotes'],
      manufacturerStatus: json['manufacturerStatus'],
      distributorStatus: json['distributorStatus'],
      manufacturerCompletedDate: (json['manufacturerCompletedDate'] as Timestamp?)?.toDate(),
      distributorCompletedDate: (json['distributorCompletedDate'] as Timestamp?)?.toDate(),
      notes: json['notes'],
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
    );
  }
}

/// Order Item - Individual product in an order
class OrderItem {
  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;
  final double totalPrice;

  OrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'totalPrice': totalPrice,
  };

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    quantity: json['quantity'] ?? 0,
    unitPrice: (json['unitPrice'] ?? 0).toDouble(),
    totalPrice: (json['totalPrice'] ?? 0).toDouble(),
  );
}
