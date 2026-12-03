import 'package:cloud_firestore/cloud_firestore.dart';

/// QR Limit Request Model - Manufacturers requesting more QR codes
class QRLimitRequest {
  final String requestId;
  final String manufacturerId;
  final String manufacturerName;
  final int currentLimit;
  final int requestedLimit;
  final String reason;
  final String status; // pending, approved, rejected
  final DateTime requestedAt;
  final DateTime? respondedAt;
  final String? adminNotes;
  final String? approvedBy;

  QRLimitRequest({
    required this.requestId,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.currentLimit,
    required this.requestedLimit,
    required this.reason,
    required this.status,
    required this.requestedAt,
    this.respondedAt,
    this.adminNotes,
    this.approvedBy,
  });

  Map<String, dynamic> toJson() => {
    'requestId': requestId,
    'manufacturerId': manufacturerId,
    'manufacturerName': manufacturerName,
    'currentLimit': currentLimit,
    'requestedLimit': requestedLimit,
    'reason': reason,
    'status': status,
    'requestedAt': requestedAt,
    'respondedAt': respondedAt,
    'adminNotes': adminNotes,
    'approvedBy': approvedBy,
  };

  factory QRLimitRequest.fromJson(Map<String, dynamic> json) {
    return QRLimitRequest(
      requestId: json['requestId'] ?? '',
      manufacturerId: json['manufacturerId'] ?? '',
      manufacturerName: json['manufacturerName'] ?? '',
      currentLimit: json['currentLimit'] ?? 10,
      requestedLimit: json['requestedLimit'] ?? 20,
      reason: json['reason'] ?? '',
      status: json['status'] ?? 'pending',
      requestedAt: (json['requestedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      respondedAt: (json['respondedAt'] as Timestamp?)?.toDate(),
      adminNotes: json['adminNotes'],
      approvedBy: json['approvedBy'],
    );
  }
}

/// User Management Model - Track all users and their roles
class AppUser {
  final String userId;
  final String email;
  final String role; // admin, manufacturer, local_vendor, customer, distributor
  final String displayName;
  final DateTime createdAt;
  final DateTime? lastLogin;
  final bool isActive;
  final bool isVerified;
  final String? phone;

  AppUser({
    required this.userId,
    required this.email,
    required this.role,
    required this.displayName,
    required this.createdAt,
    this.lastLogin,
    this.isActive = true,
    this.isVerified = false,
    this.phone,
  });

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'email': email,
    'role': role,
    'displayName': displayName,
    'createdAt': createdAt,
    'lastLogin': lastLogin,
    'isActive': isActive,
    'isVerified': isVerified,
    'phone': phone,
  };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      userId: json['userId'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? 'customer',
      displayName: json['displayName'] ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastLogin: (json['lastLogin'] as Timestamp?)?.toDate(),
      isActive: json['isActive'] ?? true,
      isVerified: json['isVerified'] ?? false,
      phone: json['phone'],
    );
  }
}

/// Platform Analytics Model
class PlatformAnalytics {
  final int totalUsers;
  final int totalManufacturers;
  final int totalVendors;
  final int totalCustomers;
  final int totalProducts;
  final int totalOrders;
  final double totalRevenue;
  final int totalQRCodesGenerated;
  final DateTime lastUpdated;

  PlatformAnalytics({
    required this.totalUsers,
    required this.totalManufacturers,
    required this.totalVendors,
    required this.totalCustomers,
    required this.totalProducts,
    required this.totalOrders,
    required this.totalRevenue,
    required this.totalQRCodesGenerated,
    required this.lastUpdated,
  });

  Map<String, dynamic> toJson() => {
    'totalUsers': totalUsers,
    'totalManufacturers': totalManufacturers,
    'totalVendors': totalVendors,
    'totalCustomers': totalCustomers,
    'totalProducts': totalProducts,
    'totalOrders': totalOrders,
    'totalRevenue': totalRevenue,
    'totalQRCodesGenerated': totalQRCodesGenerated,
    'lastUpdated': lastUpdated,
  };

  factory PlatformAnalytics.fromJson(Map<String, dynamic> json) {
    return PlatformAnalytics(
      totalUsers: json['totalUsers'] ?? 0,
      totalManufacturers: json['totalManufacturers'] ?? 0,
      totalVendors: json['totalVendors'] ?? 0,
      totalCustomers: json['totalCustomers'] ?? 0,
      totalProducts: json['totalProducts'] ?? 0,
      totalOrders: json['totalOrders'] ?? 0,
      totalRevenue: (json['totalRevenue'] ?? 0).toDouble(),
      totalQRCodesGenerated: json['totalQRCodesGenerated'] ?? 0,
      lastUpdated: (json['lastUpdated'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

/// Admin Settings Model
class AdminSettings {
  final String settingId;
  final int defaultQRLimit;
  final int maxQRLimit;
  final bool maintenanceMode;
  final String maintenanceMessage;
  final List<String> suspendedUsers;
  final DateTime lastUpdated;
  final String updatedBy;

  AdminSettings({
    required this.settingId,
    required this.defaultQRLimit,
    required this.maxQRLimit,
    required this.maintenanceMode,
    required this.maintenanceMessage,
    required this.suspendedUsers,
    required this.lastUpdated,
    required this.updatedBy,
  });

  Map<String, dynamic> toJson() => {
    'settingId': settingId,
    'defaultQRLimit': defaultQRLimit,
    'maxQRLimit': maxQRLimit,
    'maintenanceMode': maintenanceMode,
    'maintenanceMessage': maintenanceMessage,
    'suspendedUsers': suspendedUsers,
    'lastUpdated': lastUpdated,
    'updatedBy': updatedBy,
  };

  factory AdminSettings.fromJson(Map<String, dynamic> json) {
    return AdminSettings(
      settingId: json['settingId'] ?? 'default',
      defaultQRLimit: json['defaultQRLimit'] ?? 10,
      maxQRLimit: json['maxQRLimit'] ?? 100,
      maintenanceMode: json['maintenanceMode'] ?? false,
      maintenanceMessage: json['maintenanceMessage'] ?? '',
      suspendedUsers: List<String>.from(json['suspendedUsers'] ?? []),
      lastUpdated: (json['lastUpdated'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedBy: json['updatedBy'] ?? 'system',
    );
  }
}

/// Audit Log Model - Track all admin actions
class AuditLog {
  final String logId;
  final String adminId;
  final String action; // approve_qr_request, suspend_user, etc.
  final String targetId; // user, manufacturer, etc.
  final String targetType; // manufacturer, vendor, user
  final Map<String, dynamic>? details;
  final DateTime timestamp;

  AuditLog({
    required this.logId,
    required this.adminId,
    required this.action,
    required this.targetId,
    required this.targetType,
    this.details,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'logId': logId,
    'adminId': adminId,
    'action': action,
    'targetId': targetId,
    'targetType': targetType,
    'details': details,
    'timestamp': timestamp,
  };

  factory AuditLog.fromJson(Map<String, dynamic> json) {
    return AuditLog(
      logId: json['logId'] ?? '',
      adminId: json['adminId'] ?? '',
      action: json['action'] ?? '',
      targetId: json['targetId'] ?? '',
      targetType: json['targetType'] ?? '',
      details: json['details'] as Map<String, dynamic>?,
      timestamp: (json['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
