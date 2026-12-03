import 'package:cloud_firestore/cloud_firestore.dart';

/// Customer Order Model - Orders placed by customers from vendors
class CustomerOrder {
  final String orderId;
  final String customerId;
  final String vendorId;
  final String vendorName;
  final List<OrderItem> items;
  final double subtotal;
  final double tax;
  final double deliveryCharge;
  final double totalAmount;
  final String status; // pending, confirmed, processing, shipped, delivered, cancelled
  final String deliveryAddress;
  final String? deliveryInstructions;
  final DateTime orderDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? deliveredDate;
  final String? paymentMethod;
  final bool isPaid;
  final String? notes;

  CustomerOrder({
    required this.orderId,
    required this.customerId,
    required this.vendorId,
    required this.vendorName,
    required this.items,
    required this.subtotal,
    required this.tax,
    required this.deliveryCharge,
    required this.totalAmount,
    required this.status,
    required this.deliveryAddress,
    this.deliveryInstructions,
    required this.orderDate,
    this.expectedDeliveryDate,
    this.deliveredDate,
    this.paymentMethod,
    required this.isPaid,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'customerId': customerId,
    'vendorId': vendorId,
    'vendorName': vendorName,
    'items': items.map((item) => item.toJson()).toList(),
    'subtotal': subtotal,
    'tax': tax,
    'deliveryCharge': deliveryCharge,
    'totalAmount': totalAmount,
    'status': status,
    'deliveryAddress': deliveryAddress,
    'deliveryInstructions': deliveryInstructions,
    'orderDate': orderDate,
    'expectedDeliveryDate': expectedDeliveryDate,
    'deliveredDate': deliveredDate,
    'paymentMethod': paymentMethod,
    'isPaid': isPaid,
    'notes': notes,
  };

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    return CustomerOrder(
      orderId: json['orderId'] ?? '',
      customerId: json['customerId'] ?? '',
      vendorId: json['vendorId'] ?? '',
      vendorName: json['vendorName'] ?? '',
      items: (json['items'] as List?)
          ?.map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
          .toList() ??
          [],
      subtotal: (json['subtotal'] ?? 0).toDouble(),
      tax: (json['tax'] ?? 0).toDouble(),
      deliveryCharge: (json['deliveryCharge'] ?? 0).toDouble(),
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
      status: json['status'] ?? 'pending',
      deliveryAddress: json['deliveryAddress'] ?? '',
      deliveryInstructions: json['deliveryInstructions'],
      orderDate: (json['orderDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expectedDeliveryDate:
          (json['expectedDeliveryDate'] as Timestamp?)?.toDate(),
      deliveredDate: (json['deliveredDate'] as Timestamp?)?.toDate(),
      paymentMethod: json['paymentMethod'],
      isPaid: json['isPaid'] ?? false,
      notes: json['notes'],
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
  final String? vendorId;

  OrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.vendorId,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'totalPrice': totalPrice,
    'vendorId': vendorId,
  };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      productId: json['productId'] ?? '',
      productName: json['productName'] ?? '',
      quantity: json['quantity'] ?? 0,
      unitPrice: (json['unitPrice'] ?? 0).toDouble(),
      totalPrice: (json['totalPrice'] ?? 0).toDouble(),
      vendorId: json['vendorId'],
    );
  }
}

/// Distributor Order Model - Orders placed by distributors to manufacturers
class DistributorOrder {
  final String orderId;
  final String distributorId;
  final String distributorName;
  final String manufacturerId;
  final String manufacturerName;
  final List<OrderItem> items;
  final double totalAmount;
  final String status; // pending, confirmed, processing, shipped, delivered
  final DateTime orderDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? deliveredDate;
  final int? invoiceNumber;
  final String? notes;

