import 'package:cloud_firestore/cloud_firestore.dart';

enum VendorOrderStatus { pending, confirmed, processing, delivered, cancelled }

class VendorOrder {
  final String orderId;
  final String vendorId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final List<OrderItem> items;
  final double totalPrice;
  final VendorOrderStatus status;
  final String deliveryAddress;
  final DateTime orderDate;
  final DateTime? deliveryDate;
  final String? notes;

  VendorOrder({
    required this.orderId,
    required this.vendorId,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.items,
    required this.totalPrice,
    required this.status,
    required this.deliveryAddress,
    required this.orderDate,
    this.deliveryDate,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'vendorId': vendorId,
    'customerId': customerId,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'items': items.map((item) => item.toJson()).toList(),
    'totalPrice': totalPrice,
    'status': status.name,
    'deliveryAddress': deliveryAddress,
    'orderDate': orderDate,
    'deliveryDate': deliveryDate,
    'notes': notes,
  };

  factory VendorOrder.fromJson(Map<String, dynamic> json) => VendorOrder(
    orderId: json['orderId'] ?? '',
    vendorId: json['vendorId'] ?? '',
    customerId: json['customerId'] ?? '',
    customerName: json['customerName'] ?? '',
    customerPhone: json['customerPhone'] ?? '',
    items: (json['items'] as List?)?.map((item) => OrderItem.fromJson(item)).toList() ?? [],
    totalPrice: (json['totalPrice'] ?? 0).toDouble(),
    status: VendorOrderStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => VendorOrderStatus.pending,
    ),
    deliveryAddress: json['deliveryAddress'] ?? '',
    orderDate: (json['orderDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    deliveryDate: (json['deliveryDate'] as Timestamp?)?.toDate(),
    notes: json['notes'],
  );
}

class OrderItem {
  final String productId;
  final String productName;
  final int quantity;
  final double price;

  OrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.price,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'price': price,
  };

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    quantity: json['quantity'] ?? 0,
    price: (json['price'] ?? 0).toDouble(),
  );
}
