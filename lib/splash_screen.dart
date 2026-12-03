import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/theme.dart';
import 'core/constants.dart';
import 'services/auth_service.dart';
import 'auth/login_screen.dart';
import 'owner/owner_dashboard.dart';
import 'manufacturer/manufacturer_dashboard.dart';
import 'admin/admin_dashboard.dart';
import 'distributor/distributor_dashboard.dart';
import 'customer/scan_qr_screen.dart';

/// Splash Screen - Initial screen shown when app starts
class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late AuthService _authService;

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _navigateBasedOnAuth();
  }

  /// Navigate to appropriate screen based on authentication status
  Future<void> _navigateBasedOnAuth() async {
    // Wait for 2 seconds to show splash screen
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    try {
      // Check if user is logged in
      final user = _authService.currentUser;
      debugPrint('🔍 Current user: ${user?.email}');

      if (user == null) {
        // No user logged in - go to login screen
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
      } else {
        // User is logged in - get their role and navigate accordingly
        try {
          final role = await _authService.getUserRole();
          debugPrint('👤 User role: $role');

          if (!mounted) return;

          if (role == AppConstants.roleLocalVendor) {
            Navigator.of(context).pushReplacementNamed('/owner-dashboard');
          } else if (role == AppConstants.roleAdmin) {
            Navigator.of(context).pushReplacementNamed('/admin-dashboard');
          } else if (role == AppConstants.roleManufacturer) {
            Navigator.of(context).pushReplacementNamed('/manufacturer-dashboard');
          } else if (role == AppConstants.roleDistributor) {
            Navigator.of(context).pushReplacementNamed('/distributor-dashboard');
          } else {
            // Default to customer
            Navigator.of(context).pushReplacementNamed('/customer-home');
          }
        } catch (e) {
          debugPrint('❌ Error getting user role: $e');
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/login');
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Fatal error in navigation: $e');
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App Logo or Icon
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: AppTheme.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.local_drink,
                size: 60,
                color: AppTheme.white,
              ),
            ),
            const SizedBox(height: 32),

            // App Name
            Text(
              AppConstants.appName,
              style: GoogleFonts.poppins(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: AppTheme.white,
              ),
            ),
            const SizedBox(height: 8),

            // App Tagline
            Text(
              'Dairy Quality Tracking System',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: AppTheme.white.withOpacity(0.8),
              ),
            ),
            const SizedBox(height: 48),

            // Loading Indicator
            SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppTheme.white.withOpacity(0.7),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
