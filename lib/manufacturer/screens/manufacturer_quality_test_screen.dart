import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../../models/purity_test_model.dart';
import '../../services/database_service.dart';
import '../../services/iot_sensor_service.dart';
import '../../services/purity_prediction_service.dart';
import '../../services/bluetooth_serial_service.dart';
import '../../core/theme.dart';
import '../../core/constants.dart';
import '../../widgets/bluetooth_terminal_widget.dart';

/// Manufacturer Quality Test Screen
/// Allows manufacturers to perform quality tests on products before distribution
class ManufacturerQualityTestScreen extends StatefulWidget {
  final String manufacturerId;
  final String manufacturerName;

  const ManufacturerQualityTestScreen({
    Key? key,
    required this.manufacturerId,
    required this.manufacturerName,
  }) : super(key: key);

  @override
  State<ManufacturerQualityTestScreen> createState() =>
      _ManufacturerQualityTestScreenState();
}

class _ManufacturerQualityTestScreenState
    extends State<ManufacturerQualityTestScreen> {
  late DatabaseService _dbService;
  late IoTSensorService _sensorService;
  BluetoothSerialService? _bluetoothService;
  final _formKey = GlobalKey<FormState>();

  // Form fields
  String _productName = '';
  ProductType _productType = ProductType.unsealed;
  String _batchNumber = '';
  DateTime _productionDate = DateTime.now();
  bool _isTesting = false;
  bool _useBluetoothSensor = false;
  bool _isBluetoothConnected = false;
  String _connectedDeviceName = '';
  Map<String, double> _sensorReadings = {};
  PurityPredictionResult? _predictionResult;
  int _selectedTabIndex = 0;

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
          title: const Text('Select Quality Testing Device'),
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

  /// Start quality test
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

          // Predict quality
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
            const SnackBar(content: Text('Quality test completed!')),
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

  /// Save quality test result
  Future<void> _saveTestResult() async {
    try {
      if (_predictionResult != null) {
        const uuid = Uuid();
        final productId = uuid.v4();

        final test = await _sensorService.createPurityTest(
          productId: productId,
          vendorId: widget.manufacturerId,
          productName: _productName,
          productType: _productType,
          sensorReadings: _sensorReadings,
          notes: 'Manufacturer Quality Test - Batch: $_batchNumber\n${_predictionResult!.detailedReport}',
        );

        if (test != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Quality test result saved successfully!'),
              backgroundColor: Colors.green,
            ),
          );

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
      _batchNumber = '';
      _productionDate = DateTime.now();
      _sensorReadings = {};
      _predictionResult = null;
    });
  }

  @override
  void dispose() {
    if (_bluetoothService != null) {
      _bluetoothService!.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Quality Testing'),
        centerTitle: true,
        elevation: 0,
      ),
      body: _selectedTabIndex == 0
          ? _CreateTestScreen(
              manufacturerId: widget.manufacturerId,
              manufacturerName: widget.manufacturerName,
              bluetoothService: _bluetoothService,
              isBluetoothConnected: _isBluetoothConnected,
              connectedDeviceName: _connectedDeviceName,
              onSelectDevice: _selectBluetoothDevice,
              onDisconnect: _disconnectBluetoothDevice,
              onTestComplete: (readings, result) {
                setState(() {
                  _sensorReadings = readings;
                  _predictionResult = result;
                });
              },
            )
          : _TestHistoryScreen(manufacturerId: widget.manufacturerId),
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

/// Create Quality Test Screen
class _CreateTestScreen extends StatefulWidget {
  final String manufacturerId;
  final String manufacturerName;
  final BluetoothSerialService? bluetoothService;
  final bool isBluetoothConnected;
  final String connectedDeviceName;
  final VoidCallback onSelectDevice;
  final VoidCallback onDisconnect;
  final Function(Map<String, double>, PurityPredictionResult) onTestComplete;

  const _CreateTestScreen({
    Key? key,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.bluetoothService,
    required this.isBluetoothConnected,
    required this.connectedDeviceName,
    required this.onSelectDevice,
    required this.onDisconnect,
    required this.onTestComplete,
  }) : super(key: key);

  @override
  State<_CreateTestScreen> createState() => _CreateTestScreenState();
}

class _CreateTestScreenState extends State<_CreateTestScreen> {
  late DatabaseService _dbService;
  late IoTSensorService _sensorService;
  final _formKey = GlobalKey<FormState>();

  // Form fields
  String _productName = '';
  ProductType _productType = ProductType.unsealed;
  String _batchNumber = '';
  DateTime _productionDate = DateTime.now();
  bool _isTesting = false;
  Map<String, double> _sensorReadings = {};
  PurityPredictionResult? _predictionResult;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _sensorService = IoTSensorService();
  }

  /// Start quality test
  Future<void> _startTest() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      setState(() {
        _isTesting = true;
      });

      try {
        final readings = await _sensorService.getSensorReadings(
          testId: const Uuid().v4(),
          simulateWithTestData: !widget.isBluetoothConnected,
        );

        if (_sensorService.validateSensorReadings(readings)) {
          setState(() {
            _sensorReadings = readings;
          });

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

          widget.onTestComplete(readings, result);

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Quality test completed!')),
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

        await _sensorService.createPurityTest(
          productId: productId,
          vendorId: widget.manufacturerId,
          productName: _productName,
          productType: _productType,
          sensorReadings: _sensorReadings,
          notes: 'Manufacturer QC - Batch: $_batchNumber | Date: ${_productionDate.toString().split(' ')[0]}\n${_predictionResult!.detailedReport}',
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quality test saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        _resetForm();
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
      _batchNumber = '';
      _productionDate = DateTime.now();
      _sensorReadings = {};
      _predictionResult = null;
    });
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
            'Perform Quality Test',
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

                  // Batch number
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Batch Number',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.tag),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter batch number';
                      }
                      return null;
                    },
                    onSaved: (value) {
                      _sensorReadings['batchNumber'] = 0.0; // Placeholder
                    },
                  ),
                  const SizedBox(height: 16),

                  // Production date
                  InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _productionDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        setState(() {
                          _productionDate = date;
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today),
                          const SizedBox(width: 12),
                          Text(
                            'Date: ${_productionDate.toString().split(' ')[0]}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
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
                  if (widget.isBluetoothConnected && widget.bluetoothService != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quality Testing Sensor Terminal',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 200,
                          child: BluetoothTerminalWidget(
                            bluetoothService: widget.bluetoothService!,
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
                      label: Text(_isTesting ? 'Testing...' : 'Start Quality Test'),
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

                // Quality score
                _buildQualityScoreCard(),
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
          color: widget.isBluetoothConnected ? Colors.green : Colors.blue,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bluetooth,
                color: widget.isBluetoothConnected ? Colors.green : Colors.blue,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quality Testing Sensor Device',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.isBluetoothConnected
                          ? 'Connected: ${widget.connectedDeviceName}'
                          : 'Tap to connect a testing device',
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
                  onPressed: widget.isBluetoothConnected
                      ? null
                      : widget.onSelectDevice,
                  icon: const Icon(Icons.bluetooth_connected),
                  label: const Text('Connect Device'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.isBluetoothConnected
                        ? Colors.grey
                        : Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              if (widget.isBluetoothConnected) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: widget.onDisconnect,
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
                const SizedBox(height: 4),
                Text(
                  'Quality Status',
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
    );
  }

  /// Build quality score card
  Widget _buildQualityScoreCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.purple.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quality Score',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _predictionResult!.purityPercentage / 100,
                    minHeight: 12,
                    backgroundColor: Colors.grey[300],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _predictionResult!.purityPercentage >= 80
                          ? Colors.green
                          : _predictionResult!.purityPercentage >= 60
                              ? Colors.orange
                              : Colors.red,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                '${_predictionResult!.purityPercentage.toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Build recommendations card
  Widget _buildRecommendationsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recommendations',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _predictionResult!.recommendations.isEmpty
                ? 'No issues detected'
                : _predictionResult!.recommendations.join('\n'),
            style: const TextStyle(fontSize: 14),
          ),
        ],
      ),
    );
  }

}

/// Test History Screen
class _TestHistoryScreen extends StatefulWidget {
  final String manufacturerId;

  const _TestHistoryScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<_TestHistoryScreen> createState() => _TestHistoryScreenState();
}

class _TestHistoryScreenState extends State<_TestHistoryScreen> {
  late DatabaseService _dbService;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quality Test History',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history,
                      size: 64,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No test history yet',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
