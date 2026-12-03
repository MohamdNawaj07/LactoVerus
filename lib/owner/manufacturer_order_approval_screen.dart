import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../services/otp_service.dart';
import '../models/vendor_order_request_model.dart';
import '../core/theme.dart';

/// Screen for manufacturers to approve orders from vendors with OTP
/// Shows all requests with real-time status updates
class ManufacturerOrderApprovalScreen extends StatefulWidget {
  const ManufacturerOrderApprovalScreen({Key? key}) : super(key: key);

  @override
  State<ManufacturerOrderApprovalScreen> createState() =>
      _ManufacturerOrderApprovalScreenState();
}

class _ManufacturerOrderApprovalScreenState
    extends State<ManufacturerOrderApprovalScreen> {
  late FirestoreService _firestoreService;
  late AuthService _authService;
  String _selectedStatus = 'all';
  String? _manufacturerId;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _authService = AuthService();
    _manufacturerId = _authService.currentUser?.uid;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendor Order Requests'),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Status filter with dynamic update
          Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['all', 'pending', 'otp_sent', 'approved', 'processing', 'in_transit', 'delivered', 'completed']
                    .map((status) => Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: FilterChip(
                            label: Text(_formatStatusLabel(status)),
                            selected: _selectedStatus == status,
                            selectedColor: _getStatusColor(status).withOpacity(0.7),
                            onSelected: (selected) {
                              setState(() => _selectedStatus = status);
                            },
                          ),
                        ))
                    .toList(),
              ),
            ),
          ),

          // Real-time requests list with stream
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _manufacturerId != null
                  ? _firestoreService.getManufacturerOrderRequestsStream(_manufacturerId!)
                  : Stream.empty(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inventory_2,
                          size: 80,
                          color: AppTheme.greyLight,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No vendor requests',
                          style: GoogleFonts.poppins(fontSize: 16, color: AppTheme.greyDark),
                        ),
                      ],
                    ),
                  );
                }

                // Filter requests based on selected status
                final allRequests = snapshot.data!.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
                
                final filteredRequests = _selectedStatus == 'all'
                    ? allRequests
                    : allRequests
                        .where((data) {
                          final status = data['manufacturerStatus'] as String? ?? 'pending';
                          return status == _selectedStatus;
                        })
                        .toList();

                if (filteredRequests.isEmpty) {
                  return Center(
                    child: Text(
                      'No requests with status: ${_formatStatusLabel(_selectedStatus)}',
                      style: GoogleFonts.poppins(color: AppTheme.greyDark),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => Future.delayed(const Duration(milliseconds: 500)),
                  child: ListView.builder(
                    itemCount: filteredRequests.length,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemBuilder: (context, index) {
                      final data = filteredRequests[index];
                      return _buildRequestCard(data);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> data) {
    final items = data['items'] as List? ?? [];
    final totalAmount = (data['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final vendorName = data['vendorName'] as String? ?? 'Vendor';
    final vendorEmail = data['vendorId'] as String? ?? 'Unknown';
    final status = data['manufacturerStatus'] as String? ?? 'pending';
    final approvalOTP = data['approvalOTP'] as String? ?? '';
    final isOTPApproved = data['isOTPApproved'] as bool? ?? false;
    final requestId = data['requestId'] as String? ?? '';
    final requestDate = (data['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with vendor info and status badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vendorName,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vendorEmail,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.greyDark,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ID: ${requestId.substring(0, 8)}',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                // Status badge with dynamic color
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _getStatusColor(status), width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        _formatStatusLabel(status),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _getStatusColor(status),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getStatusIcon(status),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Request date
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: AppTheme.greyDark),
                const SizedBox(width: 6),
                Text(
                  'Requested: ${_formatDate(requestDate)}',
                  style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.greyDark),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Items preview
            Text(
              'Items (${items.length})',
              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ...items.take(3).map((item) {
              final itemData = item as Map<String, dynamic>;
              final productName = itemData['productName'] as String? ?? 'Product';
              final quantity = itemData['quantity'] as int? ?? 0;
              final totalPrice = (itemData['totalPrice'] as num?)?.toDouble() ?? 0.0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$productName × $quantity',
                        style: GoogleFonts.poppins(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '₹${totalPrice.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),

            if (items.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+${items.length - 3} more items',
                  style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.primaryColor),
                ),
              ),

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Total amount
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Amount',
                  style: GoogleFonts.poppins(fontSize: 12, color: AppTheme.greyDark),
                ),
                Text(
                  '₹${totalAmount.toStringAsFixed(2)}',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // OTP Section and Actions
            if (status == 'pending')
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Generate OTP to Approve',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.orange,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Send 6-digit OTP to vendor for approval',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: AppTheme.greyDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _generateAndSendOTP(requestId),
                      icon: const Icon(Icons.vpn_key, size: 18),
                      label: const Text('Send OTP'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                  ],
                ),
              ),

            if (status == 'otp_sent')
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'OTP Sent to Vendor',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            OTPService.formatOTPForDisplay(approvalOTP),
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Waiting for vendor to enter OTP...',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppTheme.greyDark,
                      ),
                    ),
                  ],
                ),
              ),

            if (isOTPApproved && (status == 'otp_sent' || status == 'approved' || status == 'processing'))
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.withOpacity(0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Order Approved by Vendor',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.green,
                        ),
                      ),
                    ),
                    if (status != 'processing')
                      ElevatedButton.icon(
                        onPressed: () => _updateOrderStatus(requestId, 'processing'),
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: const Text('Process'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        ),
                      ),
                  ],
                ),
              ),

            if (status == 'processing')
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.purple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.factory, color: Colors.purple, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Processing at Facility',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.purple,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _updateOrderStatus(requestId, 'in_transit'),
                      icon: const Icon(Icons.local_shipping, size: 16),
                      label: const Text('Ship'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.cyan,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                    ),
                  ],
                ),
              ),

            if (status == 'in_transit')
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.cyan.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_shipping, color: Colors.cyan, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'In Transit to Vendor',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.cyan,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            if (status == 'delivered')
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: AppTheme.freshColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Delivered to Vendor',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            if (status == 'completed')
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified, color: Colors.green, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Order Complete - QR Verified',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateAndSendOTP(String requestId) async {
    try {
      final otp = OTPService.generateOTP();
      await _firestoreService.approveOrderRequestWithOTP(
        requestId,
        otp,
        _manufacturerId ?? '',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ OTP sent: ${OTPService.formatOTPForDisplay(otp)}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 7),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateOrderStatus(String requestId, String newStatus) async {
    try {
      await _firestoreService.updateOrderStatus(
        requestId,
        newStatus,
        'manufacturer',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Order updated to ${_formatStatusLabel(newStatus)}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'otp_sent':
        return Colors.blue;
      case 'approved':
        return Colors.green;
      case 'processing':
        return Colors.purple;
      case 'in_transit':
        return Colors.cyan;
      case 'delivered':
        return Colors.teal;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _formatStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'otp_sent':
        return 'OTP Sent';
      case 'approved':
        return 'Approved';
      case 'processing':
        return 'Processing';
      case 'in_transit':
        return 'In Transit';
      case 'delivered':
        return 'Delivered';
      case 'completed':
        return 'Completed';
      case 'all':
        return 'All Requests';
      default:
        return status;
    }
  }

  String _getStatusIcon(String status) {
    switch (status) {
      case 'pending':
        return '⏳';
      case 'otp_sent':
        return '📱';
      case 'approved':
        return '✅';
      case 'processing':
        return '⚙️';
      case 'in_transit':
        return '🚚';
      case 'delivered':
        return '📍';
      case 'completed':
        return '🎉';
      default:
        return '❓';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}-${date.month.toString().padLeft(2, '0')}-${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
