import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/database_service.dart';
import '../models/product_model.dart';
import '../models/purity_test_model.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../widgets/data_card.dart';
import 'add_product_screen.dart';
import 'purity_test_screen.dart';
import 'vendor_customer_orders_screen.dart';
import 'manufacturer_requests_screen.dart';
import 'vendor_profile_screen.dart';
import 'generate_qr_screen.dart';

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({Key? key}) : super(key: key);

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  late AuthService _authService;
  late FirestoreService _firestoreService;
  late DatabaseService _dbService;
  
  List<ProductModel> _products = [];
  List<PurityTestModel> _recentTests = [];
  bool _isLoading = true;
  int _totalProducts = 0;
  double _qualityScore = 0.0;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _firestoreService = FirestoreService();
    _dbService = DatabaseService();
    // Load data async - don't block UI rendering
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboardData();
    });
  }

  Future<void> _loadDashboardData() async {
    try {
      final userId = _authService.currentUser?.uid ?? 'demo-user';
      
      // Initialize with defaults while loading
      setState(() {
        _totalProducts = 0;
        _qualityScore = 92.5;
        _isLoading = true;
      });

      // Load products from Firestore - filter by local_vendor
      final products = await _firestoreService.getProductsByVendor(userId);
      final localVendorProducts = products.where((p) => p.addedBy == 'local_vendor').toList();

      // Load from database only on native platforms - SQLite not available on web
      if (!kIsWeb) {
        final tests = await _dbService.getPurityTestsByVendor(userId);
        
        if (mounted) {
          setState(() {
            _products = localVendorProducts;
            _totalProducts = localVendorProducts.length;
            _recentTests = tests.take(5).toList();
            _isLoading = false;
          });
        }
      } else {
        // On web, use Firestore products and empty tests list (SQLite not available)
        if (mounted) {
          setState(() {
            _products = localVendorProducts;
            _totalProducts = localVendorProducts.length;
            _recentTests = [];
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Dashboard load error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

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
        title: const Text('Local Vendor Dashboard'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : (_selectedTabIndex == 0 
              ? _buildProductsTab() 
              : _selectedTabIndex == 1
                  ? _buildPurityTestsTab()
                  : _buildVendorToolsTab()),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() {
            _selectedTabIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2),
            label: 'Products',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.science),
            label: 'Tests',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.store),
            label: 'Vendor',
          ),
        ],
      ),
    );
  }

  Widget _buildVendorToolsTab() {
    final vendorId = _authService.firebaseAuth.currentUser?.uid ?? '';
    
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Vendor Management',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _vendorGridItem(
              title: 'Customer Orders',
              icon: Icons.people,
              color: Colors.purple,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => VendorCustomerOrdersScreen(
                      vendorId: vendorId,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _vendorGridItem(
              title: 'View Products QR',
              icon: Icons.qr_code_2,
              color: Colors.teal,
              onTap: () {
                setState(() {
                  _selectedTabIndex = 0;
                });
              },
            ),
            const SizedBox(height: 12),
            _vendorGridItem(
              title: 'Requests to Manufacturers',
              icon: Icons.send,
              color: Colors.green,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const ManufacturerRequestsScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _vendorGridItem(
              title: 'Profile',
              icon: Icons.person,
              color: Colors.purple,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const VendorProfileScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _vendorGridItem({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap to open',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductsTab() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DataCard(
                    title: 'Total Products',
                    value: _totalProducts.toString(),
                    unit: 'items',
                    icon: Icons.inventory_2_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DataCard(
                    title: 'Quality Score',
                    value: _qualityScore.toStringAsFixed(1),
                    unit: '%',
                    icon: Icons.trending_up,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Your Products',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) => const AddProductScreen(),
                          ),
                        )
                        .then((_) => _loadDashboardData());
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add Product'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _products.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.inventory_2,
                            size: 64,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No products added yet',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: _products.take(3).map((product) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.productName,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Batch: ${product.batch}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '₹${product.price}',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              GenerateQRScreen(
                                            productId: product.id,
                                            productName: product.productName,
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.qr_code_2,
                                        size: 16),
                                    label: const Text('Show QR'),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      backgroundColor:
                                          AppTheme.primaryColor,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildPurityTestsTab() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final userId = _authService.currentUser?.uid ?? 'demo';
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => PurityTestScreen(
                            vendorId: userId,
                            vendorName: 'Vendor',
                          ),
                        ),
                      ).then((_) => _loadDashboardData());
                    },
                    icon: const Icon(Icons.add_circle),
                    label: const Text('New Test'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Recent Purity Tests',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            _recentTests.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Text(
                        'No tests performed yet',
                        style: GoogleFonts.poppins(
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: _recentTests.take(5).map((test) {
                      final statusColor = test.status == PurityStatus.pure
                          ? Colors.green
                          : test.status == PurityStatus.mixed
                              ? Colors.orange
                              : Colors.red;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      test.productName,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Purity: ${test.purity.toStringAsFixed(1)}%',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  test.status.name.toUpperCase(),
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ],
        ),
      ),
    );
  }
}
