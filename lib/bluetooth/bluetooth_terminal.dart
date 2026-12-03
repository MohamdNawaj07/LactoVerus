import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/theme.dart';

/// Bluetooth Terminal for IoT Sensor Data Collection using flutter_blue_plus
/// Supports device discovery, connection, and real-time sensor data reading
class BluetoothTerminalScreen extends StatefulWidget {
  final bool isVendor;  // True for vendor portal, false for manufacturer
  final Function(Map<String, dynamic>)? onSensorDataReceived;  // Callback when sensor data is received
  
  const BluetoothTerminalScreen({
    Key? key,
    this.isVendor = true,
    this.onSensorDataReceived,
  }) : super(key: key);

  @override
  State<BluetoothTerminalScreen> createState() =>
      _BluetoothTerminalScreenState();
}

class _BluetoothTerminalScreenState extends State<BluetoothTerminalScreen> {
  List<ScanResult> _scanResults = [];
  BluetoothDevice? _selectedDevice;
  bool _isConnected = false;
  bool _isScanning = false;
  final Set<String> _foundDeviceIds = {};
  final List<String> _logs = [];
  final TextEditingController _commandController = TextEditingController();
  Map<String, double> _sensorData = {};
  BluetoothCharacteristic? _writeCharacteristic;
  BluetoothCharacteristic? _readCharacteristic;
  DateTime? _lastSavedTime;

  @override
  void initState() {
    super.initState();
    _initBluetooth();
  }

  /// Initialize Bluetooth and request permissions
  Future<void> _initBluetooth() async {
    try {
      // Request permissions
      final bluetoothStatus = await Permission.bluetooth.request();
      final bluetoothScanStatus = await Permission.bluetoothScan.request();
      final bluetoothConnectStatus = await Permission.bluetoothConnect.request();
      final locationStatus = await Permission.location.request();

      if (!bluetoothStatus.isGranted || !bluetoothScanStatus.isGranted || 
          !bluetoothConnectStatus.isGranted || !locationStatus.isGranted) {
        _addLog('❌ Permissions not granted');
        return;
      }

      _addLog('✅ Permissions granted');
      
      // Check if Bluetooth is supported
      if (await FlutterBluePlus.isSupported == false) {
        _addLog('❌ Bluetooth not supported on this device');
        return;
      }

      _addLog('✅ Bluetooth supported');

      // Load paired devices
      _loadPairedDevices();
    } catch (e) {
      _addLog('❌ Error initializing Bluetooth: $e');
    }
  }

  /// Load previously paired devices
  Future<void> _loadPairedDevices() async {
    try {
      final devices = await FlutterBluePlus.bondedDevices;
      _addLog('Found ${devices.length} paired devices');
      for (var device in devices) {
        _addLog('  - ${device.platformName}');
      }
    } catch (e) {
      _addLog('❌ Error loading paired devices: $e');
    }
  }

  /// Start device discovery scan
  Future<void> _startDiscovery() async {
    try {
      setState(() {
        _isScanning = true;
        _scanResults = [];
        _foundDeviceIds.clear();
      });

      _addLog('🔍 Starting device scan...');

      // Start scanning
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 10),
      );

      // Listen to scan results
      FlutterBluePlus.scanResults.listen((results) {
        if (!mounted) return;
        setState(() {
          _scanResults = results;
        });

        for (ScanResult r in results) {
          String name = r.device.platformName;
          if (name.isEmpty && r.advertisementData.advName.isNotEmpty) {
            name = r.advertisementData.advName;
          }
          if (name.isNotEmpty && !_foundDeviceIds.contains(r.device.remoteId.toString())) {
            _foundDeviceIds.add(r.device.remoteId.toString());
            _addLog('Found: $name (${r.device.remoteId})');
          }
        }
      });

