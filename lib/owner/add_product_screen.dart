import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/iot_sensor_service.dart';
import '../services/purity_prediction_service.dart';
import '../models/product_model.dart' as product_model;
import '../models/manufacturer_product_model.dart';
import '../models/purity_test_model.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../widgets/custom_button.dart';
import '../bluetooth/bluetooth_terminal.dart';

/// Add Product Screen - allows local vendor to add new dairy products
class AddProductScreen extends StatefulWidget {
  const AddProductScreen({Key? key}) : super(key: key);

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  late AuthService _authService;
  late FirestoreService _firestoreService;
  late DatabaseService _databaseService;
  late IoTSensorService _sensorService;
  late PurityPredictionService _predictionService;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _batchController = TextEditingController();
  final _priceController = TextEditingController();

  DateTime? _selectedDate;
  bool _isLoading = false;
  
  // Purity testing fields
  bool _isTesting = false;
  bool _showPurityTest = false;
  Map<String, double> _sensorReadings = {};
  PurityPredictionResult? _predictionResult;
  String _testProductId = '';

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _firestoreService = FirestoreService();
    _databaseService = DatabaseService();
    _sensorService = IoTSensorService();
    _predictionService = PurityPredictionService();
    _selectedDate = DateTime.now();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _batchController.dispose();
    _priceController.dispose();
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
      final remaining = await _firestoreService.getRemainingQRCodeCount(userId, AppConstants.roleLocalVendor);
      
