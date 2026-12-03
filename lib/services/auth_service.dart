import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';
import 'user_service.dart';

/// Service for handling Firebase Authentication
class AuthService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final UserService _userService = UserService();

  /// Get FirebaseAuth instance
  FirebaseAuth get firebaseAuth => _firebaseAuth;

  /// Get current user
  User? get currentUser => _firebaseAuth.currentUser;

  /// Check if user is logged in
  bool get isLoggedIn => _firebaseAuth.currentUser != null;

  /// Register user with email and password
  /// Returns: User credentials on success, throws exception on failure
  Future<UserCredential> register({
    required String email,
    required String password,
    required String fullName,
    required String role, // customer, local_vendor, distributor, manufacturer, admin
    String? phone,
    String? address,
    String? city,
    String? state,
    String? pinCode,
  }) async {
    try {
      // Validate role
      _validateRole(role);

      // Create user in Firebase Auth
      UserCredential userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Create UserProfile
      final userProfile = UserProfile(
        uid: userCredential.user!.uid,
        email: email,
        fullName: fullName,
        role: role,
        phone: phone,
        address: address,
        city: city,
        state: state,
        pinCode: pinCode,
        isActive: role == 'customer' || role == 'local_vendor', // Other roles need approval
        isApproved: role == 'customer' || role == 'local_vendor', // Other roles need approval
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save user profile using UserService
      await _userService.saveUserProfile(userProfile);

      // Save role to local storage
      await _saveUserRole(role);

      // Send email verification
      await _sendEmailVerification(userCredential.user!);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Validate role is in allowed list
  void _validateRole(String role) {
    const validRoles = [
      'admin',
      'manufacturer',
      'distributor',
      'local_vendor',
      'customer',
    ];
    if (!validRoles.contains(role)) {
      throw 'Invalid role: $role';
    }
  }

  /// Login user with email and password
  /// Returns: User credentials on success, throws exception on failure
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Fetch and save user role
      final userDoc = await _firestore.collection(AppConstants.usersCollection).doc(userCredential.user!.uid).get();
      final role = userDoc.data()?['role'] ?? AppConstants.roleCustomer;
      await _saveUserRole(role);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Logout user
  Future<void> logout() async {
    try {
      await _firebaseAuth.signOut();
      await _clearLocalData();
    } catch (e) {
      throw 'Logout failed: ${e.toString()}';
    }
  }

  /// Get user role from local storage
  Future<String> getUserRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(AppConstants.spUserRole) ?? AppConstants.roleCustomer;
    } catch (e) {
      return AppConstants.roleCustomer;
    }
  }

  /// Get user data from Firestore
  Future<Map<String, dynamic>?> getUserData(String uid) async {
    try {
      final doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
      return doc.data();
    } catch (e) {
      throw 'Failed to fetch user data: ${e.toString()}';
    }
  }

  /// Update user profile
  Future<void> updateUserProfile({
    required String uid,
    String? fullName,
    String? phoneNumber,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'updatedAt': Timestamp.now(),
      };

      if (fullName != null) {
        updateData['fullName'] = fullName;
      }
      if (phoneNumber != null) {
        updateData['phoneNumber'] = phoneNumber;
      }

      await _firestore.collection(AppConstants.usersCollection).doc(uid).update(updateData);
    } catch (e) {
      throw 'Failed to update profile: ${e.toString()}';
    }
  }

  /// Reset password
  Future<void> resetPassword(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Save user role to local storage
  Future<void> _saveUserRole(String role) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.spUserRole, role);
    } catch (e) {
      print('Error saving role: $e');
    }
  }

  /// Clear local data on logout
  Future<void> _clearLocalData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConstants.spUserRole);
      await prefs.remove(AppConstants.spUserId);
      await prefs.remove(AppConstants.spToken);
    } catch (e) {
      print('Error clearing local data: $e');
    }
  }

  /// Send email verification to user
  Future<void> _sendEmailVerification(User user) async {
    try {
      if (!user.emailVerified) {
        await user.sendEmailVerification();
      }
    } catch (e) {
      print('Error sending email verification: $e');
      // Don't throw - email verification is optional for now
    }
  }

  /// Seed admin user (for initialization)
  /// Only use during app setup
  Future<void> seedAdminUser() async {
    try {
      const adminEmail = 'admin@dairy.com';
      const adminPassword = 'Admin@123456';

      // Check if admin already exists
      try {
        await _firebaseAuth.signInWithEmailAndPassword(
          email: adminEmail,
          password: adminPassword,
        );
        print('Admin user already exists');
        await logout();
        return;
      } catch (e) {
        // Admin doesn't exist, continue creating
      }

      // Create admin user
      await register(
        email: adminEmail,
        password: adminPassword,
        fullName: 'System Administrator',
        role: 'admin',
        phone: '+91-0000000000',
        address: 'Admin Office',
        city: 'System',
        state: 'System',
        pinCode: '000000',
      );

      await logout();
      print('Admin user created successfully');
    } catch (e) {
      print('Error seeding admin user: $e');
    }
  }

  /// Handle Firebase Auth exceptions and return user-friendly messages
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'User account has been disabled.';
      case 'user-not-found':
        return 'No user found for that email.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'network-request-failed':
        return 'Network error. Please check your connection.';
      default:
        return 'Authentication error: ${e.message}';
    }
  }
}
