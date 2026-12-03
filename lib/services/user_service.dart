import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';

/// Model for User Profile with Role-based structure
class UserProfile {
  final String uid;
  final String email;
  final String fullName;
  final String role; // customer, local_vendor, distributor, manufacturer, admin
  final String? phone;
  final String? address;
  final String? city;
  final String? state;
  final String? pinCode;
  final bool isActive;
  final bool isApproved;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserProfile({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.role,
    this.phone,
    this.address,
    this.city,
    this.state,
    this.pinCode,
    required this.isActive,
    this.isApproved = true,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Convert to JSON for Firestore
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'fullName': fullName,
      'role': role,
      'phone': phone,
      'address': address,
      'city': city,
      'state': state,
      'pinCode': pinCode,
      'isActive': isActive,
      'isApproved': isApproved,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  /// Convert from JSON (Firestore document)
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      uid: json['uid'] ?? '',
      email: json['email'] ?? '',
      fullName: json['fullName'] ?? '',
      role: json['role'] ?? AppConstants.roleCustomer,
      phone: json['phone'],
      address: json['address'],
      city: json['city'],
      state: json['state'],
      pinCode: json['pinCode'],
      isActive: json['isActive'] ?? true,
      isApproved: json['isApproved'] ?? true,
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (json['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

/// Service for managing user profiles across all roles
class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Save user profile to appropriate collection based on role
  Future<void> saveUserProfile(UserProfile userProfile) async {
    try {
      // Save to users collection (master)
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userProfile.uid)
          .set(userProfile.toJson());

      // Also save to role-specific collection
      String collectionName = _getCollectionByRole(userProfile.role);
      await _firestore
          .collection(collectionName)
          .doc(userProfile.uid)
          .set(userProfile.toJson());
    } catch (e) {
      throw 'Failed to save user profile: ${e.toString()}';
    }
  }

  /// Get user profile by UID
  Future<UserProfile?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .get();

      if (doc.exists) {
        return UserProfile.fromJson(doc.data()!);
      }
      return null;
    } catch (e) {
      throw 'Failed to fetch user profile: ${e.toString()}';
    }
  }

  /// Get all users by role
  Future<List<UserProfile>> getUsersByRole(String role) async {
    try {
      final collection = _getCollectionByRole(role);
      final snapshot = await _firestore
          .collection(collection)
          .where('role', isEqualTo: role)
          .where('isActive', isEqualTo: true)
          .get();

      return snapshot.docs
          .map((doc) => UserProfile.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw 'Failed to fetch users by role: ${e.toString()}';
    }
  }

  /// Update user profile
  Future<void> updateUserProfile(UserProfile userProfile) async {
    try {
      final updateData = {
        'fullName': userProfile.fullName,
        'phone': userProfile.phone,
        'address': userProfile.address,
        'city': userProfile.city,
        'state': userProfile.state,
        'pinCode': userProfile.pinCode,
        'isActive': userProfile.isActive,
        'updatedAt': Timestamp.now(),
      };

      // Update in users collection
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userProfile.uid)
          .update(updateData);

      // Update in role-specific collection
      String collectionName = _getCollectionByRole(userProfile.role);
      await _firestore
          .collection(collectionName)
          .doc(userProfile.uid)
          .update(updateData);
    } catch (e) {
      throw 'Failed to update user profile: ${e.toString()}';
    }
  }

  /// Deactivate user account
  Future<void> deactivateUser(String uid) async {
    try {
      final userProfile = await getUserProfile(uid);
      if (userProfile != null) {
        await _firestore
            .collection(AppConstants.usersCollection)
            .doc(uid)
            .update({'isActive': false, 'updatedAt': Timestamp.now()});

        String collectionName = _getCollectionByRole(userProfile.role);
        await _firestore
            .collection(collectionName)
            .doc(uid)
            .update({'isActive': false, 'updatedAt': Timestamp.now()});
      }
    } catch (e) {
      throw 'Failed to deactivate user: ${e.toString()}';
    }
  }

  /// Get collection name based on user role
  String _getCollectionByRole(String role) {
    switch (role) {
      case AppConstants.roleCustomer:
        return AppConstants.customersCollection;
      case AppConstants.roleLocalVendor:
        return AppConstants.localVendorsCollection;
      case AppConstants.roleDistributor:
        return AppConstants.distributorsCollection;
      case AppConstants.roleManufacturer:
        return AppConstants.manufacturersCollection;
      default:
        return AppConstants.customersCollection;
    }
  }

  /// Get all active users across all roles
  Future<List<UserProfile>> getAllActiveUsers() async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .where('isActive', isEqualTo: true)
          .get();

      return snapshot.docs
          .map((doc) => UserProfile.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw 'Failed to fetch all users: ${e.toString()}';
    }
  }

  /// Get user statistics by role
  Future<Map<String, int>> getUserStatsByRole() async {
    try {
      final stats = <String, int>{};

      final roles = [
        AppConstants.roleCustomer,
        AppConstants.roleLocalVendor,
        AppConstants.roleDistributor,
        AppConstants.roleManufacturer,
      ];

      for (String role in roles) {
        final collection = _getCollectionByRole(role);
        final count = await _firestore
            .collection(collection)
            .where('role', isEqualTo: role)
            .where('isActive', isEqualTo: true)
            .count()
            .get();

        stats[role] = count.count ?? 0;
      }

      return stats;
    } catch (e) {
      throw 'Failed to fetch user statistics: ${e.toString()}';
    }
  }
}
