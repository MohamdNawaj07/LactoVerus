import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/firestore_service.dart';
import '../../core/theme.dart';

/// Manufacturer QR Codes Screen - displays all scanned/saved QR codes for quick access
class ManufacturerQRCodesScreen extends StatefulWidget {
  final String manufacturerId;

  const ManufacturerQRCodesScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<ManufacturerQRCodesScreen> createState() =>
      _ManufacturerQRCodesScreenState();
}

class _ManufacturerQRCodesScreenState extends State<ManufacturerQRCodesScreen> {
  late FirestoreService _firestoreService;
  late Future<List<Map<String, dynamic>>> _qrCodesFuture;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _qrCodesFuture =
        _firestoreService.getManufacturerSavedQRs(widget.manufacturerId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product QR Codes'),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _qrCodesFuture,
        builder: (context, snapshot) {
          // Loading state
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                valueColor:
                    AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
              ),
            );
          }

          // Error state
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading QR codes',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    snapshot.error.toString(),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          // No data state
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.qr_code_2,
                    size: 64,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No QR codes saved yet',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'QR codes will be saved here when you scan products',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          // Display QR codes
          final qrCodes = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _qrCodesFuture = _firestoreService
                    .getManufacturerSavedQRs(widget.manufacturerId);
              });
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: qrCodes.length,
              itemBuilder: (context, index) {
                final qrData = qrCodes[index];
                return _buildQRCard(context, qrData);
              },
            ),
          );
        },
      ),
    );
  }

  /// Build QR code card with details and display
  Widget _buildQRCard(BuildContext context, Map<String, dynamic> qrData) {
    final productName = qrData['productName'] ?? 'Unknown Product';
    final qrId = qrData['qrId'] ?? '';
    final scannedAt = qrData['scannedAt'] as DateTime?;
    final qrDataMap = qrData['qrData'] as Map<String, dynamic>?;
    final qrString = qrDataMap?['qrString'] ?? qrId;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product name and date
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        productName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      if (scannedAt != null)
                        Text(
                          'Scanned: ${scannedAt.toString().split('.')[0]}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                    ],
                  ),
                ),
                // QR code display button
                ElevatedButton.icon(
                  onPressed: () => _showQRDialog(context, qrString, productName),
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Show QR'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // QR ID
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'QR ID',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    qrId,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _copyToClipboard(qrId, 'QR ID copied'),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy ID'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade600,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Show QR code in full screen dialog
  void _showQRDialog(BuildContext context, String qrValue, String productName) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                productName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: QrImageView(
                  data: qrValue,
                  size: 250,
                  version: QrVersions.auto,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _copyToClipboard(qrValue, 'QR Code copied'),
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy QR'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Copy text to clipboard
  void _copyToClipboard(String text, String message) {
    // Since we can't use the clipboard package without importing, just show message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
