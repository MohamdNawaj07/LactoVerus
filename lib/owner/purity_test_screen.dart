import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/purity_test_model.dart';
import '../services/database_service.dart';
import '../services/iot_sensor_service.dart';
import '../services/purity_prediction_service.dart';
import '../services/bluetooth_serial_service.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../widgets/custom_button.dart';
import '../widgets/bluetooth_terminal_widget.dart';

/// Purity Test Screen for vendors
/// Allows vendors to perform purity tests and view results
class PurityTestScreen extends StatefulWidget {
  final String vendorId;
  final String vendorName;

  const PurityTestScreen({
    Key? key,
    required this.vendorId,
    required this.vendorName,
  }) : super(key: key);

  @override
  State<PurityTestScreen> createState() => _PurityTestScreenState();
}

class _PurityTestScreenState extends State<PurityTestScreen> {
  late DatabaseService _dbService;
  late IoTSensorService _sensorService;
  late PurityPredictionService _predictionService;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _sensorService = IoTSensorService();
    _predictionService = PurityPredictionService();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dairy Purity Testing'),
        centerTitle: true,
        elevation: 0,
      ),
      body: _selectedTabIndex == 0
          ? _CreateTestScreen(
              vendorId: widget.vendorId,
              vendorName: widget.vendorName,
            )
          : _TestHistoryScreen(vendorId: widget.vendorId),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        onTap: (index) {
          setState(() {
            _selectedTabIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle),
            label: 'New Test',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'History',
          ),
        ],
      ),
    );
  }
}

/// Create Test Screen
class _CreateTestScreen extends StatefulWidget {
  final String vendorId;
  final String vendorName;

  const _CreateTestScreen({
    Key? key,
    required this.vendorId,
    required this.vendorName,
  }) : super(key: key);

  @override
  State<_CreateTestScreen> createState() => _CreateTestScreenState();
}

class _CreateTestScreenState extends State<_CreateTestScreen> {
  late DatabaseService _dbService;
  late IoTSensorService _sensorService;
  BluetoothSerialService? _bluetoothService;
  final _formKey = GlobalKey<FormState>();