  DistributorOrder({
    required this.orderId,
    required this.distributorId,
    required this.distributorName,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.items,
    required this.totalAmount,
    required this.status,
    required this.orderDate,
    this.expectedDeliveryDate,
    this.deliveredDate,
    this.invoiceNumber,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'distributorId': distributorId,
    'distributorName': distributorName,
    'manufacturerId': manufacturerId,
    'manufacturerName': manufacturerName,
    'items': items.map((item) => item.toJson()).toList(),
    'totalAmount': totalAmount,
    'status': status,
    'orderDate': orderDate,
    'expectedDeliveryDate': expectedDeliveryDate,
    'deliveredDate': deliveredDate,
    'invoiceNumber': invoiceNumber,
    'notes': notes,
  };

  factory DistributorOrder.fromJson(Map<String, dynamic> json) {
    return DistributorOrder(
      orderId: json['orderId'] ?? '',
      distributorId: json['distributorId'] ?? '',
      distributorName: json['distributorName'] ?? '',
      manufacturerId: json['manufacturerId'] ?? '',
      manufacturerName: json['manufacturerName'] ?? '',
      items: (json['items'] as List?)
          ?.map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
          .toList() ??
          [],
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
      status: json['status'] ?? 'pending',
      orderDate: (json['orderDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expectedDeliveryDate:
          (json['expectedDeliveryDate'] as Timestamp?)?.toDate(),
      deliveredDate: (json['deliveredDate'] as Timestamp?)?.toDate(),
      invoiceNumber: json['invoiceNumber'],
      notes: json['notes'],
    );
  }
}

/// Order Tracking Model
class OrderTracking {
  final String trackingId;
  final String orderId;
  final String status;
  final String location;
  final DateTime timestamp;
  final String? notes;

  OrderTracking({
    required this.trackingId,
    required this.orderId,
    required this.status,
    required this.location,
    required this.timestamp,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
    'trackingId': trackingId,
    'orderId': orderId,
    'status': status,
    'location': location,
    'timestamp': timestamp,
    'notes': notes,
  };

  factory OrderTracking.fromJson(Map<String, dynamic> json) {
    return OrderTracking(
      trackingId: json['trackingId'] ?? '',
      orderId: json['orderId'] ?? '',
      status: json['status'] ?? '',
      location: json['location'] ?? '',
      timestamp: (json['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      notes: json['notes'],
    );
  }
}

/// Invoice Model - Bill for orders
class Invoice {
  final String invoiceId;
  final String orderId;
  final String vendorId;
  final String customerId;
  final List<OrderItem> items;
  final double subtotal;
  final double tax;
  final double discount;
  final double totalAmount;
  final DateTime invoiceDate;
  final DateTime? dueDate;
  final String status; // draft, issued, paid, overdue, cancelled
  final String? notes;

  Invoice({
    required this.invoiceId,
    required this.orderId,
    required this.vendorId,
    required this.customerId,
    required this.items,
    required this.subtotal,
    required this.tax,
    required this.discount,
    required this.totalAmount,
    required this.invoiceDate,
    this.dueDate,
    required this.status,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
    'invoiceId': invoiceId,
    'orderId': orderId,
    'vendorId': vendorId,
    'customerId': customerId,
    'items': items.map((item) => item.toJson()).toList(),
    'subtotal': subtotal,
    'tax': tax,
    'discount': discount,
    'totalAmount': totalAmount,
    'invoiceDate': invoiceDate,
    'dueDate': dueDate,
    'status': status,
    'notes': notes,
  };

  factory Invoice.fromJson(Map<String, dynamic> json) {
    return Invoice(
      invoiceId: json['invoiceId'] ?? '',
      orderId: json['orderId'] ?? '',
      vendorId: json['vendorId'] ?? '',
      customerId: json['customerId'] ?? '',
      items: (json['items'] as List?)
          ?.map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
          .toList() ??
          [],
      subtotal: (json['subtotal'] ?? 0).toDouble(),
      tax: (json['tax'] ?? 0).toDouble(),
      discount: (json['discount'] ?? 0).toDouble(),
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
      invoiceDate: (json['invoiceDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      dueDate: (json['dueDate'] as Timestamp?)?.toDate(),
      status: json['status'] ?? 'draft',
      notes: json['notes'],
    );
  }
}

/// Distributor Assignment Model - Manufacturer assigns distributor to deliver vendor order
class DistributorAssignment {
  final String assignmentId;
  final String vendorOrderId; // Reference to vendor's order
  final String manufacturerId;
  final String manufacturerName;
  final String vendorId;
  final String vendorName;
  final String distributorId;
  final String distributorName;
  final String distributorPhone;
  final String distributorLocation;
  final String status; // pending, accepted, in_transit, delivered, cancelled
  final DateTime assignedDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? deliveredDate;
  final String? deliveryNotes;

  DistributorAssignment({
    required this.assignmentId,
    required this.vendorOrderId,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.vendorId,
    required this.vendorName,
    required this.distributorId,
    required this.distributorName,
    required this.distributorPhone,
    required this.distributorLocation,
    required this.status,
    required this.assignedDate,
    this.expectedDeliveryDate,
    this.deliveredDate,
    this.deliveryNotes,
  });

  Map<String, dynamic> toJson() => {
    'assignmentId': assignmentId,
    'vendorOrderId': vendorOrderId,
    'manufacturerId': manufacturerId,
    'manufacturerName': manufacturerName,
    'vendorId': vendorId,
    'vendorName': vendorName,
    'distributorId': distributorId,
    'distributorName': distributorName,
    'distributorPhone': distributorPhone,
    'distributorLocation': distributorLocation,
    'status': status,
    'assignedDate': assignedDate.toIso8601String(),
    'expectedDeliveryDate': expectedDeliveryDate?.toIso8601String(),
    'deliveredDate': deliveredDate?.toIso8601String(),
    'deliveryNotes': deliveryNotes,
  };

  factory DistributorAssignment.fromJson(Map<String, dynamic> json) {
    return DistributorAssignment(
      assignmentId: json['assignmentId'] ?? '',
      vendorOrderId: json['vendorOrderId'] ?? '',
      manufacturerId: json['manufacturerId'] ?? '',
      manufacturerName: json['manufacturerName'] ?? '',
      vendorId: json['vendorId'] ?? '',
      vendorName: json['vendorName'] ?? '',
      distributorId: json['distributorId'] ?? '',
      distributorName: json['distributorName'] ?? '',
      distributorPhone: json['distributorPhone'] ?? '',
      distributorLocation: json['distributorLocation'] ?? '',
      status: json['status'] ?? 'pending',
      assignedDate: json['assignedDate'] is String
          ? DateTime.parse(json['assignedDate'])
          : (json['assignedDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expectedDeliveryDate: json['expectedDeliveryDate'] is String
          ? DateTime.parse(json['expectedDeliveryDate'])
          : (json['expectedDeliveryDate'] as Timestamp?)?.toDate(),
      deliveredDate: json['deliveredDate'] is String
          ? DateTime.parse(json['deliveredDate'])
          : (json['deliveredDate'] as Timestamp?)?.toDate(),
      deliveryNotes: json['deliveryNotes'],
    );
  }
}

/// Distributor Delivery Order Model - Tracks distributor delivery to vendor
class DistributorDeliveryOrder {
  final String deliveryOrderId;
  final String assignmentId; // Reference to distributor assignment
  final String vendorOrderId;
  final String distributorId;
  final String distributorName;
  final String vendorId;
  final String vendorName;
  final List<OrderItem> items;
  final double totalAmount;
  final String status; // pending, picked_up, in_transit, delivered, cancelled
  final String? pickupLocation;
  final String? deliveryLocation;
  final DateTime createdDate;
  final DateTime? pickedUpDate;
  final DateTime? deliveredDate;
  final double? latitude;
  final double? longitude;
  final String? driverNotes;

  DistributorDeliveryOrder({
    required this.deliveryOrderId,
    required this.assignmentId,
    required this.vendorOrderId,
    required this.distributorId,
    required this.distributorName,
    required this.vendorId,
    required this.vendorName,
    required this.items,
    required this.totalAmount,
    required this.status,
    this.pickupLocation,
    this.deliveryLocation,
    required this.createdDate,
    this.pickedUpDate,
    this.deliveredDate,
    this.latitude,
    this.longitude,
    this.driverNotes,
  });

  Map<String, dynamic> toJson() => {
    'deliveryOrderId': deliveryOrderId,
    'assignmentId': assignmentId,
    'vendorOrderId': vendorOrderId,
    'distributorId': distributorId,
    'distributorName': distributorName,
    'vendorId': vendorId,
    'vendorName': vendorName,
    'items': items.map((item) => item.toJson()).toList(),
    'totalAmount': totalAmount,
    'status': status,
    'pickupLocation': pickupLocation,
    'deliveryLocation': deliveryLocation,
    'createdDate': createdDate.toIso8601String(),
    'pickedUpDate': pickedUpDate?.toIso8601String(),
    'deliveredDate': deliveredDate?.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'driverNotes': driverNotes,
  };

  factory DistributorDeliveryOrder.fromJson(Map<String, dynamic> json) {
    return DistributorDeliveryOrder(
      deliveryOrderId: json['deliveryOrderId'] ?? '',
      assignmentId: json['assignmentId'] ?? '',
      vendorOrderId: json['vendorOrderId'] ?? '',
      distributorId: json['distributorId'] ?? '',
      distributorName: json['distributorName'] ?? '',
      vendorId: json['vendorId'] ?? '',
      vendorName: json['vendorName'] ?? '',
      items: (json['items'] as List?)
          ?.map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
          .toList() ??
          [],
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
      status: json['status'] ?? 'pending',
      pickupLocation: json['pickupLocation'],
      deliveryLocation: json['deliveryLocation'],
      createdDate: json['createdDate'] is String
          ? DateTime.parse(json['createdDate'])
          : (json['createdDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      pickedUpDate: json['pickedUpDate'] is String
          ? DateTime.parse(json['pickedUpDate'])
          : (json['pickedUpDate'] as Timestamp?)?.toDate(),
      deliveredDate: json['deliveredDate'] is String
          ? DateTime.parse(json['deliveredDate'])
          : (json['deliveredDate'] as Timestamp?)?.toDate(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      driverNotes: json['driverNotes'],
    );
  }
}
