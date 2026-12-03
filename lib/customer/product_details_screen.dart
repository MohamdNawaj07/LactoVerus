import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/firestore_service.dart';
import '../services/database_service.dart';
import '../services/purity_prediction_service.dart';
import '../models/product_model.dart';
import '../models/sensor_model.dart';
import '../models/purity_test_model.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../widgets/data_card.dart';
import '../bluetooth/bluetooth_terminal.dart';
import 'cart_screen.dart';
import 'checkout_screen.dart';

/// Product Details Screen - displays product info and sensor data
class ProductDetailsScreen extends StatefulWidget {
  final ProductModel product;
  final String? scannedVendorId; // Pre-selected vendor from QR scan

  const ProductDetailsScreen({
    Key? key,
    required this.product,
    this.scannedVendorId,
  }) : super(key: key);

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late FirestoreService _firestoreService;
  late DatabaseService _dbService;
  late FirebaseStorage _storage;

  SensorModel? _latestSensorData;
  List<SensorModel> _sensorHistory = [];
  bool _isLoadingData = true;
  int _quantity = 1;
  String? _errorMessage;
  List<String> _attachedFiles = [];
  Map<String, dynamic>? _qrCodeData;
  bool _isLoadingQR = false;
  List<Map<String, dynamic>> _purityTests = [];
  bool _isLoadingPurityTests = true;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _dbService = DatabaseService();
    _storage = FirebaseStorage.instance;
    _fetchSensorData();
    _loadCloudFiles();
    _fetchQRCode();
    _fetchPurityTests();
  }

  /// Fetch purity tests for this product
  Future<void> _fetchPurityTests() async {
    try {
      setState(() => _isLoadingPurityTests = true);
      final tests = await _firestoreService.getPurityTestsForProduct(widget.product.id);
      if (mounted) {
        setState(() {
          _purityTests = tests;
          _isLoadingPurityTests = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingPurityTests = false);
    }
  }

  /// Fetch latest sensor data for the product
  Future<void> _fetchSensorData() async {
    try {
      setState(() {
        _isLoadingData = true;
        _errorMessage = null;
      });

      // Fetch latest sensor data from Firestore
      final sensorData = await _firestoreService.getLatestSensorData(widget.product.id);
      final history = await _firestoreService.getSensorDataHistory(widget.product.id);

      setState(() {
        _latestSensorData = sensorData;
        _sensorHistory = history;
        _isLoadingData = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoadingData = false;
      });
    }
  }

  /// Load files from Cloud Storage for this product
  Future<void> _loadCloudFiles() async {
    try {
      final ref = _storage.ref('products/${widget.product.id}/');
      final items = await ref.listAll();
      
      setState(() {
        _attachedFiles = items.items.map((file) => file.name).toList();
      });
    } catch (e) {
      print('Error loading cloud files: $e');
    }
  }

  /// Fetch QR code for this product
  Future<void> _fetchQRCode() async {
    try {
      setState(() => _isLoadingQR = true);
      
      final qrCode = await _firestoreService.getSecureQRCodeByProductId(widget.product.id);
      
      setState(() {
        _qrCodeData = qrCode;
        _isLoadingQR = false;
      });
    } catch (e) {
      print('Error fetching QR code: $e');
      setState(() => _isLoadingQR = false);
    }
  }

  /// Download file from Cloud Storage
  Future<void> _downloadFile(String fileName) async {
    try {
      final ref = _storage.ref('products/${widget.product.id}/$fileName');
      final bytes = await ref.getData();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloaded: $fileName (${bytes!.length} bytes)')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error downloading file: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Product Information Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [AppTheme.cardShadow],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Product Information',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.black,
                                ),
                              ),
                              const SizedBox(height: 16),
                              _buildProductInfoRow('Name', widget.product.productName),
                              _buildProductInfoRow('Batch', widget.product.batch),
                              _buildProductInfoRow(
                                'Manufacturing Date',
                                DateFormat('dd MMM yyyy').format(widget.product.manufacturingDate),
                              ),
                              _buildProductInfoRow(
                                'Price',
                                '₹${widget.product.price.toStringAsFixed(2)}',
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 24),

                    // ---- PURITY TEST RESULTS SECTION ----
                    _buildPurityTestSection(),
                    const SizedBox(height: 24),

                    // QR Code Display
                    if (!_isLoadingQR && _qrCodeData != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [AppTheme.cardShadow],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'Product QR Code',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.black,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: QrImageView(
                                data: _qrCodeData!['qrString'] ?? widget.product.qrCode,
                                size: 220.0,
                                backgroundColor: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Scan for product verification',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            if ((_qrCodeData!['qrDataHash'] ?? '').isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Security Hash',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _qrCodeData!['qrDataHash'].toString().substring(0, ((_qrCodeData!['qrDataHash'] as String).length > 48 ? 48 : (_qrCodeData!['qrDataHash'] as String).length)),
                                      style: GoogleFonts.robotoMono(
                                        fontSize: 9,
                                        color: Colors.blue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Verification Status
                    if (_latestSensorData != null) ...[
                      Center(
                        child: Column(
                          children: [
                            Text(
                              'Verification Status',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.black,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildStatusBadge(_latestSensorData!.verificationStatus),
                            const SizedBox(height: 8),
                            Text(
                              'Last Updated: ${DateFormat('dd MMM yyyy, HH:mm').format(_latestSensorData!.timestamp)}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppTheme.greyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Sensor Data Grid
                      Text(
                        'Real-Time Sensor Data',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.black,
                        ),
                      ),
                      const SizedBox(height: 12),

                      GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          DataCard(
                            title: 'pH Level',
                            value: _latestSensorData!.ph.toStringAsFixed(2),
                            unit: '',
                            icon: Icons.science_outlined,
                            iconColor: _getPHColor(_latestSensorData!.ph),
                          ),
                          DataCard(
                            title: 'Temperature',
                            value: _latestSensorData!.temperature.toStringAsFixed(1),
                            unit: '°C',
                            icon: Icons.thermostat_outlined,
                            iconColor: _getTemperatureColor(_latestSensorData!.temperature),
                          ),
                          DataCard(
                            title: 'TDS',
                            value: _latestSensorData!.tds.toStringAsFixed(0),
                            unit: 'mg/L',
                            icon: Icons.water_drop_outlined,
                            iconColor: _getTDSColor(_latestSensorData!.tds),
                          ),
                          DataCard(
                            title: 'Fat Content',
                            value: _latestSensorData!.fat.toStringAsFixed(1),
                            unit: '%',
                            icon: Icons.fastfood_outlined,
                            iconColor: AppTheme.primaryColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Cloud Storage Files
                      if (_attachedFiles.isNotEmpty) ...[
                        Text(
                          'Attached Documents',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _attachedFiles.length,
                          itemBuilder: (context, index) {
                            final fileName = _attachedFiles[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(Icons.file_present),
                                title: Text(fileName),
                                trailing: IconButton(
                                  icon: const Icon(Icons.download),
                                  onPressed: () => _downloadFile(fileName),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Sensor Data History
                      if (_sensorHistory.isNotEmpty) ...[
                        Text(
                          'Sensor Data History',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _sensorHistory.length,
                          itemBuilder: (context, index) {
                            final hd = _sensorHistory[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(Icons.history),
                                title: Text(DateFormat('dd MMM yyyy, HH:mm:ss').format(hd.timestamp)),
                                subtitle: Text(
                                  'pH: ${hd.ph.toStringAsFixed(2)} | Fat: ${hd.fat.toStringAsFixed(1)}% | Temp: ${hd.temperature.toStringAsFixed(1)}°C\nStatus: ${hd.verificationStatus}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                isThreeLine: true,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                      ],
                    ] else if (_errorMessage != null) ...[
                      Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 48,
                              color: AppTheme.spoiledColor,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Unable to fetch sensor data',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.black,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppTheme.greyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ] else ...[
                      Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 48,
                              color: AppTheme.greyMedium,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No sensor data available',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Sensor data action buttons
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _fetchSensorData,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Refresh Data'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _navigateToBluetooth(),
                            icon: const Icon(Icons.bluetooth),
                            label: const Text('Live Data'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                  ),

                  // Bottom Action Buttons
                  _buildActionButtons(),
                ],
              ),
            ),
    );
  }

  /// Build action buttons for shopping
  Widget _buildActionButtons() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.white,
        boxShadow: [AppTheme.cardShadow],
      ),
      child: Column(
        children: [
          // Quantity selector
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Quantity:',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.black,
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.greyLight),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => setState(() {
                        if (_quantity > 1) _quantity--;
                      }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Icon(Icons.remove, size: 20, color: AppTheme.greyDark),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        _quantity.toString(),
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => setState(() => _quantity++),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Icon(Icons.add, size: 20, color: AppTheme.primaryColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Action buttons
          Row(
            children: [
              // Add to Cart button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _addToCart,
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: const Text('Add to Cart'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: AppTheme.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Buy Now button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _buyNow,
                  icon: const Icon(Icons.shopping_cart),
                  label: const Text('Buy Now'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.freshColor,
                    foregroundColor: AppTheme.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Add item to cart
  Future<void> _addToCart() async {
    try {
      await _dbService.addToCart(
        widget.product.id,
        widget.product.productName,
        widget.product.price,
        _quantity,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Added $_quantity item(s) to cart'),
            backgroundColor: AppTheme.freshColor,
            action: SnackBarAction(
              label: 'View Cart',
              textColor: AppTheme.white,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CartScreen(),
                  ),
                );
              },
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  /// Buy now - directly proceed to checkout
  Future<void> _buyNow() async {
    try {
      // Add to cart first
      await _dbService.addToCart(
        widget.product.id,
        widget.product.productName,
        widget.product.price,
        _quantity,
      );

      // Then navigate to checkout
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CheckoutScreen(
              cartItems: [
                {
                  'productId': widget.product.id,
                  'productName': widget.product.productName,
                  'price': widget.product.price,
                  'quantity': _quantity,
                }
              ],
              totalPrice: widget.product.price * _quantity,
              scannedVendorId: widget.scannedVendorId, // Pass vendor from QR scan
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  /// Build product info row
  Widget _buildProductInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.greyDark,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.black,
            ),
          ),
        ],
      ),
    );
  }

  /// Build status badge widget
  Widget _buildStatusBadge(String status) {
    Color color;
    IconData icon;

    switch (status) {
      case 'Fresh':
        color = AppTheme.freshColor;
        icon = Icons.check_circle_outline;
        break;
      case 'Adulterated':
        color = AppTheme.adulteredColor;
        icon = Icons.warning_outlined;
        break;
      case 'Spoiled':
        color = AppTheme.spoiledColor;
        icon = Icons.cancel_outlined;
        break;
      default:
        color = AppTheme.greyMedium;
        icon = Icons.help_outline;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Text(
            status,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Build parameter details card
  Widget _buildParameterDetails() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.greyLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Parameter Guidelines',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.black,
            ),
          ),
          const SizedBox(height: 12),
          _buildParameterGuide(
            'pH Level',
            'Optimal: 6.5 - 6.8\nCurrent: ${_latestSensorData?.ph.toStringAsFixed(2) ?? "N/A"}',
            _getPHColor(_latestSensorData?.ph ?? 0),
          ),
          const SizedBox(height: 12),
          _buildParameterGuide(
            'Temperature',
            'Safe: < 10°C\nCurrent: ${_latestSensorData?.temperature.toStringAsFixed(1) ?? "N/A"}°C',
            _getTemperatureColor(_latestSensorData?.temperature ?? 0),
          ),
          const SizedBox(height: 12),
          _buildParameterGuide(
            'TDS Level',
            'Normal: < 1000 mg/L\nCurrent: ${_latestSensorData?.tds.toStringAsFixed(0) ?? "N/A"} mg/L',
            _getTDSColor(_latestSensorData?.tds ?? 0),
          ),
        ],
      ),
    );
  }

  /// Build parameter guide item
  Widget _buildParameterGuide(String title, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.black,
                ),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppTheme.greyDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Get pH color based on value
  Color _getPHColor(double ph) {
    if (ph >= AppConstants.phMin && ph <= AppConstants.phMax) {
      return AppTheme.freshColor;
    }
    return AppTheme.adulteredColor;
  }

  /// Get temperature color based on value
  Color _getTemperatureColor(double temp) {
    if (temp < AppConstants.temperatureMax) {
      return AppTheme.freshColor;
    }
    return AppTheme.spoiledColor;
  }

  /// Get TDS color based on value
  Color _getTDSColor(double tds) {
    if (tds < AppConstants.tdsAlertThreshold) {
      return AppTheme.freshColor;
    }
    return AppTheme.adulteredColor;
  }

  /// Navigate to Bluetooth terminal for live sensor data
  void _navigateToBluetooth() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BluetoothTerminalScreen(
          isVendor: false,
          onSensorDataReceived: (Map<String, dynamic> readings) {
            // Process sensor data received from Bluetooth terminal
            _processSensorDataFromBluetooth(readings, showDialog: false);
          },
        ),
      ),
    );
  }

  /// Process and save sensor data from Bluetooth terminal
  Future<void> _processSensorDataFromBluetooth(Map<String, dynamic> readings, {bool showDialog = true}) async {
    try {
      // Convert readings to SensorModel using available parameters
      final sensorModel = SensorModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        productId: widget.product.id,
        timestamp: DateTime.now(),
        ph: (readings['ph'] as num?)?.toDouble() ?? 6.7,
        tds: (readings['tds'] as num?)?.toDouble() ?? 200.0,
        temperature: (readings['temperature'] as num?)?.toDouble() ?? 25.0,
        fat: (readings['fat'] as num?)?.toDouble() ?? 3.8,
        verificationStatus: 'Verified by Customer',
      );

      // Save to Firestore
      await _firestoreService.storeSensorData(sensorModel);

      // Run purity prediction using available sensor parameters
      final predictionService = PurityPredictionService();
      final result = predictionService.predictPurity(
        ph: sensorModel.ph,
        density: 1.030, // Default value for milk
        fat: sensorModel.fat,
        protein: 3.2, // Default value
        totalSolids: 12.5, // Default value
        snf: 8.7, // Default value
        acidity: 0.15, // Default value
      );

      // Show purity result
      if (mounted && showDialog) {
        _showPurityTestResult(result);
      }

      // Refresh sensor data display
      _fetchSensorData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error processing sensor data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Show purity test result dialog
  void _showPurityTestResult(PurityPredictionResult result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('✅ Purity Test Result'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: result.status == PurityStatus.pure
                    ? Colors.green.shade50
                    : result.status == PurityStatus.mixed
                        ? Colors.orange.shade50
                        : Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: result.status == PurityStatus.pure
                      ? Colors.green
                      : result.status == PurityStatus.mixed
                          ? Colors.orange
                          : Colors.red,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status: ${_getPurityStatusText(result.status)}',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Purity: ${result.purityPercentage.toStringAsFixed(1)}%',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Purity: ${result.purityPercentage.toStringAsFixed(1)}%',
              style: GoogleFonts.poppins(fontSize: 12),
            ),
            if (result.detectedAdulterants.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Detected: ${result.detectedAdulterants.join(", ")}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.red.shade600,
                ),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Ok'),
          ),
        ],
      ),
    );
  }

  /// Build purity test section for the vendor-side product detail page
  Widget _buildPurityTestSection() {
    if (_isLoadingPurityTests) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [AppTheme.cardShadow],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Purity Test Results',
              style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [AppTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Purity Test Results',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _purityTests.isEmpty ? Colors.grey.shade100 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_purityTests.length} test${_purityTests.length == 1 ? '' : 's'}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _purityTests.isEmpty ? Colors.grey : Colors.blue.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_purityTests.isEmpty) ...[
            Row(
              children: [
                Icon(Icons.science_outlined, color: Colors.grey.shade400, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No purity tests have been conducted for this product yet.',
                    style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),
          ] else ...[
            // Latest test summary card
            Builder(builder: (context) {
              final latest = _purityTests.first;
              final status = latest['purityStatus'] as String? ?? 'Unknown';
              final purity = (latest['purityPercentage'] as num?)?.toDouble() ?? 0;
              final ts = latest['timestamp'];
              DateTime? testDate;
              if (ts is Timestamp) {
                testDate = ts.toDate();
              } else if (ts is DateTime) {
                testDate = ts;
              }
              final readings = latest['sensorReadings'] as Map<String, dynamic>? ?? {};

              Color statusColor;
              IconData statusIcon;
              if (status.toLowerCase().contains('pure')) {
                statusColor = Colors.green;
                statusIcon = Icons.check_circle;
              } else if (status.toLowerCase().contains('mixed') || status.toLowerCase().contains('adulterat')) {
                statusColor = Colors.orange;
                statusIcon = Icons.warning_rounded;
              } else {
                statusColor = Colors.red;
                statusIcon = Icons.cancel;
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status + purity %
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [statusColor.withOpacity(0.08), statusColor.withOpacity(0.02)],
                      ),
                      border: Border.all(color: statusColor.withOpacity(0.4)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(statusIcon, color: statusColor, size: 28),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    status,
                                    style: GoogleFonts.poppins(
                                      fontSize: 16, fontWeight: FontWeight.bold, color: statusColor,
                                    ),
                                  ),
                                  Text(
                                    'Purity Score: ${purity.toStringAsFixed(1)}%',
                                    style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
                                  ),
                                ],
                              ),
                            ),
                            // Circular purity gauge
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 56,
                                  height: 56,
                                  child: CircularProgressIndicator(
                                    value: purity / 100,
                                    strokeWidth: 6,
                                    backgroundColor: Colors.grey.shade200,
                                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                                  ),
                                ),
                                Text(
                                  '${purity.toStringAsFixed(0)}%',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11, fontWeight: FontWeight.bold, color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (testDate != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.access_time, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 4),
                              Text(
                                'Tested: ${DateFormat('dd MMM yyyy, hh:mm a').format(testDate)}',
                                style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ],
                        // Vendor info
                        if ((latest['productName'] as String? ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.person_outline, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 4),
                              Text(
                                'Product: ${latest['productName']}   Batch: ${latest['batch'] ?? ''}',
                                style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Sensor Readings Breakdown
                  if (readings.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Sensor Readings',
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: readings.entries.map((e) {
                        final label = {
                          'ph': 'pH',
                          'density': 'Density',
                          'fat': 'Fat %',
                          'protein': 'Protein %',
                          'totalSolids': 'Total Solids',
                          'snf': 'SNF',
                          'acidity': 'Acidity',
                          'tds': 'TDS',
                          'temperature': 'Temp °C',
                        }[e.key] ?? e.key;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            border: Border.all(color: Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                label,
                                style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey.shade600),
                              ),
                              Text(
                                e.value.toString(),
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  // Test History
                  if (_purityTests.length > 1) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Test History (${_purityTests.length} total)',
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 8),
                    ..._purityTests.skip(1).take(4).map((test) {
                      final st = test['purityStatus'] as String? ?? 'Unknown';
                      final pt = (test['purityPercentage'] as num?)?.toDouble() ?? 0;
                      final t = test['timestamp'];
                      DateTime? d;
                      if (t is Timestamp) d = t.toDate();
                      else if (t is DateTime) d = t;

                      Color c = st.toLowerCase().contains('pure') ? Colors.green : st.toLowerCase().contains('mixed') ? Colors.orange : Colors.red;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 8, height: 8,
                              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                d != null ? DateFormat('dd MMM yyyy, hh:mm a').format(d) : 'Unknown date',
                                style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade700),
                              ),
                            ),
                            Text(
                              '${pt.toStringAsFixed(0)}%',
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: c),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: c.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                st,
                                style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: c),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              );
            }),
          ],
        ],
      ),
    );
  }

  /// Get purity status text
  String _getPurityStatusText(PurityStatus status) {
    if (status == PurityStatus.pure) {
      return '✅ Pure';
    } else if (status == PurityStatus.mixed) {
      return '⚠️ Mixed';
    } else if (status == PurityStatus.fake) {
      return '❌ Fake';
    }
    return '❓ Unknown';
  }
}
