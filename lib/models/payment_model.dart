import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Payment model for order transactions
class Payment {
  final String paymentId;
  final String orderId;
  final String customerId;
  final String vendorId;
  final double amount;
  final String paymentMethod; // 'upi_qr', 'bank_transfer', 'cash'
  final String status; // 'pending', 'completed', 'failed', 'cancelled'
  final String? paymentQRCode; // UPI QR code string for payment
  final String? transactionId;
  final String? paymentNotes;
  final DateTime createdAt;
  final DateTime? completedAt;
  final Map<String, dynamic>? paymentDetails; // Additional payment info

  Payment({
    required this.paymentId,
    required this.orderId,
    required this.customerId,
    required this.vendorId,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    this.paymentQRCode,
    this.transactionId,
    this.paymentNotes,
    required this.createdAt,
    this.completedAt,
    this.paymentDetails,
  });

  Map<String, dynamic> toJson() => {
    'paymentId': paymentId,
    'orderId': orderId,
    'customerId': customerId,
    'vendorId': vendorId,
    'amount': amount,
    'paymentMethod': paymentMethod,
    'status': status,
    'paymentQRCode': paymentQRCode,
    'transactionId': transactionId,
    'paymentNotes': paymentNotes,
    'createdAt': createdAt,
    'completedAt': completedAt,
    'paymentDetails': paymentDetails,
  };

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
    paymentId: json['paymentId'] ?? '',
    orderId: json['orderId'] ?? '',
    customerId: json['customerId'] ?? '',
    vendorId: json['vendorId'] ?? '',
    amount: (json['amount'] ?? 0).toDouble(),
    paymentMethod: json['paymentMethod'] ?? 'upi_qr',
    status: json['status'] ?? 'pending',
    paymentQRCode: json['paymentQRCode'],
    transactionId: json['transactionId'],
    paymentNotes: json['paymentNotes'],
    createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    completedAt: (json['completedAt'] as Timestamp?)?.toDate(),
    paymentDetails: json['paymentDetails'],
  );
}

/// Payment QR Code configuration for predefined UPI payment
class PaymentQRConfig {
  final String upiId; // UPI ID format: name@bank
  final String vendorName;
  final String? vendorPhone;
  final String? vendorBankAccount;
  final String? vendorIFSC;

  PaymentQRConfig({
    required this.upiId,
    required this.vendorName,
    this.vendorPhone,
    this.vendorBankAccount,
    this.vendorIFSC,
  });

  /// Generate UPI QR code string (standard format)
  /// Format: upi://pay?pa=UPI_ID&pn=NAME&am=AMOUNT&tr=TRANSACTION_REF
  static String generateUPIQRCode({
    required String upiId,
    required String payeeName,
    required double amount,
    required String transactionRef,
    String? transactionNote,
  }) {
    final encodedName = Uri.encodeComponent(payeeName);
    final encodedNote = transactionNote != null 
        ? Uri.encodeComponent(transactionNote)
        : 'Order%20Payment';

    return 'upi://pay?pa=$upiId&pn=$encodedName&am=$amount&tr=$transactionRef&tn=$encodedNote';
  }

  /// Generate payment QR for vendor
  String getPaymentQRForOrder({
    required double amount,
    required String orderId,
    String? transactionNote,
  }) {
    return generateUPIQRCode(
      upiId: upiId,
      payeeName: vendorName,
      amount: amount,
      transactionRef: orderId,
      transactionNote: transactionNote ?? 'Dairy Product Order',
    );
  }
}

/// Payment gateway config - using predefined QR codes
class PaymentGatewayConfig {
  static final Map<String, PaymentQRConfig> vendorPaymentConfigs = {
    // Sample vendor payment configs - UPDATE WITH ACTUAL VENDOR DATA
    'vendor_1': PaymentQRConfig(
      upiId: 'vendor1@upi',
      vendorName: 'Local Dairy Vendor',
      vendorPhone: '+91-9999999999',
    ),
    'vendor_2': PaymentQRConfig(
      upiId: 'vendor2@upi',
      vendorName: 'Premium Dairy Co',
      vendorPhone: '+91-8888888888',
    ),
  };

  /// Get payment config for vendor
  static PaymentQRConfig? getVendorPaymentConfig(String vendorId) {
    return vendorPaymentConfigs[vendorId];
  }

  /// Get UPI QR code for order
  static String? generateOrderPaymentQR({
    required String vendorId,
    required double amount,
    required String orderId,
  }) {
    final config = getVendorPaymentConfig(vendorId);
    if (config == null) return null;

    return config.getPaymentQRForOrder(
      amount: amount,
      orderId: orderId,
      transactionNote: 'Order: $orderId',
    );
  }
}