  // Form fields
  String _productName = '';
  ProductType _productType = ProductType.unsealed;
  bool _isTesting = false;
  bool _useBluetoothSensor = false;
  bool _isBluetoothConnected = false;
  String _connectedDeviceName = '';
  Map<String, double> _sensorReadings = {};
  PurityPredictionResult? _predictionResult;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _sensorService = IoTSensorService();
    _checkBluetoothAvailability();
  }

  /// Check if Bluetooth is available
  void _checkBluetoothAvailability() async {
    try {
      final isSupported = await FlutterBluePlus.isSupported;
      if (!isSupported) {
        print('Bluetooth not supported on this device');
      }
    } catch (e) {
      print('Error checking Bluetooth: $e');
    }
  }

  /// Open device selection dialog and connect
  void _selectBluetoothDevice() async {
    try {
      final service = BluetoothSerialService();
      final hasPermission = await service.requestBluetoothPermissions();
      
      if (!hasPermission) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bluetooth permissions required')),
        );
        return;
      }

      // Get paired devices
      final devices = await BluetoothSerialService.getPairedDevices();
      
      if (devices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No paired devices found')),
        );
        return;
      }

      // Show device selection dialog
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Select Sensor Device'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                devices.length,
                (index) => ListTile(
                  leading: const Icon(Icons.bluetooth),
                  title: Text(devices[index].platformName),
                  onTap: () {
                    Navigator.pop(context);
                    _connectToDevice(devices[index]);
                  },
                ),
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  /// Connect to selected Bluetooth device
  void _connectToDevice(BluetoothDevice device) async {
    try {
      final service = BluetoothSerialService();
      final connected = await service.connectToDevice(device);

      if (connected) {
        setState(() {
          _bluetoothService = service;
          _isBluetoothConnected = true;
          _connectedDeviceName = device.platformName;
          _useBluetoothSensor = true;
        });

        // Set Bluetooth service in sensor service
        _sensorService.setBluetoothService(service);
        _sensorService.enableBluetoothMode(true);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connected to ${device.platformName}'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to connect to device')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connection error: $e')),
      );
    }
  }

  /// Disconnect from Bluetooth device
  void _disconnectBluetoothDevice() async {
    if (_bluetoothService != null) {
      await _bluetoothService!.disconnect();
      setState(() {
        _bluetoothService = null;
        _isBluetoothConnected = false;
        _connectedDeviceName = '';
        _useBluetoothSensor = false;
      });

      _sensorService.enableBluetoothMode(false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disconnected from device')),
      );
    }
  }

  /// Start sensor test
  Future<void> _startTest() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      setState(() {
        _isTesting = true;
      });

      try {
        // Get sensor readings from Bluetooth or test data
        final readings = await _sensorService.getSensorReadings(
          testId: const Uuid().v4(),
          simulateWithTestData: !_useBluetoothSensor,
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

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Test completed successfully!')),
          );
        } else {
          setState(() {
            _isTesting = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid sensor readings')),
          );
        }
      } catch (e) {
        setState(() {
          _isTesting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  /// Save test result
  Future<void> _saveTestResult() async {
    try {
      if (_predictionResult != null) {
        const uuid = Uuid();
        final productId = uuid.v4();

        final test = await _sensorService.createPurityTest(
          productId: productId,
          vendorId: widget.vendorId,
          productName: _productName,
          productType: _productType,
          sensorReadings: _sensorReadings,
          notes: _predictionResult!.detailedReport,
        );

        if (test != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Test result saved successfully!')),
          );

          // Reset form
          _resetForm();
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving: $e')),
      );
    }
  }

  /// Reset form
  void _resetForm() {
    _formKey.currentState!.reset();
    setState(() {
      _productName = '';
      _productType = ProductType.unsealed;
      _sensorReadings = {};
      _predictionResult = null;
    });
  }

  @override
  void dispose() {
    // Cleanup Bluetooth service
    if (_bluetoothService != null) {
      _bluetoothService!.dispose();
    }
    super.dispose();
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
            'Perform Purity Test',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),



          if (_predictionResult == null)
            // Form for new test
            Form(
              key: _formKey,
              child: Column(
                children: [
                  // Product name
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Product Name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.local_drink),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter product name';
                      }
                      return null;
                    },
                    onSaved: (value) {
                      _productName = value ?? '';
                    },
                  ),
                  const SizedBox(height: 16),

                  // Product type
                  DropdownButtonFormField<ProductType>(
                    decoration: InputDecoration(
                      labelText: 'Product Type',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.category),
                    ),
                    value: _productType,
                    items: const [
                      DropdownMenuItem(
                        value: ProductType.sealed,
                        child: Text('Sealed/Packed'),
                      ),
                      DropdownMenuItem(
                        value: ProductType.unsealed,
                        child: Text('Unsealed/Unpacked'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _productType = value ?? ProductType.unsealed;
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  // Bluetooth Terminal (if connected)
                  if (_isBluetoothConnected && _bluetoothService != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sensor Terminal',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 200,
                          child: BluetoothTerminalWidget(
                            bluetoothService: _bluetoothService!,
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),

                  // Test button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: _isTesting ? null : _startTest,
                      icon: _isTesting
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.science),
                      label: Text(_isTesting ? 'Testing...' : 'Start Test'),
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
            // Test results
            Column(
              children: [
                // Status card
                _buildStatusCard(),
                const SizedBox(height: 20),

                // Purity score
                _buildPurityScoreCard(),
                const SizedBox(height: 20),

                // Sensor readings
                _buildSensorReadingsCard(),
                const SizedBox(height: 20),

                // Adulterants
                if (_predictionResult!.detectedAdulterants.isNotEmpty)
                  _buildAdulterantsCard(),

                if (_predictionResult!.detectedAdulterants.isNotEmpty)
                  const SizedBox(height: 20),

                // Recommendations
                _buildRecommendationsCard(),
                const SizedBox(height: 24),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _saveTestResult,
                        icon: const Icon(Icons.save),
                        label: const Text('Save Result'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _resetForm,
                        icon: const Icon(Icons.refresh),
                        label: const Text('New Test'),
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

  /// Build Bluetooth connection section
  Widget _buildBluetoothSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isBluetoothConnected ? Colors.green : Colors.blue,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bluetooth,
                color: _isBluetoothConnected ? Colors.green : Colors.blue,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bluetooth Sensor',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isBluetoothConnected
                          ? 'Connected: $_connectedDeviceName'
                          : 'Tap to connect a sensor device',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isBluetoothConnected
                      ? null
                      : _selectBluetoothDevice,
                  icon: const Icon(Icons.bluetooth_connected),
                  label: const Text('Connect Device'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isBluetoothConnected
                        ? Colors.grey
                        : Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              if (_isBluetoothConnected) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _disconnectBluetoothDevice,
                    icon: const Icon(Icons.bluetooth_disabled),
                    label: const Text('Disconnect'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Build status card
  Widget _buildStatusCard() {
    final statusColor = _predictionResult!.status == PurityStatus.pure
        ? Colors.green
        : _predictionResult!.status == PurityStatus.mixed
            ? Colors.orange
            : Colors.red;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor),
      ),
      child: Row(
        children: [
          Icon(
            _predictionResult!.status == PurityStatus.pure
                ? Icons.check_circle
                : _predictionResult!.status == PurityStatus.mixed
                    ? Icons.warning
                    : Icons.cancel,
            color: statusColor,
            size: 40,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _predictionResult!.status.toString().split('.').last.toUpperCase(),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
                Text(
                  _getStatusMessage(),
                  style: TextStyle(color: statusColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Get status message
  String _getStatusMessage() {
    if (_predictionResult!.status == PurityStatus.pure) {
      return 'Product is pure and safe';
    } else if (_predictionResult!.status == PurityStatus.mixed) {
      return 'Product may be partially adulterated';
    } else {
      return 'Product is adulterated';
    }
  }

  /// Build purity score card
  Widget _buildPurityScoreCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.greyLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Purity Score',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: _predictionResult!.purityPercentage / 100,
                  minHeight: 8,
                  backgroundColor: Colors.grey[300],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _predictionResult!.status == PurityStatus.pure
                        ? Colors.green
                        : _predictionResult!.status == PurityStatus.mixed
                            ? Colors.orange
                            : Colors.red,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_predictionResult!.purityPercentage.toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Build sensor readings card
  Widget _buildSensorReadingsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.greyLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sensor Readings',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ..._sensorReadings.entries.map((entry) {
            final unit = _getUnit(entry.key);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    entry.key.replaceFirst(entry.key[0], entry.key[0].toUpperCase()),
                    style: const TextStyle(color: AppTheme.greyDark),
                  ),
                  Text(
                    '${entry.value.toStringAsFixed(2)} $unit',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  /// Build adulterants card
  Widget _buildAdulterantsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning, color: Colors.red),
              SizedBox(width: 8),
              Text(
                'Detected Adulterants',
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._predictionResult!.detectedAdulterants.map((adulterant) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '• $adulterant',
                style: const TextStyle(color: Colors.red),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  /// Build recommendations card
  Widget _buildRecommendationsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info, color: Colors.blue),
              SizedBox(width: 8),
              Text(
                'Recommendations',
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._predictionResult!.recommendations.map((rec) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '• $rec',
                style: const TextStyle(color: Colors.blue),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  /// Get unit for sensor
  String _getUnit(String sensorType) {
    const unitMap = {
      'ph': 'pH',
      'density': 'g/cm³',
      'fat': '%',
      'protein': '%',
      'totalSolids': '%',
      'snf': '%',
      'acidity': '%',
    };
    return unitMap[sensorType] ?? 'unit';
  }
}

/// Test History Screen
class _TestHistoryScreen extends StatefulWidget {
  final String vendorId;

  const _TestHistoryScreen({
    Key? key,
    required this.vendorId,
  }) : super(key: key);

  @override
  State<_TestHistoryScreen> createState() => _TestHistoryScreenState();
}

class _TestHistoryScreenState extends State<_TestHistoryScreen> {
  late DatabaseService _dbService;
  List<PurityTestModel> _tests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _loadTests();
  }

  /// Load tests
  Future<void> _loadTests() async {
    try {
      // Only load from database on native platforms - SQLite not available on web
      if (!kIsWeb) {
        final tests = await _dbService.getPurityTestsByVendor(widget.vendorId);
        setState(() {
          _tests = tests;
          _isLoading = false;
        });
      } else {
        // On web, start with empty list
        setState(() {
          _tests = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_tests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 64,
              color: AppTheme.greyLight,
            ),
            const SizedBox(height: 16),
            const Text('No test history'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _tests.length,
      itemBuilder: (context, index) {
        final test = _tests[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            title: Text(test.productName),
            subtitle: Text('Purity: ${test.purity.toStringAsFixed(1)}%'),
            trailing: Icon(
              test.status == PurityStatus.pure ? Icons.check_circle : Icons.warning,
              color: test.status == PurityStatus.pure ? Colors.green : Colors.red,
            ),
          ),
        );
      },
    );
  }
}
