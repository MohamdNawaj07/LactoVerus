enum ManufacturerRequestStatus { pending, approved, rejected, shipped, received }

class ManufacturerRequest {
  final String requestId;
  final String vendorId;
  final String vendorName;
  final String manufacturerId;
  final String manufacturerName;
  final List<RequestItem> items;
  final ManufacturerRequestStatus status;
  final DateTime requestDate;
  final DateTime? approvalDate;
  final String? notes;
  final double totalQuantity;

  ManufacturerRequest({
    required this.requestId,
    required this.vendorId,
    required this.vendorName,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.items,
    required this.status,
    required this.requestDate,
    this.approvalDate,
    this.notes,
    required this.totalQuantity,
  });

  Map<String, dynamic> toJson() => {
    'requestId': requestId,
    'vendorId': vendorId,
    'vendorName': vendorName,
    'manufacturerId': manufacturerId,
    'manufacturerName': manufacturerName,
    'items': items.map((item) => item.toJson()).toList(),
    'status': status.name,
    'requestDate': requestDate,
    'approvalDate': approvalDate,
    'notes': notes,
    'totalQuantity': totalQuantity,
  };

  factory ManufacturerRequest.fromJson(Map<String, dynamic> json) => ManufacturerRequest(
    requestId: json['requestId'] ?? '',
    vendorId: json['vendorId'] ?? '',
    vendorName: json['vendorName'] ?? '',
    manufacturerId: json['manufacturerId'] ?? '',
    manufacturerName: json['manufacturerName'] ?? '',
    items: (json['items'] as List?)?.map((item) => RequestItem.fromJson(item)).toList() ?? [],
    status: ManufacturerRequestStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => ManufacturerRequestStatus.pending,
    ),
    requestDate: (json['requestDate'] as dynamic)?.toDate() ?? DateTime.now(),
    approvalDate: (json['approvalDate'] as dynamic)?.toDate(),
    notes: json['notes'],
    totalQuantity: (json['totalQuantity'] ?? 0).toDouble(),
  );
}

class RequestItem {
  final String productId;
  final String productName;
  final int quantity;

  RequestItem({
    required this.productId,
    required this.productName,
    required this.quantity,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
  };

  factory RequestItem.fromJson(Map<String, dynamic> json) => RequestItem(
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    quantity: json['quantity'] ?? 0,
  );
}
