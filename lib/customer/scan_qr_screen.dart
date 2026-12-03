import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import '../services/database_service.dart';
import '../models/product_model.dart';
import '../models/purity_test_model.dart';
import '../core/theme.dart';
import 'product_details_screen.dart';

/// QR Code Scanner Screen - allows customer to scan product QR code
class ScanQRScreen extends StatefulWidget {
  const ScanQRScreen({Key? key}) : super(key: key);

  @override
  State<ScanQRScreen> createState() => _ScanQRScreenState();
}

class _ScanQRScreenState extends State<ScanQRScreen> {
  late FirestoreService _firestoreService;
  late DatabaseService _dbService;
  late MobileScannerController controller;
  late ImagePicker _imagePicker;
  bool _isScanning = true;
  bool _cameraPermissionGranted = false;
  bool _isProcessing = false;
  String? _lastScannedValue;  DateTime? _lastScanTime;
  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _dbService = DatabaseService();
    _imagePicker = ImagePicker();
    controller = MobileScannerController(
      autoStart: false,
      torchEnabled: false,
    );
    _requestCameraPermission();
  }

  /// Request camera permission from user
  Future<void> _requestCameraPermission() async {
    debugPrint('📷 Requesting camera permission...');
    final status = await Permission.camera.request();

    if (status.isDenied) {
      debugPrint('❌ Camera permission denied');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera permission is required to scan QR codes'),
            backgroundColor: AppTheme.spoiledColor,
          ),
        );
      }
    } else if (status.isGranted) {
      debugPrint('✅ Camera permission granted');
      setState(() => _cameraPermissionGranted = true);
      // Auto-start camera after permission granted
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && _cameraPermissionGranted) {
          controller.start();
        }
      });
    } else if (status.isPermanentlyDenied) {
      debugPrint('❌ Camera permission permanently denied - opening settings');
      if (mounted) {
        openAppSettings();
      }
    }
  }

  /// Pick image from gallery and scan QR code from it
  Future<void> _pickImageFromGallery() async {
    debugPrint('🖼️ Picking image from gallery...');
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (image != null && mounted) {
        debugPrint('📸 Image picked: ${image.path}');
        // Show dialog with helpful message and option to try camera
        _showGalleryQRMessage();
      }
    } catch (e) {
      debugPrint('❌ Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking image: ${e.toString().substring(0, 50)}'),
            backgroundColor: AppTheme.spoiledColor,
          ),
        );
      }
    }
  }

  /// Show message about gallery scan with helpful alternatives
  void _showGalleryQRMessage() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📸 Gallery QR Scan'),
        content: const Text(
          'For best results scanning QR codes from gallery images, please ensure:\n\n'
          '• The QR code is clearly visible\n'
          '• The image is well-lit\n'
          '• The QR code occupies at least 1/4 of the image\n\n'
          'For faster and more reliable scanning, we recommend using the Camera Scanner feature.'
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  /// Handle scanned QR code
  Future<void> _handleQRCodeScanned(String qrValue) async {
    debugPrint('🔍 Scanned QR Value: "$qrValue"');
    debugPrint('🔍 QR Value length: ${qrValue.length}');

    try {
      // Trim whitespace
      String cleanValue = qrValue.trim();
      debugPrint('✅ Clean QR Value: "$cleanValue"');

      // FIRST: Try to look up as Secure QR Code ID in Firestore
      debugPrint('🔎 [STEP 1] Checking if scanned value is a Secure QR Code ID...');
      final secureQRData = await _firestoreService.getSecureQRCodeById(cleanValue);
      
      if (secureQRData != null) {
        final productId = secureQRData['productId'];
        debugPrint('✅ [STEP 1] Secure QR Code found! Product ID: $productId');
        
        if (productId != null) {
          // Fetch product using the ID from secure QR code
          final product = await _firestoreService.getProductById(productId);
          
          if (product != null && mounted) {
            debugPrint('✅ [STEP 1] Product found via Secure QR: ${product.productName}');
            // Save QR to local vendor/manufacturer portals
            await _saveScanHistory(product, cleanValue, secureQRData);
            setState(() => _isProcessing = false);
            if (mounted) {
              final vendorId = secureQRData['vendorId'] as String?;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => ProductDetailsScreen(
                    product: product,
                    scannedVendorId: vendorId,
                  ),
                ),
              );
            }
            return;
          } else {
            debugPrint('❌ [STEP 1] Product not found for ID: $productId');
          }
        }
      } else {
        debugPrint('⚠️ [STEP 1] Secure QR Code not found with ID: $cleanValue');
      }

      // Check if it's a dairy purity QR code with metadata
      if (cleanValue.startsWith('DAIRY_QR|')) {
        debugPrint('📊 Detected DAIRY_QR format');
        // Extract QR ID from scanned value
        final parts = cleanValue.split('|');
        if (parts.length >= 2) {
          final qrId = parts[1];
          debugPrint('🔎 Looking up QR ID: $qrId');

          // Fetch QR data from database
          final qrData = await _dbService.getQRCodeById(qrId);

          if (qrData != null && mounted) {
            debugPrint('✅ QR Data found!');
            _showPurityTestDetails(qrData);
            setState(() {
              _isProcessing = false;
              _lastScannedValue = null;
            });
            return;
          } else {
            debugPrint('❌ QR Data not found for ID: $qrId');
          }
        }
      }
      
      // SECOND: Try to fetch product directly using the scanned value as product ID
      debugPrint('🔎 [STEP 2] Looking up as product ID directly: $cleanValue');
      final product = await _firestoreService.getProductById(cleanValue);

      if (product != null && mounted) {
        debugPrint('✅ [STEP 2] Product found: ${product.productName}');
        setState(() => _isProcessing = false);
        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ProductDetailsScreen(
                product: product,
                // No vendor info from direct product ID lookup
              ),
            ),
          );
        }
        return;
      }
      
      // THIRD: Try fetching all products and matching by QR code or any matching field
      debugPrint('⚠️ [STEP 3] Product not found as direct ID, attempting global search');
      final allProducts = await _firestoreService.getAllProducts();
      debugPrint('📊 [STEP 3] Found ${allProducts.length} products in database');
      ProductModel? matchedProduct;
      
      // Try multiple matching strategies
      // Match by product ID (case-insensitive)
      for (final p in allProducts) {
        if (p.id.toLowerCase() == cleanValue.toLowerCase()) {
          matchedProduct = p;
          debugPrint('✅ [STEP 3] Matched by product ID: ${p.id}');
          break;
        }
      }
      
      // Match by QR code if not found
      if (matchedProduct == null) {
        for (final p in allProducts) {
          if (p.qrCode.toLowerCase() == cleanValue.toLowerCase()) {
            matchedProduct = p;
            debugPrint('✅ [STEP 3] Matched by QR code: ${p.qrCode}');
            break;
          }
        }
      }
      
      // Match by partial ID (for UUID matching) if not found
      if (matchedProduct == null) {
        for (final p in allProducts) {
          if (p.id.contains(cleanValue) || cleanValue.contains(p.id)) {
            matchedProduct = p;
            debugPrint('✅ [STEP 3] Matched by partial ID: ${p.id}');
            break;
          }
        }
      }

      if (matchedProduct != null && mounted) {
        debugPrint('✅ [STEP 3] Product found via global search: ${matchedProduct.productName}');
        setState(() => _isProcessing = false);
        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ProductDetailsScreen(
                product: matchedProduct!,
                // No vendor info from global search
              ),
            ),
          );
        }
        return;
      }

      // If nothing found, show detailed error with debugging info
      if (mounted) {
        debugPrint('❌ [FINAL] No product found. Scanned value: "$cleanValue", Products in DB: ${allProducts.length}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('❌ Product Not Found'),
                const SizedBox(height: 4),
                Text(
                  'ID: $cleanValue',
                  style: const TextStyle(fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'Products in DB: ${allProducts.length}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
            backgroundColor: AppTheme.spoiledColor,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Scan error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error scanning QR: ${e.toString().substring(0, 50)}'),
            backgroundColor: AppTheme.spoiledColor,
          ),
        );
      }
    } finally {
      // Always reset processing state
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _lastScannedValue = null;
        });
      }
    }
  }

  /// Save scanned QR to local vendor/manufacturer portal history
  Future<void> _saveScanHistory(ProductModel product, String qrId, Map<String, dynamic> qrData) async {
    try {
      // Get current user from FirebaseAuth
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Save to a scan_history collection for the current user
        await _firestoreService.saveScanHistory({
          'userId': user.uid,
          'productId': product.id,
          'productName': product.productName,
          'qrId': qrId,
          'qrData': qrData,
          'scannedAt': DateTime.now(),
          'manufacturerId': qrData['manufacturerId'] ?? '',
          'vendorId': qrData['vendorId'] ?? '',
        });
        debugPrint('✅ Scan history saved');
      }
    } catch (e) {
      debugPrint('⚠️ Error saving scan history: $e');
      // Don't block scan on error
    }
  }

  /// Show purity test details
  void _showPurityTestDetails(QRCodeDataModel qrData) {
    final test = qrData.purityTest;
    final statusColor = test.status == PurityStatus.pure
        ? Colors.green
        : test.status == PurityStatus.mixed
            ? Colors.orange
            : Colors.red;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Product Purity Report'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product info
              _buildDetailSection('Product Information', [
                _buildDetail('Name', qrData.productName),
                _buildDetail('Manufacturer', qrData.manufacturerName),
                _buildDetail('Type', qrData.purityTest.productType.toString().split('.').last),
              ]),
              const SizedBox(height: 16),

              // Purity status
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor),
                ),
                child: Row(
                  children: [
                    Icon(
                      test.status == PurityStatus.pure
                          ? Icons.check_circle
                          : test.status == PurityStatus.mixed
                              ? Icons.warning
                              : Icons.cancel,
                      color: statusColor,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            test.status.toString().split('.').last.toUpperCase(),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Purity: ${test.purity.toStringAsFixed(2)}%',
                            style: TextStyle(color: statusColor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Test parameters
              _buildDetailSection('Test Parameters', [
                _buildDetail('pH Level', test.ph.toStringAsFixed(2)),
                _buildDetail('Density', '${test.density.toStringAsFixed(3)} g/cm³'),
                _buildDetail('Fat Content', '${test.fat.toStringAsFixed(1)}%'),
                _buildDetail('Protein', '${test.protein.toStringAsFixed(1)}%'),
                _buildDetail('Total Solids', '${test.totalSolids.toStringAsFixed(1)}%'),
                _buildDetail('SNF', '${test.snf.toStringAsFixed(1)}%'),
                _buildDetail('Acidity', '${test.acidity.toStringAsFixed(2)}%'),
              ]),
              const SizedBox(height: 16),

              // Reference values
              _buildReferenceValues(),
              const SizedBox(height: 16),

              // Test date
              _buildDetail('Test Date', test.testDate.toString().split(' ')[0]),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _isScanning = true;
              });
              controller.start();
            },
            child: const Text('Scan Another'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              controller.start();
            },
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Build detail section
  Widget _buildDetailSection(String title, List<Widget> details) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        ...details,
      ],
    );
  }

  /// Build detail row
  Widget _buildDetail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.grey),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  /// Build reference values
  Widget _buildReferenceValues() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reference Values (Pure Milk)',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.blue,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'pH: 6.6-6.8 | Density: 1.028-1.032 g/cm³',
            style: TextStyle(fontSize: 10),
          ),
          const Text(
            'Fat: 3-4% | Protein: 3-3.5%',
            style: TextStyle(fontSize: 10),
          ),
          const Text(
            'Total Solids: 11-13.5% | Acidity: 0.13-0.17%',
            style: TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Product QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_cameraPermissionGranted)
            IconButton(
              icon: const Icon(Icons.flash_on),
              onPressed: () => controller.toggleTorch(),
            ),
        ],
      ),
      body: !_cameraPermissionGranted
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.camera_alt_outlined,
                    size: 64,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Camera Permission Required',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'This app needs camera access to scan QR codes',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _requestCameraPermission,
                    child: const Text('Grant Permission'),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _pickImageFromGallery,
                    icon: const Icon(Icons.image),
                    label: const Text('Scan from Gallery'),
                  ),
                ],
              ),
            )
          : Stack(
              children: [
                // Camera view
                MobileScanner(
                  controller: controller,
                  onDetect: (capture) {
                    // Prevent rapid successive scans with debounce
                    final now = DateTime.now();
                    if (_lastScanTime != null && 
                        now.difference(_lastScanTime!).inMilliseconds < 500) {
                      return;
                    }

                    // Prevent rapid successive scans
                    if (_isProcessing) {
                      debugPrint('⏳ Still processing previous scan, ignoring');
                      return;
                    }

                    final List<Barcode> barcodes = capture.barcodes;
                    debugPrint('📷 Detected ${barcodes.length} barcode(s)');
                    
                    for (final barcode in barcodes) {
                      if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {
                        final scannedValue = barcode.rawValue!;
                        
                        // Prevent same QR from being scanned twice in quick succession
                        if (_lastScannedValue == scannedValue) {
                          debugPrint('🔄 Same QR scanned again, ignoring duplicate');
                          return;
                        }

                        debugPrint('✅ Valid barcode detected: "$scannedValue"');
                        _lastScannedValue = scannedValue;
                        _lastScanTime = now;  // Update last scan time for debouncing
                        
                        // Stop scanner to prevent continuous detection
                        controller.stop();
                        
                        setState(() => _isProcessing = true);
                        _handleQRCodeScanned(scannedValue).then((_) {
                          // After processing, restart the scanner only if still on this screen
                          if (mounted) {
                            setState(() {
                              _isProcessing = false;
                              _lastScannedValue = null;
                            });
                            // Delay restart to prevent immediate re-trigger
                            Future.delayed(const Duration(seconds: 1), () {
                              if (mounted && _isScanning) {
                                controller.start();
                              }
                            });
                          }
                        }).catchError((e) {
                          // On error, restart scanning
                          if (mounted) {
                            setState(() {
                              _isProcessing = false;
                              _lastScannedValue = null;
                            });
                            Future.delayed(const Duration(seconds: 1), () {
                              if (mounted && _isScanning) {
                                controller.start();
                              }
                            });
                          }
                        });
                        break;
                      }
                    }
                  },
                ),

          // Overlay with scan area
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(
                  color: _isProcessing ? Colors.orange : AppTheme.primaryColor,
                  width: 3,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: CustomPaint(
                painter: _ScannerOverlayPainter(
                  color: _isProcessing ? Colors.orange : AppTheme.primaryColor,
                ),
              ),
            ),
          ),

          // Processing indicator overlay
          if (_isProcessing)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 270),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.orange.shade400,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Processing QR code...',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.orange.shade400,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Instructions and gallery button at bottom
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Column(
              children: [
                // Gallery picker button
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ElevatedButton.icon(
                    onPressed: _pickImageFromGallery,
                    icon: const Icon(Icons.image),
                    label: const Text('Scan from Gallery'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Instructions
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.qr_code_2,
                        color: AppTheme.white,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Position the QR code within the frame',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: AppTheme.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom painter for scanner overlay
class _ScannerOverlayPainter extends CustomPainter {
  final Color color;

  _ScannerOverlayPainter({this.color = AppTheme.primaryColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    const cornerLength = 20.0;

    // Top-left corner
    canvas.drawLine(const Offset(0, 0), const Offset(cornerLength, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(0, cornerLength), paint);

    // Top-right corner
    canvas.drawLine(Offset(size.width, 0), Offset(size.width - cornerLength, 0), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width, cornerLength), paint);

    // Bottom-left corner
    canvas.drawLine(Offset(0, size.height), Offset(cornerLength, size.height), paint);
    canvas.drawLine(Offset(0, size.height), Offset(0, size.height - cornerLength), paint);

    // Bottom-right corner
    canvas.drawLine(
      Offset(size.width, size.height),
      Offset(size.width - cornerLength, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(size.width, size.height),
      Offset(size.width, size.height - cornerLength),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ScannerOverlayPainter oldDelegate) =>
      oldDelegate.color != color;
}
