import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/firestore_service.dart';
import '../../services/auth_service.dart';
import '../../models/product_model.dart';
import '../../models/manufacturer_product_model.dart';
import '../../core/theme.dart';
import '../../core/constants.dart';

/// Add Product Screen for Manufacturers - allows manufacturers to add new products
class ManufacturerAddProductScreen extends StatefulWidget {
  final String manufacturerId;

  const ManufacturerAddProductScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<ManufacturerAddProductScreen> createState() =>
      _ManufacturerAddProductScreenState();
}

class _ManufacturerAddProductScreenState
    extends State<ManufacturerAddProductScreen> {
  late AuthService _authService;
  late FirestoreService _firestoreService;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _batchController = TextEditingController();
  final _priceController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  // Purity testing controllers
  late TextEditingController _phController;
  late TextEditingController _tdsController;
  late TextEditingController _temperatureController;
  late TextEditingController _fatController;

  DateTime? _selectedDate;
  DateTime? _expiryDate;
  bool _isLoading = false;
  String _selectedProductType = 'milk';
  
  // Sensor data state
  double? _ph;
  double? _tds;
  double? _temperature;
  double? _fat;
  String? _verificationStatus;
  bool _hasPurityTest = false;

  final List<Map<String, String>> _productTypes = [
    {'label': 'Milk', 'value': 'milk'},
    {'label': 'Paneer', 'value': 'paneer'},
    {'label': 'Ghee', 'value': 'ghee'},
    {'label': 'Yogurt', 'value': 'yogurt'},
    {'label': 'Cheese', 'value': 'cheese'},
  ];

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _firestoreService = FirestoreService();
    _selectedDate = DateTime.now();
    _phController = TextEditingController();
    _tdsController = TextEditingController();
    _temperatureController = TextEditingController();
    _fatController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _batchController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _phController.dispose();
    _tdsController.dispose();
    _temperatureController.dispose();
    _fatController.dispose();
    super.dispose();
  }

  /// Handle product addition
  Future<void> _addProduct() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select manufacturing date')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final userId = _authService.currentUser?.uid;
      if (userId == null) throw 'User not authenticated';

      // Check QR generation limit
      final remaining =
          await _firestoreService.getRemainingQRCodeCount(userId, AppConstants.roleManufacturer);

      if (remaining <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'QR Generation Limit Reached! Contact admin to increase limit.'),
              backgroundColor: AppTheme.spoiledColor,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        setState(() => _isLoading = false);
        return;
      }

      // Generate unique product ID
      const uuid = Uuid();
      final productId = uuid.v4();

      // Validate expiry date
      if (_expiryDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please set expiry date')),
        );
        setState(() => _isLoading = false);
        return;
      }

      // Create product model
      final product = ProductModel(
        id: productId,
        ownerId: userId,
        productName: _nameController.text.trim(),
        batch: _batchController.text.trim(),
        manufacturingDate: _selectedDate!,
        price: double.parse(_priceController.text.trim()),
        qrCode: productId,
        productType: _getProductType(_selectedProductType),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        addedBy: 'manufacturer',
        createdBy: userId,
        // Add sensor data if purity test was conducted
        ph: _hasPurityTest ? _ph : null,
        tds: _hasPurityTest ? _tds : null,
        temperature: _hasPurityTest ? _temperature : null,
        fat: _hasPurityTest ? _fat : null,
        verificationStatus: _hasPurityTest ? _verificationStatus : null,
        sensorTestDate: _hasPurityTest ? DateTime.now() : null,
      );

      // Save to Firestore
      debugPrint('📝 Saving product: $productId');
      await _firestoreService.addProduct(product);
      debugPrint('✅ Product saved successfully');

      // Generate secure QR code with unique ID
      final qrId = uuid.v4();
      debugPrint('🔐 Generated QR ID: $qrId');
      
      // Store the hash for verification, but encode the QR ID in the QR code itself
      final qrDataHash = SecureQRCode.generateQRDataHash(
        productId: productId,
        manufacturerId: userId,
        batch: _batchController.text.trim(),
      );
      debugPrint('🔢 Generated QR Data Hash: $qrDataHash');

      final qrCode = {
        'qrId': qrId,
        'productId': productId,
        'manufacturerId': userId,
        'productName': _nameController.text.trim(),
        'batch': _batchController.text.trim(),
        'productType': _selectedProductType,
        'price': double.parse(_priceController.text.trim()),
        'description': _descriptionController.text.trim(),
        'qrDataHash': qrDataHash,
        'qrString': qrId,  // Store the QR ID as the QR string
        'hashVersion': 1,
        'generatedAt': DateTime.now(),
        'manufacturingDate': _selectedDate,
        'expiryDate': _expiryDate,
        'isVerified': false,
        'verificationNotes': null,
        'createdAt': DateTime.now(),
      };

      // Save secure QR code to Firestore with error handling
      debugPrint('💾 Saving secure QR code to Firestore...');
      try {
        await _firestoreService.addSecureQRCode(qrCode);
        debugPrint('✅ Secure QR code saved to Firestore');
        
        // Verify it was actually saved
        final savedQRData = await _firestoreService.getSecureQRCodeById(qrId);
        if (savedQRData == null) {
          throw 'QR code was not found in Firestore after save. Please try again.';
        }
        debugPrint('✅ QR code verified in Firestore');
      } catch (firestoreError) {
        debugPrint('❌ Failed to save QR code to Firestore: $firestoreError');
        throw 'Failed to save QR code to Firestore: $firestoreError';
      }

      if (mounted) {
        // Get updated counts
        final limit = await _firestoreService.getQRLimitForUser(userId);
        final remainingAfter = remaining - 1;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '✅ Product added! Remaining QR codes: $remainingAfter'),
            backgroundColor: AppTheme.freshColor,
          ),
        );

        // Show QR code with QR ID
        _showQRCodeDialog(
          productId: productId,
          productName: _nameController.text.trim(),
          qrString: qrId,  // Pass the QR ID, not the hash
          qrDataHash: qrDataHash,
          batch: _batchController.text.trim(),
          limit: limit,
          remaining: remainingAfter,
        );
      }
    } catch (e) {
      debugPrint('❌ Error in _addProduct: ${e.toString()}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Error: ${e.toString()}'),
            backgroundColor: AppTheme.spoiledColor,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Show QR code dialog with secure hash
  void _showQRCodeDialog({
    required String productId,
    required String productName,
    required String qrString,
    required String qrDataHash,
    required String batch,
    required int limit,
    required int remaining,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('QR Code Generated Successfully'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrImageView(
                  data: qrString,
                  size: 220.0,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                productName,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Text(
                'Batch: $batch',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Security Hash:',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade900.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        children: [
                          Text(
                            qrDataHash.substring(0, 24),
                            style: TextStyle(
                              fontSize: 9,
                              fontFamily: 'monospace',
                              color: Colors.blue.shade900,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            qrDataHash.substring(24, 48),
                            style: TextStyle(
                              fontSize: 9,
                              fontFamily: 'monospace',
                              color: Colors.blue.shade900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    children: [
                      Text(
                        '$remaining',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                      Text(
                        'Remaining',
                        style: GoogleFonts.poppins(fontSize: 10),
                      ),
                    ],
                  ),
                  Container(
                    height: 40,
                    width: 1,
                    color: Colors.grey[300],
                  ),
                  Column(
                    children: [
                      Text(
                        '$limit',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      Text(
                        'Total Limit',
                        style: GoogleFonts.poppins(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Clear form for next product
              _nameController.clear();
              _batchController.clear();
              _priceController.clear();
              _descriptionController.clear();
              setState(() => _selectedDate = DateTime.now());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
            ),
            child: const Text('Add Another Product'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey[400],
            ),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  /// Calculate shelf life based on product type (in days)
  int _getShelfLifeDays(String productType) {
    switch (productType.toLowerCase()) {
      case 'milk':
        return 7; // 7 days
      case 'yogurt':
        return 14; // 14 days
      case 'paneer':
        return 10; // 10 days
      case 'ghee':
        return 365; // 1 year
      case 'cheese':
        return 180; // 6 months
      default:
        return 7;
    }
  }

  /// Auto-calculate expiry date based on manufacturing date and product type
  DateTime _calculateExpiryDate(DateTime manufacturingDate, String productType) {
    return manufacturingDate.add(Duration(days: _getShelfLifeDays(productType)));
  }

  /// Date picker for manufacturing date
  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.freshColor,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        // Auto-calculate expiry date
        _expiryDate = _calculateExpiryDate(picked, _selectedProductType);
      });
    }
  }

  /// Date picker for expiry date (manual override)
  Future<void> _selectExpiryDate() async {
    final minDate = _selectedDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? minDate.add(Duration(days: _getShelfLifeDays(_selectedProductType))),
      firstDate: minDate,
      lastDate: DateTime.now().add(const Duration(days: 1095)), // 3 years
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.blue[600] ?? Colors.blue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _expiryDate) {
      setState(() {
        _expiryDate = picked;
      });
    }
  }

  /// Convert product type string to enum
  ProductType _getProductType(String type) {
    switch (type) {
      case 'paneer':
        return ProductType.paneer;
      case 'ghee':
        return ProductType.ghee;
      case 'yogurt':
        return ProductType.yogurt;
      case 'cheese':
        return ProductType.cheese;
      default:
        return ProductType.milk;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Product'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section Header
                Text(
                  'Product Information',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.black,
                  ),
                ),
                const SizedBox(height: 16),

                // Product Name
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Product Name',
                    prefixIcon: const Icon(Icons.inventory_2_outlined),
                    hintText: 'e.g., Milk, Paneer, Ghee',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Product name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Product Type Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedProductType,
                  decoration: InputDecoration(
                    labelText: 'Product Type',
                    prefixIcon: const Icon(Icons.category_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items: _productTypes
                      .map((type) => DropdownMenuItem<String>(
                            value: type['value'],
                            child: Text(type['label'] ?? ''),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setState(() => _selectedProductType = value ?? 'milk');
                  },
                ),
                const SizedBox(height: 16),

                // Batch Number
                TextFormField(
                  controller: _batchController,
                  decoration: InputDecoration(
                    labelText: 'Batch Number',
                    prefixIcon: const Icon(Icons.tag_outlined),
                    hintText: 'Enter batch number',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Batch number is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Price
                TextFormField(
                  controller: _priceController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Price (₹)',
                    prefixIcon: const Icon(Icons.currency_rupee),
                    hintText: 'Enter price per unit',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Price is required';
                    }
                    if (double.tryParse(value) == null) {
                      return 'Please enter a valid price';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Manufacturing Date
                TextFormField(
                  readOnly: true,
                  decoration: InputDecoration(
                    labelText: 'Manufacturing Date',
                    prefixIcon: const Icon(Icons.calendar_today),
                    hintText: _selectedDate != null
                        ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                        : 'Select date',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onTap: _selectDate,
                ),
                const SizedBox(height: 16),

                // Expiry Date (Auto-calculated)
                TextFormField(
                  readOnly: true,
                  decoration: InputDecoration(
                    labelText: 'Expiry Date (Auto-calculated)',
                    prefixIcon: const Icon(Icons.calendar_month),
                    suffixIcon: _expiryDate != null 
                        ? IconButton(
                            icon: const Icon(Icons.edit, size: 18),
                            tooltip: 'Modify expiry date',
                            onPressed: _selectExpiryDate,
                          )
                        : null,
                    hintText: _expiryDate != null
                        ? '${_expiryDate!.day}/${_expiryDate!.month}/${_expiryDate!.year}'
                        : 'Select manufacturing date first',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    fillColor: Colors.grey.shade50,
                    filled: true,
                  ),
                  onTap: _selectedDate != null ? _selectExpiryDate : null,
                ),
                const SizedBox(height: 16),

                // Description
                TextFormField(
                  controller: _descriptionController,
                  decoration: InputDecoration(
                    labelText: 'Description (Optional)',
                    prefixIcon: const Icon(Icons.description_outlined),
                    hintText: 'Add product description',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 24),

                // Purity Testing Section
                Text(
                  'Purity Testing (Optional)',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.black,
                  ),
                ),
                const SizedBox(height: 12),
                if (_hasPurityTest)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Purity Status: $_verificationStatus',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                color: _getStatusColor(_verificationStatus),
                                fontSize: 13,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                setState(() {
                                  _hasPurityTest = false;
                                  _ph = null;
                                  _tds = null;
                                  _temperature = null;
                                  _fat = null;
                                  _verificationStatus = null;
                                  _phController.clear();
                                  _tdsController.clear();
                                  _temperatureController.clear();
                                  _fatController.clear();
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('pH: $_ph', style: GoogleFonts.poppins(fontSize: 12)),
                        Text('TDS: $_tds mg/L', style: GoogleFonts.poppins(fontSize: 12)),
                        Text('Temperature: $_temperature °C', style: GoogleFonts.poppins(fontSize: 12)),
                        Text('Fat: $_fat %', style: GoogleFonts.poppins(fontSize: 12)),
                      ],
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _showPurityTestDialog,
                      icon: const Icon(Icons.science_outlined),
                      label: const Text('Conduct Purity Test'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade600,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),

                // Add Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _addProduct,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.add_circle_outline),
                    label: Text(
                      _isLoading ? 'Adding Product...' : 'Add Product',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey[400],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Show purity testing dialog
  void _showPurityTestDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Conduct Purity Test',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter sensor data from Bluetooth terminal:',
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phController,
                decoration: InputDecoration(
                  labelText: 'pH Level (6.5-6.8 optimal)',
                  prefixIcon: const Icon(Icons.water_drop),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  hintText: '7.0',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tdsController,
                decoration: InputDecoration(
                  labelText: 'TDS (mg/L)',
                  prefixIcon: const Icon(Icons.analytics),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  hintText: '500',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _temperatureController,
                decoration: InputDecoration(
                  labelText: 'Temperature (°C)',
                  prefixIcon: const Icon(Icons.thermostat),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  hintText: '25',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _fatController,
                decoration: InputDecoration(
                  labelText: 'Fat Content (%)',
                  prefixIcon: const Icon(Icons.opacity),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  hintText: '4.5',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quality Standards:',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• pH: 6.5-6.8',
                      style: GoogleFonts.poppins(fontSize: 11),
                    ),
                    Text(
                      '• TDS: 400-800 mg/L',
                      style: GoogleFonts.poppins(fontSize: 11),
                    ),
                    Text(
                      '• Temperature: 4-10°C (cold chain)',
                      style: GoogleFonts.poppins(fontSize: 11),
                    ),
                    Text(
                      '• Fat: 3.2-3.8% for milk',
                      style: GoogleFonts.poppins(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _savePurityTest();
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('Save Test Data'),
          ),
        ],
      ),
    );
  }

  /// Save purity test data
  void _savePurityTest() {
    try {
      final ph = double.parse(_phController.text.trim());
      final tds = double.parse(_tdsController.text.trim());
      final temp = double.parse(_temperatureController.text.trim());
      final fat = double.parse(_fatController.text.trim());

      setState(() {
        _ph = ph;
        _tds = tds;
        _temperature = temp;
        _fat = fat;
        _verificationStatus = _determineVerificationStatus(ph, tds, temp, fat);
        _hasPurityTest = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Purity test saved: $_verificationStatus'),
          backgroundColor: _getStatusColor(_verificationStatus),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid numeric values'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Determine verification status based on sensor values
  String _determineVerificationStatus(
    double ph,
    double tds,
    double temperature,
    double fat,
  ) {
    int qualityScore = 0;

    // Check pH (optimal: 6.5-6.8)
    if (ph >= 6.5 && ph <= 6.8) {
      qualityScore += 25;
    } else if (ph >= 6.2 && ph <= 7.0) {
      qualityScore += 15;
    } else {
      qualityScore += 5;
    }

    // Check TDS (optimal: 400-800 mg/L)
    if (tds >= 400 && tds <= 800) {
      qualityScore += 25;
    } else if (tds >= 300 && tds <= 900) {
      qualityScore += 15;
    } else {
      qualityScore += 5;
    }

    // Check Temperature (optimal: 4-10°C for storage)
    if (temperature >= 4 && temperature <= 10) {
      qualityScore += 25;
    } else if (temperature >= 2 && temperature <= 15) {
      qualityScore += 15;
    } else {
      qualityScore += 5;
    }

    // Check Fat (optimal: 3.2-3.8% for milk)
    if (fat >= 3.2 && fat <= 3.8) {
      qualityScore += 25;
    } else if (fat >= 2.8 && fat <= 4.0) {
      qualityScore += 15;
    } else {
      qualityScore += 5;
    }

    // Determine status based on score
    if (qualityScore >= 85) {
      return 'Fresh';
    } else if (qualityScore >= 60) {
      return 'Good';
    } else if (qualityScore >= 40) {
      return 'Fair';
    } else {
      return 'Spoiled';
    }
  }

  /// Get color for verification status
  Color _getStatusColor(String? status) {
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
}

