import 'dart:async';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// Bluetooth Serial Communication Service
/// Handles connection to Bluetooth devices and serial data reception
class BluetoothSerialService {
  static final BluetoothSerialService _instance = BluetoothSerialService._internal();
  
  final BluetoothDevice? _device;
  BluetoothCharacteristic? _readCharacteristic;
  BluetoothCharacteristic? _writeCharacteristic;
  
  late StreamController<String> _serialDataController;
  late StreamController<BluetoothConnectionState> _connectionStateController;
  
  bool _isConnected = false;
  
  factory BluetoothSerialService({BluetoothDevice? device}) {
    return _instance;
  }

  BluetoothSerialService._internal({BluetoothDevice? device}) : _device = device {
    _serialDataController = StreamController<String>.broadcast();
    _connectionStateController = StreamController<BluetoothConnectionState>.broadcast();
  }

  /// Get stream of serial data from device
  Stream<String> get serialDataStream => _serialDataController.stream;
  
  /// Get stream of connection state changes
  Stream<BluetoothConnectionState> get connectionStateStream => _connectionStateController.stream;
  
  /// Check if device is connected
  bool get isConnected => _isConnected;

  /// Request Bluetooth permissions
  Future<bool> requestBluetoothPermissions() async {
    try {
      final status = await Permission.bluetooth.request();
      final scanStatus = await Permission.bluetoothScan.request();
      final connectStatus = await Permission.bluetoothConnect.request();
      
      return status.isGranted && scanStatus.isGranted && connectStatus.isGranted;
    } catch (e) {
      print('Error requesting permissions: $e');
      return false;
    }
  }

  /// Scan for Bluetooth devices
  Future<List<ScanResult>> scanForDevices({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      final hasPermission = await requestBluetoothPermissions();
      if (!hasPermission) {
        throw Exception('Bluetooth permissions not granted');
      }

      await FlutterBluePlus.startScan(
        timeout: timeout,
      );

      final results = await FlutterBluePlus.scanResults.first;
      await FlutterBluePlus.stopScan();
      
      return results;
    } catch (e) {
      print('Error scanning for devices: $e');
      rethrow;
    }
  }

  /// Connect to Bluetooth device
  Future<bool> connectToDevice(BluetoothDevice device) async {
    try {
      await device.connect();
      
      // Discover services
      final services = await device.discoverServices();
      
      // Find read and write characteristics
      bool foundReadChar = false;
      bool foundWriteChar = false;
      
      for (final service in services) {
        for (final char in service.characteristics) {
          // Look for readable characteristics
          if (!foundReadChar && (char.properties.read || char.properties.notify)) {
            _readCharacteristic = char;
            foundReadChar = true;
            
            // Enable notifications
            if (char.properties.notify) {
              if (!char.isNotifying) {
                await char.setNotifyValue(true);
              }
              // Listen to value changes
              char.onValueReceived.listen((value) {
                String data = String.fromCharCodes(value);
                _serialDataController.add(data);
              });
            }
          }
          
          // Look for writable characteristics
          if (!foundWriteChar && (char.properties.write || char.properties.writeWithoutResponse)) {
            _writeCharacteristic = char;
            foundWriteChar = true;
          }
        }
      }

      if (!foundReadChar && !foundWriteChar) {
        throw Exception('No suitable characteristics found');
      }

      _isConnected = true;
      _connectionStateController.add(BluetoothConnectionState.connected);
      
      return true;
    } catch (e) {
      print('Error connecting to device: $e');
      _isConnected = false;
      _connectionStateController.add(BluetoothConnectionState.disconnected);
      return false;
    }
  }

  /// Disconnect from device
  Future<bool> disconnect() async {
    try {
      if (_device != null) {
        await _device!.disconnect();
      }
      _isConnected = false;
      _connectionStateController.add(BluetoothConnectionState.disconnected);
      return true;
    } catch (e) {
      print('Error disconnecting: $e');
      return false;
    }
  }

  /// Write data to device
  Future<bool> writeData(String data) async {
    try {
      if (_writeCharacteristic == null) {
        throw Exception('Write characteristic not found');
      }

      List<int> bytes = data.codeUnits;
      await _writeCharacteristic!.write(bytes);
      
      return true;
    } catch (e) {
      print('Error writing data: $e');
      return false;
    }
  }

  /// Read data from device (one-time read)
  Future<String> readData() async {
    try {
      if (_readCharacteristic == null) {
        throw Exception('Read characteristic not found');
      }

      final value = await _readCharacteristic!.read();
      return String.fromCharCodes(value);
    } catch (e) {
      print('Error reading data: $e');
      return '';
    }
  }

  /// Parse sensor data from serial string
  /// Expected format: "pH:6.7,density:1.030,fat:3.8,protein:3.2,totalSolids:12.5,snf:8.7,acidity:0.15"
  static Map<String, double> parseSensorData(String rawData) {
    final readings = <String, double>{
      'ph': 0.0,
      'density': 0.0,
      'fat': 0.0,
      'protein': 0.0,
      'totalSolids': 0.0,
      'snf': 0.0,
      'acidity': 0.0,
    };

    try {
      final parts = rawData.split(',');
      for (final part in parts) {
        final kv = part.split(':');
        if (kv.length == 2) {
          final key = kv[0].trim().toLowerCase();
          final value = double.tryParse(kv[1].trim());
          if (value != null && readings.containsKey(key)) {
            readings[key] = value;
          }
        }
      }
    } catch (e) {
      print('Error parsing sensor data: $e');
    }

    return readings;
  }

  /// Cleanup resources
  void dispose() {
    _serialDataController.close();
    _connectionStateController.close();
  }

  /// Get list of paired devices
  static Future<List<BluetoothDevice>> getPairedDevices() async {
    try {
      // Request Bluetooth permissions first
      final bluetoothStatus = await Permission.bluetooth.request();
      final scanStatus = await Permission.bluetoothScan.request();
      final connectStatus = await Permission.bluetoothConnect.request();
      
      if (!bluetoothStatus.isGranted || !scanStatus.isGranted || !connectStatus.isGranted) {
        print('Bluetooth permissions not granted');
        return [];
      }

      // Check if Bluetooth is supported
      final isSupported = await FlutterBluePlus.isSupported;
      if (!isSupported) {
        print('Bluetooth not supported on this device');
        return [];
      }

      // Get bonded devices (paired devices)
      final devices = await FlutterBluePlus.bondedDevices;
      print('Found ${devices.length} bonded devices');
      for (var device in devices) {
        String name = device.platformName;
        if (name.isEmpty) name = device.remoteId.toString();
        print('  - $name (${device.remoteId})');
      }
      return devices;
    } catch (e) {
      print('Error getting paired devices: $e');
      return [];
    }
  }
}
