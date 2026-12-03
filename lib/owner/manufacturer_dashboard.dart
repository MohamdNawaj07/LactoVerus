import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/purity_test_model.dart';
import '../services/database_service.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../widgets/custom_button.dart';
import 'manufacturer_order_approval_screen.dart';

/// Manufacturer Dashboard Screen
/// Allows manufacturers to generate QR codes for sealed/packed products
class ManufacturerDashboard extends StatefulWidget {
  const ManufacturerDashboard({Key? key}) : super(key: key);

  @override
  State<ManufacturerDashboard> createState() => _ManufacturerDashboardState();
}

class _ManufacturerDashboardState extends State<ManufacturerDashboard> {
  late FirebaseFirestore _firestore;
  late DatabaseService _dbService;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _firestore = FirebaseFirestore.instance;
    _dbService = DatabaseService();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manufacturer Dashboard'),
        centerTitle: true,
        elevation: 0,
      ),
      body: _selectedTabIndex == 0
          ? const _GenerateQRCodeScreen()
          : _selectedTabIndex == 1
              ? const _QRCodeHistoryScreen()
              : const ManufacturerOrderApprovalScreen(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        onTap: (index) {
          setState(() {
            _selectedTabIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.qr_code),
            label: 'Generate QR',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.approval),
            label: 'Approvals',
          ),
        ],
      ),
    );
  }
}

/// Generate QR Code Screen
class _GenerateQRCodeScreen extends StatefulWidget {
  const _GenerateQRCodeScreen({Key? key}) : super(key: key);

  @override
  State<_GenerateQRCodeScreen> createState() => _GenerateQRCodeScreenState();
}

class _GenerateQRCodeScreenState extends State<_GenerateQRCodeScreen> {
  late DatabaseService _dbService;
  late FirebaseFirestore _firestore;
  final _formKey = GlobalKey<FormState>();

