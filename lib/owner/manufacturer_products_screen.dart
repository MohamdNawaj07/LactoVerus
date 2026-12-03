import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/manufacturer_product_model.dart';
import '../services/firestore_service.dart';
import '../services/database_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';
import '../core/constants.dart';

class ManufacturerProductsScreen extends StatefulWidget {
  const ManufacturerProductsScreen({Key? key}) : super(key: key);

  @override
  State<ManufacturerProductsScreen> createState() => _ManufacturerProductsScreenState();
}

class _ManufacturerProductsScreenState extends State<ManufacturerProductsScreen> {
  late FirestoreService _firestoreService;
  late DatabaseService _databaseService;
  late AuthService _authService;
  List<ManufacturerProduct> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _databaseService = DatabaseService();
    _authService = AuthService();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final manufacturerId = _authService.currentUser?.uid ?? 'demo';
      final productMaps = await _firestoreService.getManufacturerProducts(manufacturerId);
      
      final products = productMaps
          .map((p) => ManufacturerProduct.fromJson(p))
          .toList();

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

  Future<void> _addProduct() async {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController descController = TextEditingController();
    final TextEditingController priceController = TextEditingController();
    final TextEditingController batchController = TextEditingController();
    final TextEditingController categoryController = TextEditingController();
    final TextEditingController qtyController = TextEditingController();
    DateTime? mfgDate;
    DateTime? expDate;
    bool isCertified = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Add Product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Product Name')),
                const SizedBox(height: 12),
                TextField(controller: descController, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 12),
                TextField(controller: priceController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₹)')),
                const SizedBox(height: 12),
                TextField(controller: batchController, decoration: const InputDecoration(labelText: 'Batch Number')),
                const SizedBox(height: 12),
                TextField(controller: categoryController, decoration: const InputDecoration(labelText: 'Category')),
                const SizedBox(height: 12),
                TextField(controller: qtyController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (date != null) {
                            setState(() => mfgDate = date);
                          }
                        },
                        child: Text(mfgDate == null ? 'Mfg Date' : mfgDate.toString().split(' ')[0]),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now().add(const Duration(days: 365)),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 1095)),
                          );
                          if (date != null) {
                            setState(() => expDate = date);
                          }
                        },
                        child: Text(expDate == null ? 'Exp Date' : expDate.toString().split(' ')[0]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  title: const Text('Is Certified'),
                  value: isCertified,
                  onChanged: (value) {
                    setState(() => isCertified = value ?? false);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty || mfgDate == null || expDate == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please fill all required fields')),
                  );
                  return;
                }

                final manufacturerId = _authService.currentUser?.uid ?? 'demo';
                final productId = const Uuid().v4();

                final product = ManufacturerProduct(
                  productId: productId,
                  manufacturerId: manufacturerId,
                  productName: nameController.text,
                  description: descController.text,
                  price: double.tryParse(priceController.text) ?? 0,
                  batch: batchController.text,
                  manufacturingDate: mfgDate!,
                  expiryDate: expDate!,
                  quantity: int.tryParse(qtyController.text) ?? 0,
                  category: categoryController.text,
                  isCertified: isCertified,
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                );

                try {
                  await _firestoreService.addManufacturerProduct(product.toJson());
                  _loadProducts();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Product added successfully!')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateSecureQR(ManufacturerProduct product) async {
    final manufacturerId = _authService.currentUser?.uid ?? 'demo';
    
    try {
      // Check if user can generate more QR codes
      final canGenerate = await _firestoreService.canGenerateMoreQRCode(manufacturerId, AppConstants.roleManufacturer);
      
      if (!canGenerate) {
        final limit = await _firestoreService.getQRLimitForUser(manufacturerId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('QR Generation Limit Reached! Your limit is $limit QR codes. Contact admin to increase.'),
              duration: const Duration(seconds: 4),
              backgroundColor: AppTheme.spoiledColor,
            ),
          );
        }
        return;
      }

      // Generate secure QR with unique ID
      final qrId = const Uuid().v4();
      
      // Store the hash for verification, but encode the QR ID in the QR code itself
      final qrDataHash = SecureQRCode.generateQRDataHash(
        productId: product.productId,
        manufacturerId: product.manufacturerId,
        batch: product.batch,
      );

      final qrCode = {
        'qrId': qrId,
        'productId': product.productId,
        'manufacturerId': product.manufacturerId,
        'productName': product.productName,
        'batch': product.batch,
        'qrDataHash': qrDataHash,
        'qrString': qrId,  // Store the QR ID as the QR string
        'hashVersion': 1,
        'generatedAt': DateTime.now(),
        'isVerified': false,
        'verificationNotes': null,
        'createdAt': DateTime.now(),
      };

      try {
        await _firestoreService.addSecureQRCode(qrCode);
        await _databaseService.addSecureQRCode(qrCode);

        // Get remaining count
        final remaining = await _firestoreService.getRemainingQRCodeCount(manufacturerId, AppConstants.roleManufacturer);
        final qrCount = await _firestoreService.getManufacturerQRCodeCount(manufacturerId);
        final limit = await _firestoreService.getQRLimitForUser(manufacturerId);

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('QR Code Generated'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                QrImageView(
                  data: qrString,
                  size: 200.0,
                ),
                const SizedBox(height: 16),
                Text('Product: ${product.productName}', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                Text('Batch: ${product.batch}', style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 8),
                Text('Hash: ${qrDataHash.substring(0, 16)}...', style: GoogleFonts.poppins(fontSize: 11, color: Colors.blue)),
                const SizedBox(height: 12),
                Text('QR Count: $qrCount/$limit', style: GoogleFonts.poppins(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold)),
                Text('Remaining: $remaining', style: GoogleFonts.poppins(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Secure QR code generated and stored!')),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating QR: $e')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products Management'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.inventory_2, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text('No products added', style: GoogleFonts.poppins(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _products.length,
                  itemBuilder: (context, index) {
                    final product = _products[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        product.productName,
                                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Batch: ${product.batch}',
                                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '₹${product.price.toStringAsFixed(0)}',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Chip(label: Text('Qty: ${product.quantity}')),
                                const SizedBox(width: 8),
                                if (product.isCertified)
                                  Chip(
                                    label: const Text('Certified'),
                                    backgroundColor: Colors.green.withOpacity(0.2),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              onPressed: () => _generateSecureQR(product),
                              icon: const Icon(Icons.qr_code2),
                              label: const Text('Generate QR'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addProduct,
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
    );
  }
}
