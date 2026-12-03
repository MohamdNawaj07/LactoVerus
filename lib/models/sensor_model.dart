import 'package:cloud_firestore/cloud_firestore.dart';

/// Sensor Model for storing real-time sensor data from Blynk IoT
class SensorModel {
  final String id;
  final String productId;
  final double ph; // pH level (optimal: 6.5-6.8)
  final double tds; // Total Dissolved Solids (mg/L)
  final double temperature; // Temperature in Celsius
  final double fat; // Fat content percentage
  final DateTime timestamp;
  final String verificationStatus; // Fresh, Adulterated, or Spoiled

  SensorModel({
    required this.id,
    required this.productId,
    required this.ph,
    required this.tds,
    required this.temperature,
    required this.fat,
    required this.timestamp,
    required this.verificationStatus,
  });

  /// Convert model to JSON for Firestore
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productId': productId,
      'ph': ph,
      'tds': tds,
      'temperature': temperature,
      'fat': fat,
      'timestamp': Timestamp.fromDate(timestamp),
      'verificationStatus': verificationStatus,
    };
  }

  /// Create model from JSON (Firestore)
  factory SensorModel.fromJson(Map<String, dynamic> json) {
    return SensorModel(
      id: json['id'] ?? '',
      productId: json['productId'] ?? '',
      ph: (json['ph'] ?? 0.0).toDouble(),
      tds: (json['tds'] ?? 0.0).toDouble(),
      temperature: (json['temperature'] ?? 0.0).toDouble(),
      fat: (json['fat'] ?? 0.0).toDouble(),
      timestamp: (json['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      verificationStatus: json['verificationStatus'] ?? 'Unknown',
    );
  }

  /// Create model from Bluetooth sensor reading
  factory SensorModel.fromBluetoothReading({
    required String productId,
    required double phValue,
    required double tdsValue,
    required double temperatureValue,
    required double fatValue,
    required String verificationStatus,
  }) {
    return SensorModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      productId: productId,
      ph: phValue,
      tds: tdsValue,
      temperature: temperatureValue,
      fat: fatValue,
      timestamp: DateTime.now(),
      verificationStatus: verificationStatus,
    );
  }

  /// Copy with method for immutability
  SensorModel copyWith({
    String? id,
    String? productId,
    double? ph,
    double? tds,
    double? temperature,
    double? fat,
    DateTime? timestamp,
    String? verificationStatus,
  }) {
    return SensorModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      ph: ph ?? this.ph,
      tds: tds ?? this.tds,
      temperature: temperature ?? this.temperature,
      fat: fat ?? this.fat,
      timestamp: timestamp ?? this.timestamp,
      verificationStatus: verificationStatus ?? this.verificationStatus,
    );
  }

  @override
  String toString() {
    return 'SensorModel(productId: $productId, ph: $ph, tds: $tds, temp: $temperature, status: $verificationStatus)';
  }
}
