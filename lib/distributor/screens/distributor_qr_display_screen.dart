import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/firestore_service.dart';

/// Distributor QR Display Screen - View QR codes for products in assignment
class DistributorQRDisplayScreen extends StatefulWidget {
  final Map<String, dynamic> assignment;

  const DistributorQRDisplayScreen({
    Key? key,
    required this.assignment,
  }) : super(key: key);

  @override
  State<DistributorQRDisplayScreen> createState() =>
      _DistributorQRDisplayScreenState();
}

class _DistributorQRDisplayScreenState
    extends State<DistributorQRDisplayScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  late Map<String, List<Map<String, dynamic>>> _productQRCodes;
  late Map<String, Map<String, dynamic>> _productDetails;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _productQRCodes = {};
    _productDetails = {};
    _loadQRCodes();
  }

  Future<void> _loadQRCodes() async {
    try {
      _productQRCodes = {};
      _productDetails = {};
      final items = widget.assignment['items'] as List<dynamic>? ?? [];

      for (var item in items) {
        final productId = item['productId'] as String?;
        final productName = item['productName'] as String? ?? 'Unknown';

        if (productId != null && productId.isNotEmpty) {
          try {
            // Fetch QR codes
            final qrCodes =
                await _firestoreService.getQRCodesForProduct(productId);
            _productQRCodes[productId] = qrCodes;

            // Fetch product details (including sensor data)
            final product = await _firestoreService.getProductById(productId);
            if (product != null) {
              _productDetails[productId] = {
                'ph': product.ph,
                'tds': product.tds,
                'temperature': product.temperature,
                'fat': product.fat,
                'verificationStatus': product.verificationStatus,
                'sensorTestDate': product.sensorTestDate,
                'hasPurityTest': product.hasPurityTest,
              };
            }
          } catch (e) {
            print('Error loading data for product $productId: $e');
            _productQRCodes[productId] = [];
          }
        }
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to load QR codes: ${e.toString()}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Assignment QR Codes',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error, color: Colors.red, size: 64),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(color: Colors.red),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Assignment ID: ${widget.assignment['assignmentId']}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'To: ${widget.assignment['vendorName']}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'From: ${widget.assignment['manufacturerName']}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Products & QR Codes',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ..._buildProductQRCards(),
                    ],
                  ),
                ),
    );
  }

  List<Widget> _buildProductQRCards() {
    final items = widget.assignment['items'] as List<dynamic>? ?? [];
    final cards = <Widget>[];

    for (var item in items) {
      final productId = item['productId'] as String?;
      final productName = item['productName'] as String? ?? 'Unknown Product';
      final quantity = item['quantity'] ?? 0;
      final unitPrice = item['unitPrice'] ?? 0.0;

      if (productId != null && productId.isNotEmpty) {
        final qrCodes = _productQRCodes[productId] ?? [];
        final productDetail = _productDetails[productId];
        final hasPurityTest = productDetail?['hasPurityTest'] ?? false;

        cards.add(
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              productName,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ID: $productId',
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Qty: $quantity',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Unit Price: ₹${unitPrice.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  
                  // Show purity test data if available
                  if (hasPurityTest) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _getPurityStatusColor(productDetail?['verificationStatus']).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _getPurityStatusColor(productDetail?['verificationStatus']),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Purity Status: ${productDetail?['verificationStatus'] ?? 'Unknown'}',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              color: _getPurityStatusColor(productDetail?['verificationStatus']),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'pH: ${productDetail?['ph']?.toStringAsFixed(2) ?? 'N/A'} | TDS: ${productDetail?['tds']?.toStringAsFixed(2) ?? 'N/A'} mg/L',
                            style: GoogleFonts.poppins(fontSize: 10),
                          ),
                          Text(
                            'Temp: ${productDetail?['temperature']?.toStringAsFixed(2) ?? 'N/A'}°C | Fat: ${productDetail?['fat']?.toStringAsFixed(2) ?? 'N/A'}%',
                            style: GoogleFonts.poppins(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 16),
                  if (qrCodes.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.qr_code_2,
                            color: Colors.orange.shade600,
                            size: 32,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No QR codes available for this product',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.orange.shade600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: [
                        Text(
                          '${qrCodes.length} QR Code${qrCodes.length > 1 ? 's' : ''}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.indigo,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._buildQRCodesList(qrCodes),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      }
    }

    return cards.isEmpty
        ? [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.inbox,
                    color: Colors.grey.shade300,
                    size: 64,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No products in this assignment',
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                ],
              ),
            ),
          ]
        : cards;
  }

  List<Widget> _buildQRCodesList(List<Map<String, dynamic>> qrCodes) {
    return qrCodes.asMap().entries.map((entry) {
      final index = entry.key + 1;
      final qrCode = entry.value;
      final qrHash = qrCode['qrCode'] as String? ?? '';
      final generatedAt = qrCode['generatedAt'] as Timestamp?;
      final dateStr = generatedAt != null
          ? _formatDate(generatedAt.toDate())
          : 'Unknown date';

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'QR Code #$index',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              QrImageView(
                data: qrHash,
                size: 150,
                backgroundColor: Colors.white,
                errorStateBuilder: (cxt, err) {
                  return Container(
                    color: Colors.grey.shade100,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error,
                            color: Colors.red.shade300,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Invalid QR',
                            style: GoogleFonts.poppins(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Generated: $dateStr',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Hash: ${qrHash.substring(0, qrHash.length > 12 ? 12 : qrHash.length)}...',
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  /// Get color for purity status
  Color _getPurityStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'fresh':
        return Colors.green;
      case 'good':
        return Colors.blue;
      case 'fair':
        return Colors.orange;
      case 'spoiled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