  String _selectedProductId = '';
  String _manufacturerName = '';
  List<PurityTestModel> _availablePurityTests = [];
  PurityTestModel? _selectedPurityTest;
  QRCodeDataModel? _generatedQRCode;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _firestore = FirebaseFirestore.instance;
    _loadPurityTests();
  }

  /// Load available purity tests
  Future<void> _loadPurityTests() async {
    // Only load from database on native platforms - SQLite not available on web
    if (!kIsWeb) {
      final tests = await _dbService.getAllPurityTests();
      setState(() {
        _availablePurityTests = tests.where((t) => t.productType == ProductType.sealed).toList();
      });
    } else {
      // On web, start with empty list
      setState(() {
        _availablePurityTests = [];
      });
    }
  }

  /// Generate QR code for sealed product
  Future<void> _generateQRCode() async {
    if (_formKey.currentState!.validate() && _selectedPurityTest != null) {
      _formKey.currentState!.save();

      try {
        const uuid = Uuid();
        final qrId = uuid.v4();
        
        // Create QR data with all purity test information
        final qrData = QRCodeDataModel(
          qrId: qrId,
          productId: _selectedPurityTest!.productId,
          productName: _selectedPurityTest!.productName,
          manufacturerId: _firestore.app.options.projectId, // Use project ID as manufacturer ID
          manufacturerName: _manufacturerName,
          purityTest: _selectedPurityTest!,
          generatedAt: DateTime.now(),
          qrString: _buildQRString(qrId),
        );

        // Save QR code to database
        final saved = await _dbService.insertQRCode(qrData);

        if (saved) {
          // Also save to Firebase for sync
          await _firestore
              .collection(AppConstants.manufacturersCollection)
              .doc(_firestore.app.options.projectId)
              .collection('qr_codes')
              .doc(qrId)
              .set(qrData.toJson());

          setState(() {
            _generatedQRCode = qrData;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('QR Code generated successfully!')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  /// Build QR string with encoded data
  String _buildQRString(String qrId) {
    return 'DAIRY_QR|$qrId|${_selectedPurityTest!.productId}|${_selectedPurityTest!.purity.toStringAsFixed(2)}|${_selectedPurityTest!.status.toString().split('.').last}';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            'Generate QR Code for Sealed Products',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),

          // Form
          if (_generatedQRCode == null)
            Form(
              key: _formKey,
              child: Column(
                children: [
                  // Manufacturer name input
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Manufacturer Name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.business),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter manufacturer name';
                      }
                      return null;
                    },
                    onSaved: (value) {
                      _manufacturerName = value ?? '';
                    },
                  ),
                  const SizedBox(height: 16),

                  // Purity test selection
                  DropdownButtonFormField<PurityTestModel>(
                    decoration: InputDecoration(
                      labelText: 'Select Purity Test Result',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.science),
                    ),
                    value: _selectedPurityTest,
                    items: _availablePurityTests.map((test) {
                      return DropdownMenuItem(
                        value: test,
                        child: Text(
                          '${test.productName} - ${test.purity.toStringAsFixed(1)}%',
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedPurityTest = value;
                      });
                    },
                    validator: (value) {
                      if (value == null) {
                        return 'Please select a purity test';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Generate button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: _generateQRCode,
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('Generate QR Code'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: AppTheme.white,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                // Success message
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'QR Code generated successfully!',
                          style: TextStyle(color: Colors.green),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // QR Code display
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.borderColor),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 280,
                        height: 280,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.qr_code, size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              Text(
                                'QR Code ID:\n${_generatedQRCode!.qrId.substring(0, 8)}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'QR ID: ${_generatedQRCode!.qrId.substring(0, 8)}...',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.greyDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Purity details
                _buildPurityDetailsCard(),
                const SizedBox(height: 24),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          // TODO: Implement print functionality
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Print functionality coming soon')),
                          );
                        },
                        icon: const Icon(Icons.print),
                        label: const Text('Print QR'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _generatedQRCode = null;
                            _selectedPurityTest = null;
                            _manufacturerName = '';
                          });
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('New QR'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Build purity details card
  Widget _buildPurityDetailsCard() {
    if (_generatedQRCode == null) return const SizedBox.shrink();

    final test = _generatedQRCode!.purityTest;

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
            'Purity Test Details',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _buildDetailRow('Product Name', test.productName),
          _buildDetailRow('Purity Score', '${test.purity.toStringAsFixed(2)}%'),
          _buildDetailRow('Status', test.status.toString().split('.').last.toUpperCase()),
          _buildDetailRow('pH Level', test.ph.toStringAsFixed(2)),
          _buildDetailRow('Fat Content', '${test.fat.toStringAsFixed(1)}%'),
          _buildDetailRow('Protein', '${test.protein.toStringAsFixed(1)}%'),
          _buildDetailRow('Test Date', test.testDate.toString().split(' ')[0]),
        ],
      ),
    );
  }

  /// Build detail row
  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.greyDark)),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// QR Code History Screen
class _QRCodeHistoryScreen extends StatefulWidget {
  const _QRCodeHistoryScreen({Key? key}) : super(key: key);

  @override
  State<_QRCodeHistoryScreen> createState() => _QRCodeHistoryScreenState();
}

class _QRCodeHistoryScreenState extends State<_QRCodeHistoryScreen> {
  late DatabaseService _dbService;
  late FirebaseFirestore _firestore;
  List<QRCodeDataModel> _qrCodes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _firestore = FirebaseFirestore.instance;
    _loadQRCodes();
  }

  /// Load QR codes
  Future<void> _loadQRCodes() async {
    try {
      final manufacturerId = _firestore.app.options.projectId;
      final qrCodes = await _dbService.getQRCodesByManufacturer(manufacturerId);
      setState(() {
        _qrCodes = qrCodes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading QR codes: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_qrCodes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.qr_code,
              size: 64,
              color: AppTheme.greyLight,
            ),
            const SizedBox(height: 16),
            const Text('No QR codes generated yet'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _qrCodes.length,
      itemBuilder: (context, index) {
        final qrCode = _qrCodes[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const Icon(Icons.qr_code_2),
            title: Text(qrCode.productName),
            subtitle: Text('Purity: ${qrCode.purityTest.purity.toStringAsFixed(1)}%'),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () {
              // Show QR code details
              _showQRCodeDetails(qrCode);
            },
          ),
        );
      },
    );
  }

  /// Show QR code details
  void _showQRCodeDetails(QRCodeDataModel qrCode) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(qrCode.productName),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.qr_code, size: 48, color: Colors.grey),
                      const SizedBox(height: 8),
                      Text(
                        'ID: ${qrCode.qrId.substring(0, 6)}',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('QR ID: ${qrCode.qrId}'),
              Text('Purity: ${qrCode.purityTest.purity.toStringAsFixed(2)}%'),
              Text('Status: ${qrCode.purityTest.status.toString().split('.').last}'),
              Text('Generated: ${qrCode.generatedAt}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
