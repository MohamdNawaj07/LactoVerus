import 'package:flutter/material.dart';
import 'screens/manufacturer_products_screen.dart';
import 'screens/manufacturer_vendor_requests_screen.dart';
import 'screens/manufacturer_approved_requests_screen.dart';
import 'screens/manufacturer_orders_screen.dart';
import 'screens/manufacturer_profile_screen.dart';
import 'screens/manufacturer_qr_codes_screen.dart';
import 'screens/manufacturer_quality_test_screen.dart';

class ManufacturerDashboard extends StatefulWidget {
  final String manufacturerId;
  final String userEmail;

  const ManufacturerDashboard({
    Key? key,
    required this.manufacturerId,
    required this.userEmail,
  }) : super(key: key);

  @override
  State<ManufacturerDashboard> createState() => _ManufacturerDashboardState();
}

class _ManufacturerDashboardState extends State<ManufacturerDashboard> {
  int _selectedIndex = 0;

  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      ManufacturerProductsScreen(manufacturerId: widget.manufacturerId),
      ManufacturerQualityTestScreen(
        manufacturerId: widget.manufacturerId,
        manufacturerName: widget.userEmail.split('@')[0],
      ),
      ManufacturerVendorRequestsScreen(manufacturerId: widget.manufacturerId),
      ManufacturerApprovedRequestsScreen(manufacturerId: widget.manufacturerId),
      ManufacturerOrdersScreen(manufacturerId: widget.manufacturerId),
      ManufacturerQRCodesScreen(manufacturerId: widget.manufacturerId),
      ManufacturerProfileScreen(
        manufacturerId: widget.manufacturerId,
        userEmail: widget.userEmail,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _screens[_selectedIndex],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory),
            label: 'Products',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.science),
            label: 'Quality Test',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.request_quote),
            label: 'Requests',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.local_shipping),
            label: 'Approved',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_bag),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.qr_code_2),
            label: 'QR',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
