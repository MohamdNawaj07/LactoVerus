import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme.dart';
import '../../models/product_model.dart';
import '../../services/firestore_service.dart';
import 'add_product_screen.dart';
import 'manufacturer_quality_test_screen.dart';

/// Manufacturer Products Screen - Manage and view products
class ManufacturerProductsScreen extends StatefulWidget {
  final String manufacturerId;

  const ManufacturerProductsScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<ManufacturerProductsScreen> createState() => _ManufacturerProductsScreenState();
}

class _ManufacturerProductsScreenState extends State<ManufacturerProductsScreen> {
  late FirestoreService _firestoreService;
  List<ProductModel> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await _firestoreService.getProductsByManufacturer(widget.manufacturerId);
      if (mounted) {
        setState(() {
          _products = products;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading products: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'My Products',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppTheme.white,
        elevation: 0,
        foregroundColor: AppTheme.black,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? Center(
                  child: Text(
                    'No products yet',
                    style: GoogleFonts.poppins(color: AppTheme.greyDark),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadProducts,
                  child: ListView.builder(
                    itemCount: _products.length,
                    padding: const EdgeInsets.all(16),
                    itemBuilder: (context, index) {
                      final product = _products[index];
                      return _buildProductCard(product);
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ManufacturerAddProductScreen(
                manufacturerId: widget.manufacturerId,
              ),
            ),
          ).then((_) {
            // Refresh products when returning from add product screen
            _loadProducts();
          });
        },
        backgroundColor: AppTheme.primaryColor,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildProductCard(ProductModel product) {
    return GestureDetector(
      onTap: () => _showProductDetails(product),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: AppTheme.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      product.productName,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      product.productType.toString().split('.').last.toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.secondaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Batch: ${product.batch}',
                style: GoogleFonts.poppins(fontSize: 12, color: AppTheme.greyDark),
              ),
              const SizedBox(height: 4),
              Text(
                'Price: ₹${product.price.toStringAsFixed(2)}',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
              // Show purity test status if available
              if (product.hasPurityTest)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: _getPurityStatusColor(product.verificationStatus).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: _getPurityStatusColor(product.verificationStatus),
                      ),
                    ),
                    child: Text(
                      'Purity: ${product.verificationStatus}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _getPurityStatusColor(product.verificationStatus),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'QR: ${product.qrCode.substring(0, 8)}...',
                    style: GoogleFonts.poppins(fontSize: 10, color: AppTheme.greyMedium),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.science),
                        iconSize: 18,
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        tooltip: 'Quality Test',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ManufacturerQualityTestScreen(
                                manufacturerId: widget.manufacturerId,
                                manufacturerName: 'Manufacturer',
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.qr_code_2),
                        iconSize: 18,
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        onPressed: () {
                          _showProductDetails(product);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit),
                        iconSize: 18,
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Edit feature coming soon')),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        iconSize: 18,
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        color: Colors.red,
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Delete feature coming soon')),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Show detailed product information with QR code
  void _showProductDetails(ProductModel product) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          product.productName,
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // QR Code
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: QrImageView(
                    data: product.qrCode,
                    size: 200.0,
                    errorStateBuilder: (cxt, err) {
                      return Container(
                        color: Colors.grey.shade100,
                        child: const Center(
                          child: Text('Invalid QR'),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Product Details
              _DetailWidget('Batch', product.batch),
              _DetailWidget('Type', product.productType.toString().split('.').last),
              _DetailWidget('Price', '₹${product.price.toStringAsFixed(2)}'),
              _DetailWidget(
                'Manufacturing Date',
                _formatDate(product.manufacturingDate),
              ),
              
              // Purity Test Data if available
              if (product.hasPurityTest) ...[
                const SizedBox(height: 16),
                Divider(),
                const SizedBox(height: 8),
                Text(
                  'Purity Test Results',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getPurityStatusColor(product.verificationStatus).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status: ${product.verificationStatus}',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: _getPurityStatusColor(product.verificationStatus),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _DetailWidget('pH Level', product.ph?.toStringAsFixed(2) ?? 'N/A'),
                      _DetailWidget('TDS (mg/L)', product.tds?.toStringAsFixed(2) ?? 'N/A'),
                      _DetailWidget('Temperature', '${product.temperature?.toStringAsFixed(2) ?? 'N/A'} °C'),
                      _DetailWidget('Fat Content', '${product.fat?.toStringAsFixed(2) ?? 'N/A'} %'),
                      if (product.sensorTestDate != null)
                        _DetailWidget(
                          'Test Date',
                          _formatDate(product.sensorTestDate!),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Get color for purity status
  Color _getPurityStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'fresh':
        return Colors.green;
      case 'good':
        return Colors.blue;
      case 'fair':
        return Colors.orange;
      case 'spoiled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Format date to string
  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

/// Detail Widget for product information
class _DetailWidget extends StatelessWidget {
  final String label;
  final String value;

  const _DetailWidget(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
