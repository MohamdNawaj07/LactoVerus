import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'core/theme.dart';
import 'core/constants.dart';
import 'services/auth_service.dart';
import 'splash_screen.dart';
import 'auth/login_screen.dart';
import 'auth/register_screen.dart';
import 'owner/owner_dashboard.dart';
import 'manufacturer/manufacturer_dashboard.dart';
import 'admin/admin_dashboard.dart';
import 'distributor/distributor_dashboard.dart';
import 'customer/scan_qr_screen.dart';
import 'customer/products_list_screen.dart';
import 'customer/cart_screen.dart';
import 'customer/order_tracking_screen.dart';
import 'owner/vendor_customer_orders_screen.dart';
import 'bluetooth/bluetooth_terminal.dart';
import 'bluetooth/bluetooth_terminal.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with error handling
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('✅ Firebase initialized successfully');
  } catch (e) {
    debugPrint('❌ Firebase initialization error: $e');
  }

  runApp(const DairyAuthApp());
}

/// Main Application Widget
class DairyAuthApp extends StatelessWidget {
  const DairyAuthApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      theme: AppTheme.lightTheme(),
      debugShowCheckedModeBanner: false,
      home: const SplashScreen(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/owner-dashboard': (context) => const OwnerDashboard(),
        '/manufacturer-dashboard': (context) => const ManufacturerDashboardWrapper(),
        '/admin-dashboard': (context) => const AdminDashboard(adminId: '', userEmail: ''),
        '/distributor-dashboard': (context) => const DistributorDashboard(),
        '/customer-home': (context) => const CustomerHome(),
        '/bluetooth': (context) => const BluetoothTerminalScreen(),
        '/order-tracking': (context) => const CustomerOrderTrackingScreen(),
      },
    );
  }
}

/// Manufacturer Dashboard Wrapper - Gets current user ID dynamically
class ManufacturerDashboardWrapper extends StatelessWidget {
  const ManufacturerDashboardWrapper({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final userId = authService.currentUser?.uid ?? '';
    final userEmail = authService.currentUser?.email ?? '';

    if (userId.isEmpty) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text('User not authenticated'),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pushReplacementNamed('/login'),
                child: const Text('Go to Login'),
              ),
            ],
          ),
        ),
      );
    }

    return ManufacturerDashboard(
      manufacturerId: userId,
      userEmail: userEmail,
    );
  }
}

/// Customer Home Screen - Entry point for customers

class CustomerHome extends StatefulWidget {
  const CustomerHome({Key? key}) : super(key: key);

  @override
  State<CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends State<CustomerHome> {
  late AuthService _authService;

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
  }

  /// Logout user
  Future<void> _handleLogout() async {
    try {
      await _authService.logout();
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logout error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dairy Auth - Verification'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Welcome message
              const Icon(
                Icons.verified_user,
                size: 80,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 24),
              Text(
                'Dairy Products Portal',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Browse products, verify authenticity via QR codes, and manage your shopping cart.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.greyDark,
                ),
              ),
              const SizedBox(height: 48),

              // Scan QR Code button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const ScanQRScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR Code'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.freshColor,
                    foregroundColor: AppTheme.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // View Cart button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const CartScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.shopping_cart),
                  label: const Text('View Cart'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: AppTheme.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Track Orders button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushNamed('/order-tracking');
                  },
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('Track My Orders'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: AppTheme.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),


              const SizedBox(height: 12),

              // Bluetooth Sensor Data button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const BluetoothTerminalScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.bluetooth),
                  label: const Text('Live Sensor Data (Bluetooth)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade600,
                    foregroundColor: AppTheme.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