      // Stop scanning after timeout
      FlutterBluePlus.isScanning.listen((value) {
        if (!value) {
          setState(() => _isScanning = false);
          _addLog('✅ Scan completed. Found ${_scanResults.length} devices');
        }
      });
    } catch (e) {
      _addLog('❌ Error starting scan: $e');
      setState(() => _isScanning = false);
    }
  }

  /// Connect to a specific device
  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      setState(() => _selectedDevice = device);
      _addLog('🔌 Connecting to ${device.platformName}...');

      await device.connect();
      setState(() => _isConnected = true);
      _addLog('✅ Connected to ${device.platformName}');

      // Discover services
      List<BluetoothService> services = await device.discoverServices();
      _addLog('Found ${services.length} services');

      // Find read/write characteristics
      for (BluetoothService service in services) {
        for (BluetoothCharacteristic characteristic in service.characteristics) {
          // Look for characteristics that support read and notify
          if (characteristic.properties.read && _readCharacteristic == null) {
            _readCharacteristic = characteristic;
            _addLog('Found read characteristic: ${characteristic.uuid}');
          }
          if ((characteristic.properties.write || characteristic.properties.writeWithoutResponse) && _writeCharacteristic == null) {
            _writeCharacteristic = characteristic;
            _addLog('Found write characteristic: ${characteristic.uuid}');
          }
          // Listen for data streams on notify characteristics
          if (characteristic.properties.notify) {
            try {
              if (!characteristic.isNotifying) {
                await characteristic.setNotifyValue(true);
              }
              // It's important to only listen to onValueReceived once per characteristic,
              // but flutter_blue_plus handles subsequent listens.
              characteristic.onValueReceived.listen((event) {
                _onDataReceived(event);
              });
              _addLog('Subscribed: ${characteristic.uuid}');
            } catch (e) {
              _addLog('Error enabling notifications: $e');
            }
          }
        }
      }

      // Start listening for data
      _startListeningToDevice();
    } catch (e) {
      _addLog('❌ Connection error: $e');
      setState(() => _isConnected = false);
    }
  }

  /// Start listening to device for incoming data
  void _startListeningToDevice() {
    if (_selectedDevice == null) return;
    _addLog('👂 Listening for device data...');
  }

  /// Handle data received from device
  void _onDataReceived(List<int> data) {
    try {
      final String dataStr = String.fromCharCodes(data);
      _addLog('📨 Received: $dataStr');

      // Parse sensor data
      _parseSensorData(dataStr);
    } catch (e) {
      _addLog('❌ Error parsing data: $e');
    }
  }

  /// Parse sensor data from CSV or JSON format
  void _parseSensorData(String data) {
    try {
      final Map<String, double> readings = {};

      // Try parsing as JSON first
      if (data.trim().startsWith('{')) {
        final jsonData = jsonDecode(data) as Map<String, dynamic>;
        jsonData.forEach((key, value) {
          if (value is num) {
            readings[key] = value.toDouble();
          }
        });
      } else if (data.contains('\n') && (data.contains('pH') || data.contains('TDS') || data.contains('Turbidity'))) {
        // Multi-line format from specific sensors
        final lines = data.split('\n');
        for (String line in lines) {
          if (line.contains(':')) {
            final parts = line.split(':');
            final key = parts[0].trim().toLowerCase();
            final valueStr = parts.sublist(1).join(':').trim();
            
            String mappedKey = '';
            if (key.contains('ph')) mappedKey = 'ph';
            else if (key.contains('tds')) mappedKey = 'tds';
            else if (key.contains('turbidity') || key.contains('density')) mappedKey = 'density';
            else if (key.contains('fat')) mappedKey = 'fat';
            else if (key.contains('temperature')) mappedKey = 'temperature';
            
            if (mappedKey.isNotEmpty) {
              final String numericPart = valueStr.split(' ')[0]; // Handle cases like "166.2 ppm"
              final val = double.tryParse(numericPart);
              if (val != null) {
                readings[mappedKey] = val;
              }
            }
          }
        }
      } else {
        // Parse as CSV format: "ph:6.7,density:1.030,fat:3.8,..."
        final pairs = data.trim().split(',');
        for (String pair in pairs) {
          final parts = pair.split(':');
          if (parts.length == 2) {
            final key = parts[0].trim();
            final valueStr = parts[1].trim();
            final String numericPart = valueStr.split(' ')[0];
            final value = double.tryParse(numericPart);
            if (value != null) {
              readings[key] = value;
            }
          }
        }
      }

      if (readings.isNotEmpty) {
        setState(() => _sensorData = readings);
        _addLog('✅ Parsed ${readings.length} sensor parameters');

        // Auto-save parsed full reading block to database if substantial
        if (readings.length >= 2) {
          _saveDataToFirestore(readings);
        }

        // Validate readings
        if (_validateSensorReadings(readings)) {
          _addLog('✅ Sensor readings validated');
          // Trim to 2 decimal places for display
          final displayReadings = <String, double>{};
          readings.forEach((key, value) {
            displayReadings[key] = double.parse(value.toStringAsFixed(2));
          });
          widget.onSensorDataReceived?.call(displayReadings);
        } else {
          _addLog('⚠️ Some sensor values out of expected range');
        }
      }
    } catch (e) {
      _addLog('❌ Error parsing sensor data: $e');
    }
  }

  /// Save full sensor data parsing directly to DB
  Future<void> _saveDataToFirestore(Map<String, double> readings) async {
    try {
      final now = DateTime.now();
      // Throttle saves to once every 10 seconds to avoid spamming Firestore
      if (_lastSavedTime != null && now.difference(_lastSavedTime!).inSeconds < 10) {
        return;
      }
      _lastSavedTime = now;

      final user = FirebaseAuth.instance.currentUser;
      final userId = user?.uid ?? 'unknown_user';
      final userName = user?.displayName ?? user?.email ?? 'Unknown User';
      
      String deviceNameStr = _selectedDevice?.platformName ?? '';
      if (deviceNameStr.isEmpty && _selectedDevice != null) {
         deviceNameStr = _selectedDevice!.remoteId.toString();
      }
      if (deviceNameStr.isEmpty) deviceNameStr = 'Unknown Device';
      
      await FirebaseFirestore.instance.collection('sensor_logs').add({
        'userId': userId,
        'userName': userName,
        'deviceName': deviceNameStr,
        'readings': readings,
        'timestamp': FieldValue.serverTimestamp(),
      });
      _addLog('💾 Saved to DB for $userName');
    } catch (e) {
      _addLog('❌ DB Save error: $e');
    }
  }

  /// Validate sensor readings are within expected ranges
  bool _validateSensorReadings(Map<String, double> readings) {
    // Basic validation for dairy sensor values
    final validRanges = {
      'ph': (6.0, 7.0),
      'density': (1.000, 1.040),
      'fat': (0.0, 8.0),
      'protein': (2.5, 4.0),
      'totalSolids': (10.0, 15.0),
      'snf': (7.0, 9.0),
      'acidity': (0.10, 0.20),
    };

    for (var entry in readings.entries) {
      if (validRanges.containsKey(entry.key)) {
        final (min, max) = validRanges[entry.key]!;
        if (entry.value < min || entry.value > max) {
          _addLog('⚠️ ${entry.key}: ${entry.value} (expected $min-$max)');
        }
      }
    }
    return true;
  }

  /// Send data to connected device
  Future<void> _sendData(String data) async {
    if (_writeCharacteristic == null || _selectedDevice == null) {
      _addLog('❌ Not connected to device');
      return;
    }

    try {
      await _writeCharacteristic!.write(
        utf8.encode(data),
        withoutResponse: !_writeCharacteristic!.properties.write,
      );
      _addLog('📤 Sent: $data');
    } catch (e) {
      _addLog('❌ Error sending data: $e');
    }
  }

  /// Disconnect from device
  Future<void> _disconnectFromDevice() async {
    if (_selectedDevice == null) return;

    try {
      await _selectedDevice!.disconnect();
      setState(() {
        _isConnected = false;
        _selectedDevice = null;
        _sensorData = {};
      });
      _addLog('✅ Disconnected');
    } catch (e) {
      _addLog('❌ Error disconnecting: $e');
    }
  }

  /// Add log message
  void _addLog(String message) {
    setState(() {
      _logs.add('${DateTime.now().toIso8601String().split('T')[1].split('.')[0]} - $message');
      // Keep only last 100 logs
      if (_logs.length > 100) {
        _logs.removeAt(0);
      }
    });
  }

  @override
  void dispose() {
    _commandController.dispose();
    FlutterBluePlus.stopScan();
    if (_isConnected && _selectedDevice != null) {
      _selectedDevice!.disconnect();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bluetooth Sensor Terminal'),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Connected device status
          if (_selectedDevice != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: _isConnected ? Colors.green.shade50 : Colors.grey.shade100,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connected Device',
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                      ),
                      Text(
                        _selectedDevice!.platformName,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _isConnected ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: _disconnectFromDevice,
                    icon: const Icon(Icons.close),
                    label: const Text('Disconnect'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                  ),
                ],
              ),
            )
          else
            // Scan devices section
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Available Devices',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 150,
                    child: _scanResults.isEmpty
                        ? Center(
                            child: _isScanning
                                ? const CircularProgressIndicator()
                                : Text(
                                    'No devices found. Tap "Scan" to search.',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                          )
                        : ListView.builder(
                            itemCount: _scanResults.length,
                            itemBuilder: (context, index) {
                                final result = _scanResults[index];
                                String displayName = result.device.platformName;
                                if (displayName.isEmpty && result.advertisementData.advName.isNotEmpty) {
                                  displayName = result.advertisementData.advName;
                                }
                                return ListTile(
                                  title: Text(displayName.isEmpty
                                      ? result.device.remoteId.toString()
                                      : displayName),
                                  subtitle: Text('RSSI: ${result.rssi}'),
                                  onTap: () => _connectToDevice(result.device),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isScanning ? null : _startDiscovery,
                      icon: _isScanning
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.bluetooth_searching),
                      label: Text(_isScanning ? 'Scanning...' : 'Scan Devices'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Sensor data display
          if (_sensorData.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sensor Data',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._sensorData.entries.map((e) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                e.key,
                                style: GoogleFonts.poppins(fontSize: 11),
                              ),
                              Text(
                                e.value.toStringAsFixed(2),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ),

          // Data log
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade900,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade700),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Terminal Log',
                    style: GoogleFonts.inconsolata(
                      fontSize: 11,
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      reverse: true,
                      itemCount: _logs.length,
                      itemBuilder: (context, index) {
                        final logIndex = _logs.length - 1 - index;
                        return Text(
                          _logs[logIndex],
                          style: GoogleFonts.inconsolata(
                            fontSize: 10,
                            color: Colors.green,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Command input
          if (_isConnected)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commandController,
                      decoration: InputDecoration(
                        hintText: 'Enter command...',
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      if (_commandController.text.isNotEmpty) {
                        _sendData(_commandController.text);
                        _commandController.clear();
                      }
                    },
                    icon: const Icon(Icons.send),
                    label: const Text('Send'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
