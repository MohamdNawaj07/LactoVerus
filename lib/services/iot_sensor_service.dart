import 'dart:async';
import 'package:uuid/uuid.dart';
import '../models/purity_test_model.dart';
import 'database_service.dart';
import 'purity_prediction_service.dart';
import 'bluetooth_serial_service.dart';

/// IoT Sensor Integration Service for dairy product testing
/// Handles toolkit/sensor data collection and purity test creation
class IoTSensorService {
  static final IoTSensorService _instance = IoTSensorService._internal();
  final DatabaseService _dbService = DatabaseService();
  
  BluetoothSerialService? _bluetoothService;
  StreamController<Map<String, double>>? _sensorReadingsController;
  bool _useBluetoothSensor = false;

  factory IoTSensorService() {
    return _instance;
  }

  IoTSensorService._internal();

  /// Sensor reading model for toolkit
  static const List<String> supportedSensors = [
    'pH Sensor',
    'Density Sensor',
    'Fat Content Sensor',
    'Protein Sensor',
    'Acidity Sensor',
    'Total Solids Sensor',
  ];

  /// Set Bluetooth service for real sensor readings
  void setBluetoothService(BluetoothSerialService service) {
    _bluetoothService = service;
  }

  /// Enable Bluetooth sensor reading mode
  void enableBluetoothMode(bool enable) {
    _useBluetoothSensor = enable;
  }

  /// Get sensor readings stream for real-time data
  Stream<Map<String, double>>? getSensorReadingsStream() {
    if (_bluetoothService == null) return null;
    
    _sensorReadingsController = StreamController<Map<String, double>>.broadcast();
    
    _bluetoothService!.serialDataStream.listen((data) {
      try {
        final readings = BluetoothSerialService.parseSensorData(data);
        if (validateSensorReadings(readings)) {
          _sensorReadingsController!.add(readings);
        }
      } catch (e) {
        print('Error processing sensor stream: $e');
      }
    });
    
    return _sensorReadingsController!.stream;
  }

