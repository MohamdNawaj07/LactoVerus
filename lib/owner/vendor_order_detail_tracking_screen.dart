import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';
import '../widgets/order_status_tracker.dart';

/// Detailed order tracking screen for vendors
class VendorOrderDetailTrackingScreen extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> orderData;

  const VendorOrderDetailTrackingScreen({
    Key? key,
    required this.requestId,
    required this.orderData,
  }) : super(key: key);

  @override
  State<VendorOrderDetailTrackingScreen> createState() =>
      _VendorOrderDetailTrackingScreenState();
}

class _VendorOrderDetailTrackingScreenState
    extends State<VendorOrderDetailTrackingScreen> {
  late FirestoreService _firestoreService;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Order'),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('vendor_order_requests')
            .doc(widget.requestId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'Order not found',
                    style: GoogleFonts.poppins(fontSize: 16),
                  ),
                ],
              ),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Order Header
                _buildOrderHeader(data),
                const SizedBox(height: 24),

                // Vertical Timeline
                _buildVerticalTimeline(data),
                const SizedBox(height: 24),

                // Order Details
                _buildOrderDetails(data),
                const SizedBox(height: 24),

                // Items
                _buildOrderItems(data),
                const SizedBox(height: 24),

                // Status Notes
                _buildStatusNotes(data),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildOrderHeader(Map<String, dynamic> data) {
    final overallStatus = data['status'] as String? ?? 'pending';
    final manufacturerName = data['manufacturerName'] as String? ?? 'Manufacturer';
    final distributorName = data['distributorName'] as String? ?? 'Distributor';

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order ID',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    Text(
                      widget.requestId.substring(0, 12),
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(overallStatus).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    overallStatus.replaceAll('_', ' ').toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _getStatusColor(overallStatus),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'From: $manufacturerName → Via: $distributorName',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Order Date: ${_formatDate(data['requestDate'])}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerticalTimeline(Map<String, dynamic> data) {
    final manufacturerStatus = data['manufacturer_status'] as String?;
    final manufacturerStatusDate = data['manufacturer_status_date'] as Timestamp?;
    final distributorStatus = data['distributor_status'] as String?;
    final distributorStatusDate = data['distributor_status_date'] as Timestamp?;
    final vendorStatus = data['vendor_status'] as String?;
    final vendorStatusDate = data['vendor_status_date'] as Timestamp?;

    final steps = <StatusStep>[
      StatusStep(
        status: 'assigned',
        label: 'Order Accepted by Manufacturer',
        icon: '✅',
        completedAt: manufacturerStatusDate?.toDate(),
        actor: 'Manufacturer',
      ),
      StatusStep(
        status: 'dispatched',
        label: 'Order Dispatched from Manufacturer',
        icon: '📤',
        completedAt: (manufacturerStatus == 'dispatched' ||
                manufacturerStatus == 'in_transit')
            ? manufacturerStatusDate?.toDate()
            : null,
        actor: 'Manufacturer',
      ),
      StatusStep(
        status: 'in_transit',
        label: 'Currently in Transit',
        icon: '🚚',
        completedAt: (distributorStatus == 'in_transit' ||
                distributorStatus == 'delivered')
            ? distributorStatusDate?.toDate()
            : null,
        actor: 'Distributor',
      ),
      StatusStep(
        status: 'delivered',
        label: 'Delivered to Your Location',
        icon: '🏪',
        completedAt:
            (vendorStatus == 'received' || vendorStatus == 'completed')
                ? vendorStatusDate?.toDate()
                : null,
        actor: 'Local Vendor',
      ),
      StatusStep(
        status: 'completed',
        label: 'Order Completed & Verified',
        icon: '🎉',
        completedAt: vendorStatus == 'completed' ? vendorStatusDate?.toDate() : null,
        actor: 'Local Vendor',
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Complete Supply Chain Journey',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            VerticalStatusTimeline(steps: steps),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderDetails(Map<String, dynamic> data) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Order Details',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            _DetailRow(
              'Manufacturer',
              data['manufacturerName'] as String? ?? 'N/A',
            ),
            _DetailRow(
              'Distributor',
              data['distributorName'] as String? ?? 'N/A',
            ),
            _DetailRow(
              'Total Amount',
              '₹${(data['totalAmount'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
            ),
            _DetailRow(
              'Requested On',
              _formatDate(data['requestDate']),
            ),
            if (data['approvalDate'] != null)
              _DetailRow(
                'Approved On',
                _formatDate(data['approvalDate']),
              ),
            if (data['deliveredDate'] != null)
              _DetailRow(
                'Delivered On',
                _formatDate(data['deliveredDate']),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderItems(Map<String, dynamic> data) {
    final items = data['items'] as List? ?? [];

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Items (${items.length})',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            ...items.map((item) {
              final product = item as Map<String, dynamic>;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            product['productName'] as String? ?? 'Unknown',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          'Qty: ${product['quantity']}',
                          style:
                              GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                    Text(
                      '₹${(product['unitPrice'] as num?)?.toStringAsFixed(2) ?? '0.00'} × ${product['quantity']} = ₹${(product['totalPrice'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey[600],
                      ),
                    ),
                    if (items.indexOf(item) < items.length - 1)
                      Divider(color: Colors.grey[300]),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusNotes(Map<String, dynamic> data) {
    final notes = data['notes'] as String?;
    final qrVerificationNotes = data['qrVerificationNotes'] as String?;

    if ((notes == null || notes.isEmpty) &&
        (qrVerificationNotes == null || qrVerificationNotes.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Notes & Remarks',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (notes != null && notes.isNotEmpty) ...[
              Text(
                'Order Notes:',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                notes,
                style:
                    GoogleFonts.poppins(fontSize: 12, color: Colors.grey[700]),
              ),
              const SizedBox(height: 12),
            ],
            if (qrVerificationNotes != null && qrVerificationNotes.isNotEmpty) ...[
              Text(
                'Verification Notes:',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.green[700],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                qrVerificationNotes,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.green[700],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'N/A';
    late DateTime date;
    if (timestamp is Timestamp) {
      date = timestamp.toDate();
    } else if (timestamp is DateTime) {
      date = timestamp;
    } else {
      return 'N/A';
    }
    return '${date.day}/${date.month}/${date.year}';
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'approved':
        return Colors.blue;
      case 'processing':
        return Colors.purple;
      case 'in_transit':
        return Colors.cyan;
      case 'delivered':
        return AppTheme.freshColor;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}

/// Detail row widget
class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey[600],
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