      if (remaining <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('QR Generation Limit Reached! You have used your 10 QR codes. Contact admin to increase limit.'),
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
      _testProductId = productId;

      // Create product model and save to Firestore
      final product = product_model.ProductModel(
        id: productId,
        ownerId: userId,
        productName: _nameController.text.trim(),
        batch: _batchController.text.trim(),
        manufacturingDate: _selectedDate!,
        price: double.parse(_priceController.text.trim()),
        qrCode: productId,
        productType: product_model.ProductType.milk,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        addedBy: 'local_vendor',
        createdBy: userId, // Add createdBy field
      );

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
        'vendorId': userId,
        'productName': _nameController.text.trim(),
        'batch': _batchController.text.trim(),
        'qrDataHash': qrDataHash,
        'qrString': qrId,  // Store the QR ID as the QR string
        'hashVersion': 1,
        'generatedAt': DateTime.now(),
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

      // Save to local database
      debugPrint('💾 Saving secure QR code to local database...');
      try {
        await _databaseService.addSecureQRCode(qrCode);
        debugPrint('✅ Secure QR code saved to local database');
      } catch (dbError) {
        debugPrint('⚠️ Warning: Failed to save QR code to local database: $dbError');
        // Don't throw - Firestore save is the critical one
      }

      if (mounted) {
        // Get updated counts
        final limit = await _firestoreService.getQRLimitForUser(userId);
        final remainingAfter = (await _firestoreService.getRemainingQRCodeCount(userId, AppConstants.roleLocalVendor)) - 1;

        // Show dialog asking if vendor wants to perform purity testing
        _showPurityTestingPrompt(
          productId: productId,
          productName: _nameController.text.trim(),
          qrString: qrId,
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

  /// Prompt user to perform purity testing
  void _showPurityTestingPrompt({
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
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Purity Test'),
        content: Text('Do you want to perform a purity test for $productName?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Show QR code without testing
              _showQRCodeDialog(
                productId: productId,
                productName: productName,
                qrString: qrString,
                qrDataHash: qrDataHash,
                batch: batch,
                limit: limit,
                remaining: remaining,
              );
            },
            child: const Text('Skip'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Start purity testing
              setState(() {
                _showPurityTest = true;
                _sensorReadings = {};
                _predictionResult = null;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('Perform Test'),
          ),
        ],
      ),
    );
  }

  /// Start purity test from Bluetooth sensor
  Future<void> _startPurityTest() async {
    setState(() {
      _isTesting = true;
    });

    try {
      // Get sensor readings from IoT device via Bluetooth
      // Note: Always use test data since this is for demonstration
      final readings = await _sensorService.getSensorReadings(
        testId: const Uuid().v4(),
        simulateWithTestData: true, // Always use test data for purity testing
      );

      if (_sensorService.validateSensorReadings(readings)) {
        setState(() {
          _sensorReadings = readings;
        });

        // Predict purity
        final result = PurityPredictionService().predictPurity(
          ph: readings['ph']!,
          density: readings['density']!,
          fat: readings['fat']!,
          protein: readings['protein']!,
          totalSolids: readings['totalSolids']!,
          snf: readings['snf']!,
          acidity: readings['acidity']!,
        );

        setState(() {
          _predictionResult = result;
          _isTesting = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Test completed successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('❌ Invalid sensor readings'),
              backgroundColor: Colors.red,
            ),
          );
        }
        setState(() => _isTesting = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() => _isTesting = false);
    }
  }

  /// Open Bluetooth terminal to get sensor readings
  Future<void> _openBluetoothTerminal() async {
    if (!mounted) return;
    
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (context) => BluetoothTerminalScreen(
          isVendor: true,
          onSensorDataReceived: (Map<String, dynamic> readings) {
            // Convert to Map<String, double> for storage
            final sensorReadings = <String, double>{};
            readings.forEach((key, value) {
              if (value is double) {
                sensorReadings[key] = value;
              } else if (value is int) {
                sensorReadings[key] = value.toDouble();
              } else if (value is String) {
                sensorReadings[key] = double.tryParse(value) ?? 0.0;
              }
            });

            setState(() {
              _sensorReadings = sensorReadings;
            });

            // Update purity prediction with the readings
            final result_ = PurityPredictionService().predictPurity(
              ph: sensorReadings['ph'] ?? 0.0,
              density: sensorReadings['density'] ?? 0.0,
              fat: sensorReadings['fat'] ?? 0.0,
              protein: sensorReadings['protein'] ?? 0.0,
              totalSolids: sensorReadings['totalSolids'] ?? 0.0,
              snf: sensorReadings['snf'] ?? 0.0,
              acidity: sensorReadings['acidity'] ?? 0.0,
            );

            setState(() {
              _predictionResult = result_;
            });
          },
        ),
      ),
    );

    // If terminal popped and we want to show a message
    if (_sensorReadings.isNotEmpty) {

      // Show sensor readings
      if (mounted && _sensorReadings.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Received sensor data: ${_sensorReadings.keys.join(", ")}'),
            backgroundColor: Colors.green,
          ),
        );
      }


      // Update purity prediction with the readings
      final result_ = PurityPredictionService().predictPurity(
        ph: _sensorReadings['ph'] ?? 0.0,
        density: _sensorReadings['density'] ?? 0.0,
        fat: _sensorReadings['fat'] ?? 0.0,
        protein: _sensorReadings['protein'] ?? 0.0,
        totalSolids: _sensorReadings['totalSolids'] ?? 0.0,
        snf: _sensorReadings['snf'] ?? 0.0,
        acidity: _sensorReadings['acidity'] ?? 0.0,
      );

      setState(() {
        _predictionResult = result_;
      });
    }
  }

  /// Save purity test result
  Future<void> _savePurityTest() async {
    if (_predictionResult == null) return;

    try {
      final userId = _authService.currentUser?.uid ?? '';
      
      // Create purity test record
      final testId = const Uuid().v4();
      final test = {
        'testId': testId,
        'productId': _testProductId,
        'vendorId': userId,
        'productName': _nameController.text.trim(),
        'batch': _batchController.text.trim(),
        'sensorReadings': _sensorReadings,
        'purityStatus': _predictionResult!.status.toString(),
        'purityPercentage': _predictionResult!.purityPercentage,
        'detailedReport': _predictionResult!.detailedReport,
        'deviations': _predictionResult!.deviations,
        'timestamp': DateTime.now(),
      };

      // Save to Firestore
      await _firestoreService.addPurityTest(test);
      
      // Save to local database if not web
      if (!kIsWeb) {
        // Note: SQLite purity test saving would go here if implemented
        // await _databaseService.addPurityTest(test);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Purity test saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        // Show final summary with QR code
        _showProductSummary();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving test: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Show product summary with QR code
  void _showProductSummary() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('✅ Product Added Successfully'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_predictionResult != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _predictionResult!.status == PurityStatus.pure
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Purity Status: ${_getPurityStatusText(_predictionResult!.status)}',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: _predictionResult!.status == PurityStatus.pure
                              ? Colors.green
                              : Colors.red,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Purity: ${_predictionResult!.purityPercentage.toStringAsFixed(1)}%',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                _nameController.text,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'QR Code Generated',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context); // Go back to dashboard
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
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
        title: const Text('QR Code Generated'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrImageView(
                data: qrString,
                size: 200.0,
              ),
              const SizedBox(height: 16),
              Text(productName, style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              Text('Batch: $batch', style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 8),
              Text('Hash: ${qrDataHash.substring(0, 16)}...', style: GoogleFonts.poppins(fontSize: 11, color: Colors.blue)),
              const SizedBox(height: 12),
              Text('QR Code Generated Successfully', style: GoogleFonts.poppins(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
              Text('Remaining: $remaining/$limit', style: GoogleFonts.poppins(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context); // Go back to dashboard
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  /// Date picker
  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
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
      ),
      body: _showPurityTest 
          ? _buildPurityTestUI()
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Product Name
                      Text(
                        'Product Information',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.black,
                        ),
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Product Name',
                          prefixIcon: const Icon(Icons.inventory_2_outlined),
                          hintText: 'e.g., Milk, Paneer, Ghee',
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Product name is required';
                          }
                          return null;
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
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Price (₹)',
                          prefixIcon: const Icon(Icons.currency_rupee),
                          hintText: '0.00',
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Price is required';
                          }
                          try {
                            double.parse(value);
                            return null;
                          } catch (e) {
                            return 'Enter a valid price';
                          }
                        },
                      ),
                      const SizedBox(height: 20),

                      // Manufacturing Date
                      Text(
                        'Manufacturing Date',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.black,
                        ),
                      ),
                      const SizedBox(height: 12),

                      GestureDetector(
                        onTap: _selectDate,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppTheme.greyMedium),
                            borderRadius: BorderRadius.circular(12),
                            color: AppTheme.white,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Date',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppTheme.greyMedium,
                                    ),
                                  ),
                                  Text(
                                    _selectedDate != null
                                        ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                                        : 'Select date',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.black,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.calendar_today_outlined,
                                color: AppTheme.primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Submit Button
                      CustomButton(
                        label: 'Add Product',
                        isLoading: _isLoading,
                        onPressed: _addProduct,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  /// Build purity test UI
  Widget _buildPurityTestUI() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Purity Test for ${_nameController.text}',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Connect to IoT sensor via Bluetooth and perform the test',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 24),

          if (_predictionResult == null) ...[
            // Test not completed yet
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info, color: Colors.blue.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Make sure your IoT sensor device is paired via Bluetooth',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                // Connect Bluetooth Sensor Button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isTesting ? null : _openBluetoothTerminal,
                    icon: const Icon(Icons.bluetooth_searching),
                    label: const Text('Connect Sensor'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Start Purity Test Button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isTesting ? null : _startPurityTest,
                    icon: _isTesting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.bluetooth),
                    label: Text(_isTesting ? 'Testing...' : 'Auto Test'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            // Test completed - show results
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _predictionResult!.status == PurityStatus.pure
                    ? Colors.green.shade50
                    : Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _predictionResult!.status == PurityStatus.pure
                      ? Colors.green.shade200
                      : Colors.red.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Purity Status',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _predictionResult!.status == PurityStatus.pure
                              ? Colors.green
                              : Colors.red,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _getPurityStatusText(_predictionResult!.status),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Purity Level: ${_predictionResult!.purityPercentage.toStringAsFixed(1)}%',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _predictionResult!.status == PurityStatus.pure
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Analysis',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._buildSensorReadingsDisplay(),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _savePurityTest,
                icon: const Icon(Icons.save),
                label: const Text('Save & Complete'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _sensorReadings = {};
                    _predictionResult = null;
                  });
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Retry Test'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Build sensor readings display
  List<Widget> _buildSensorReadingsDisplay() {
    final readings = <Widget>[];
    
    final sensorNames = {
      'ph': 'pH Level',
      'density': 'Density (g/cm³)',
      'fat': 'Fat Content (%)',
      'protein': 'Protein (%)',
      'totalSolids': 'Total Solids (%)',
      'snf': 'SNF (%)',
      'acidity': 'Acidity (%)',
    };

    _sensorReadings.forEach((key, value) {
      readings.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                sensorNames[key] ?? key,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: Colors.grey.shade700,
                ),
              ),
              Text(
                '${value.toStringAsFixed(2)}',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    });

    return readings;
  }

  /// Convert PurityStatus enum to display text
  String _getPurityStatusText(PurityStatus status) {
    switch (status) {
      case PurityStatus.pure:
        return 'Pure';
      case PurityStatus.mixed:
        return 'Mixed';
      case PurityStatus.fake:
        return 'Fake';
    }
  }
}