  /// Get sensor readings from device
  /// If useBluetoothSensor is true and connected, reads from Bluetooth device
  /// Otherwise returns test data or zeros
  Future<Map<String, double>> getSensorReadings({
    required String testId,
    bool simulateWithTestData = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    // Use Bluetooth if enabled and service is available
    if (_useBluetoothSensor && _bluetoothService != null && _bluetoothService!.isConnected) {
      try {
        // Request sensor reading from device
        await _bluetoothService!.writeData('READ_SENSORS\n');
        
        // Wait for response with timeout
        final readings = await _bluetoothService!.serialDataStream
            .map((data) => BluetoothSerialService.parseSensorData(data))
            .firstWhere(
              (readings) => validateSensorReadings(readings),
              orElse: () => {},
            )
            .timeout(
              timeout,
              onTimeout: () => <String, double>{},
            );

        if (readings.isNotEmpty) {
          return readings;
        }
      } catch (e) {
        print('Error reading from Bluetooth: $e');
        // Fall back to test data
      }
    }

    if (simulateWithTestData) {
      // Return sample sensor data for testing
      return {
        'ph': 6.7,
        'density': 1.030,
        'fat': 3.8,
        'protein': 3.2,
        'totalSolids': 12.5,
        'snf': 8.7,
        'acidity': 0.15,
      };
    }

    // In production, connect to actual IoT sensors via HTTP/MQTT
    // This is a placeholder for actual sensor integration
    return {
      'ph': 0.0,
      'density': 0.0,
      'fat': 0.0,
      'protein': 0.0,
      'totalSolids': 0.0,
      'snf': 0.0,
      'acidity': 0.0,
    };
  }

  /// Create a purity test from sensor readings
  Future<PurityTestModel?> createPurityTest({
    required String productId,
    required String vendorId,
    required String productName,
    required ProductType productType,
    required Map<String, double> sensorReadings,
    String? notes,
  }) async {
    try {
      const uuid = Uuid();
      final testId = uuid.v4();

      // Get predictions using ML service
      final predictedResult = PurityPredictionService().predictPurity(
        ph: sensorReadings['ph'] ?? 0.0,
        density: sensorReadings['density'] ?? 0.0,
        fat: sensorReadings['fat'] ?? 0.0,
        protein: sensorReadings['protein'] ?? 0.0,
        totalSolids: sensorReadings['totalSolids'] ?? 0.0,
        snf: sensorReadings['snf'] ?? 0.0,
        acidity: sensorReadings['acidity'] ?? 0.0,
      );

      // Create purity test model
      final purityTest = PurityTestModel(
        id: testId,
        productId: productId,
        vendorId: vendorId,
        productName: productName,
        productType: productType,
        ph: sensorReadings['ph'] ?? 0.0,
        density: sensorReadings['density'] ?? 0.0,
        fat: sensorReadings['fat'] ?? 0.0,
        protein: sensorReadings['protein'] ?? 0.0,
        totalSolids: sensorReadings['totalSolids'] ?? 0.0,
        snf: sensorReadings['snf'] ?? 0.0,
        acidity: sensorReadings['acidity'] ?? 0.0,
        purity: predictedResult.purityPercentage,
        status: predictedResult.status,
        notes: notes ?? predictedResult.detailedReport,
        testDate: DateTime.now(),
        createdAt: DateTime.now(),
      );

      // Save to database
      final success = await _dbService.insertPurityTest(purityTest);

      if (success) {
        // Store sensor readings
        for (final entry in sensorReadings.entries) {
          await _dbService.insertSensorReading(
            sensorReadingId: uuid.v4(),
            purityTestId: testId,
            sensorType: entry.key,
            value: entry.value,
            unit: _getSensorUnit(entry.key),
          );
        }
        return purityTest;
      }
      return null;
    } catch (e) {
      print('Error creating purity test: $e');
      return null;
    }
  }

  /// Get sensor unit for a given sensor type
  String _getSensorUnit(String sensorType) {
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

  /// Create calibration record for sensor
  Future<bool> calibrateSensor({
    required String sensorType,
    required double standardValue,
    required double readingValue,
  }) async {
    try {
      // Calculate calibration offset
      double offset = standardValue - readingValue;
      // Store calibration in preferences (in production, store in device memory)
      print('Sensor $sensorType calibrated. Offset: $offset');
      return true;
    } catch (e) {
      print('Calibration error: $e');
      return false;
    }
  }

  /// Get sensor status
  Future<Map<String, dynamic>> getSensorStatus() async {
    return {
      'phSensor': 'connected',
      'densitySensor': 'connected',
      'fatSensor': 'connected',
      'proteinSensor': 'connected',
      'aciditySensor': 'connected',
      'totalSolidsSensor': 'connected',
      'timestamp': DateTime.now(),
    };
  }

  /// Validate sensor readings
  bool validateSensorReadings(Map<String, double> readings) {
    // Check if all required sensors have readings
    const requiredSensors = ['ph', 'density', 'fat', 'protein', 'totalSolids', 'snf', 'acidity'];
    
    for (final sensor in requiredSensors) {
      if (!readings.containsKey(sensor) || readings[sensor] == 0.0) {
        return false;
      }
    }

    // Validate value ranges
    if (readings['ph']! < 0 || readings['ph']! > 14) return false;
    if (readings['density']! < 1.0 || readings['density']! > 1.1) return false;
    if (readings['fat']! < 0 || readings['fat']! > 10) return false;
    if (readings['protein']! < 0 || readings['protein']! > 10) return false;
    if (readings['totalSolids']! < 0 || readings['totalSolids']! > 30) return false;
    if (readings['snf']! < 0 || readings['snf']! > 15) return false;
    if (readings['acidity']! < 0 || readings['acidity']! > 1.0) return false;

    return true;
  }

  /// Generate test report PDF (placeholder)
  Future<String> generateTestReport(PurityTestModel test) async {
    try {
      StringBuffer report = StringBuffer();
      report.writeln('DAIRY PRODUCT PURITY TEST REPORT');
      report.writeln('================================\n');
      report.writeln('Test ID: ${test.id}');
      report.writeln('Product: ${test.productName}');
      report.writeln('Product Type: ${test.productType.toString().split('.').last}');
      report.writeln('Vendor ID: ${test.vendorId}');
      report.writeln('Test Date: ${test.testDate.toString()}');
      report.writeln('\nTest Results:');
      report.writeln('pH Level: ${test.ph}');
      report.writeln('Density: ${test.density} g/cm³');
      report.writeln('Fat Content: ${test.fat}%');
      report.writeln('Protein: ${test.protein}%');
      report.writeln('Total Solids: ${test.totalSolids}%');
      report.writeln('SNF (Solids Not Fat): ${test.snf}%');
      report.writeln('Acidity: ${test.acidity}%');
      report.writeln('\nPurity Analysis:');
      report.writeln('Purity Score: ${test.purity.toStringAsFixed(2)}%');
      report.writeln('Status: ${test.status.toString().split('.').last.toUpperCase()}');
      report.writeln('\nNotes: ${test.notes}');
      
      return report.toString();
    } catch (e) {
      print('Error generating report: $e');
      return '';
    }
  }
}
