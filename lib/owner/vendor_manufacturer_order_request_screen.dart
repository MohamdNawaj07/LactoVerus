import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../services/otp_service.dart';
import '../models/vendor_order_request_model.dart';
import '../core/theme.dart';
import '../widgets/order_status_tracker.dart';
import 'vendor_order_detail_tracking_screen.dart';

/// Screen for vendors to request products from manufacturers with OTP approval
class VendorManufacturerOrderRequestScreen extends StatefulWidget {
  const VendorManufacturerOrderRequestScreen({Key? key}) : super(key: key);

  @override
  State<VendorManufacturerOrderRequestScreen> createState() =>
      _VendorManufacturerOrderRequestScreenState();
}

class _VendorManufacturerOrderRequestScreenState
    extends State<VendorManufacturerOrderRequestScreen> {
  late FirestoreService _firestoreService;
  late AuthService _authService;
  String _selectedStatus = 'all';
  String? _vendorId;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _authService = AuthService();
    _vendorId = _authService.currentUser?.uid;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Requests from Manufacturers'),
        backgroundColor: AppTheme.primaryColor,
      ),
      body: Column(
        children: [
          // Status filter with dynamic update
          Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['all', 'pending', 'approved', 'processing', 'in_transit', 'delivered', 'completed']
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
          // Orders list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _vendorId != null
                  ? _firestoreService.getVendorOrderRequestsStream(_vendorId!)
                  : Stream.empty(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long,
                          size: 80,
                          color: AppTheme.greyLight,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No order requests',
                          style: GoogleFonts.poppins(fontSize: 16, color: AppTheme.greyDark),
                        ),
                      ],
                    ),
                  );
                }

                final requests = snapshot.data!.docs
                    .where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return data['status'] == _selectedStatus;
                    })
                    .toList();

                if (requests.isEmpty) {
                  return Center(
                    child: Text(
                      'No requests with status: $_selectedStatus',
                      style: GoogleFonts.poppins(color: AppTheme.greyDark),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: requests.length,
                  itemBuilder: (context, index) {
                    final data = requests[index].data() as Map<String, dynamic>;
                    return _buildOrderRequestCard(data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderRequestCard(Map<String, dynamic> data) {
    final status = data['status'] as String;
    final items = data['items'] as List? ?? [];
    final totalAmount = (data['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final manufacturerName = data['manufacturerName'] as String? ?? 'Manufacturer';
    final distributorName = data['distributorName'] as String? ?? 'Distributor';
    final isOTPApproved = data['isOTPApproved'] as bool? ?? false;
    final qrVerified = data['qrVerified'] as bool? ?? false;
    final requestId = data['requestId'] as String? ?? '';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        manufacturerName,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Show assignment info if approved
                      if (status == 'approved')
                        FutureBuilder<Map<String, dynamic>?>(
                          future: _firestoreService.getDistributorAssignmentByRequestId(requestId),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return Text(
                                'Loading distributor status...',
                                style: GoogleFonts.poppins(fontSize: 12, color: Colors.orange),
                              );
                            }
                            if (snapshot.hasData && snapshot.data != null) {
                              final assignmentData = snapshot.data!;
                              final assignedDistributor = assignmentData['distributorName'] ?? 
                                  assignmentData['distributorId'] ?? 'Distributor';
                              final assignmentStatus = assignmentData['status'] ?? 'pending';
                              
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Assigned to: $assignedDistributor',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.green,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _getStatusColor(assignmentStatus).withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Status: ${_formatStatusLabel(assignmentStatus)}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _getStatusColor(assignmentStatus),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Text(
                              'Via: $distributorName',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppTheme.greyDark,
                              ),
                            );
                          },
                        )
                      else
                        Text(
                          'Via: $distributorName',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppTheme.greyDark,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _getStatusColor(status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Items
            ...items.take(2).map((item) {
              final itemData = item as Map<String, dynamic>;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${itemData['productName']} × ${itemData['quantity']}',
                        style: GoogleFonts.poppins(fontSize: 13),
                      ),
                    ),
                    Text(
                      '₹${(itemData['totalPrice'] as num?)?.toDouble().toStringAsFixed(2) ?? '0.00'}',
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }).toList(),

            if (items.length > 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(
                  '+${items.length - 2} more items',
                  style: GoogleFonts.poppins(fontSize: 12, color: AppTheme.primaryColor),
                ),
              ),

            const Divider(height: 16),

            // STATUS TRACKER - Dynamic supply chain status display
            _buildStatusTrackerSection(data, requestId),

            const Divider(height: 16),

            // Total and Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Amount',
                      style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.greyDark),
                    ),
                    Text(
                      '₹${totalAmount.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Track Order Button
                    ElevatedButton.icon(
                      onPressed: () => _navigateToDetailTracking(data),
                      icon: const Icon(Icons.track_changes),
                      label: const Text('Track'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),

                    // OTP Status
                    if (status == 'pending')
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: ElevatedButton.icon(
                          onPressed: () => _showOTPDialog(requestId),
                          icon: const Icon(Icons.vpn_key),
                          label: const Text('Enter OTP'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        ),
                      ),

                    // QR Verification
                    if (status == 'delivered')
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: ElevatedButton.icon(
                          onPressed: () => _showQRVerificationDialog(requestId),
                          icon: const Icon(Icons.qr_code_2),
                          label: const Text('Verify QR'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.freshColor,
                          ),
                        ),
                      ),

                    // Status Indicators
                    if (isOTPApproved)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle, color: Colors.green, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              'OTP Approved',
                              style: GoogleFonts.poppins(fontSize: 10, color: Colors.green),
                            ),
                          ],
                        ),
                      ),

                    if (qrVerified)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Row(
                          children: [
                            const Icon(Icons.verified, color: Colors.blue, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              'QR Verified',
                              style: GoogleFonts.poppins(fontSize: 10, color: Colors.blue),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToDetailTracking(Map<String, dynamic> data) {
    // Import the screen at the top if not already imported
    // We'll add the import statement separately
    final requestId = data['requestId'] as String? ?? '';
    if (requestId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => VendorOrderDetailTrackingScreen(
            requestId: requestId,
            orderData: data,
          ),
        ),
      );
    }
  }

  void _showOTPDialog(String requestId) {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Order with OTP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Enter the 6-digit OTP sent to manufacturer',
              style: GoogleFonts.poppins(fontSize: 12),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: textController,
              decoration: InputDecoration(
                hintText: 'Enter OTP',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              keyboardType: TextInputType.number,
              maxLength: 6,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _firestoreService.verifyOTPAndApproveOrder(
                  requestId,
                  textController.text.trim(),
                );
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('✅ Order approved!')),
                  );
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  void _showQRVerificationDialog(String requestId) {
    final notesController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify Product QR Code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Scan the QR code from the product',
              style: GoogleFonts.poppins(fontSize: 12),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: notesController,
              decoration: InputDecoration(
                hintText: 'Enter QR ID or notes',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _firestoreService.verifyQRAndCompleteOrder(
                  requestId,
                  notesController.text.trim(),
                  'QR verified by vendor',
                );
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('✅ QR verified & order completed!')),
                  );
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('Verify QR'),
          ),
        ],
      ),
    );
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
      case 'all':
        return AppTheme.primaryColor;
      default:
        return Colors.grey;
    }
  }

  String _formatStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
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

  /// Build dynamic status tracker section
  Widget _buildStatusTrackerSection(Map<String, dynamic> data, String requestId) {
    final manufacturerStatus = data['manufacturer_status'] as String? ?? 'pending';
    final manufacturerStatusDate = data['manufacturer_status_date'] as Timestamp?;
    final distributorStatus = data['distributor_status'] as String? ?? 'pending';
    final distributorStatusDate = data['distributor_status_date'] as Timestamp?;
    final vendorStatus = data['vendor_status'] as String? ?? 'pending';
    final vendorStatusDate = data['vendor_status_date'] as Timestamp?;
    final overallStatus = data['status'] as String? ?? 'pending';

    final steps = [
      StatusStep(
        status: 'assigned',
        label: 'Assigned',
        icon: '📦',
        completedAt: manufacturerStatusDate?.toDate(),
        actor: 'manufacturer',
      ),
      StatusStep(
        status: 'dispatched',
        label: 'Dispatched',
        icon: '📤',
        completedAt: (manufacturerStatus == 'dispatched' || manufacturerStatus == 'in_transit')
            ? manufacturerStatusDate?.toDate()
            : null,
        actor: 'manufacturer',
      ),
      StatusStep(
        status: 'in_transit',
        label: 'In Transit',
        icon: '🚚',
        completedAt: (distributorStatus == 'in_transit' || distributorStatus == 'delivered')
            ? distributorStatusDate?.toDate()
            : null,
        actor: 'distributor',
      ),
      StatusStep(
        status: 'delivered',
        label: 'Delivered',
        icon: '🏪',
        completedAt: (vendorStatus == 'received' || vendorStatus == 'completed')
            ? vendorStatusDate?.toDate()
            : null,
        actor: 'vendor',
      ),
      StatusStep(
        status: 'completed',
        label: 'Completed',
        icon: '✅',
        completedAt: vendorStatus == 'completed' ? vendorStatusDate?.toDate() : null,
        actor: 'vendor',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Supply Chain Progress',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                _buildStatusStepWidget(steps[i], overallStatus),
                if (i < steps.length - 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 24),
                    child: Container(
                      width: 16,
                      height: 1.5,
                      color: steps[i].isCompleted && steps[i + 1].isCompleted
                          ? Colors.green
                          : Colors.grey[300],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Build individual status step widget
  Widget _buildStatusStepWidget(StatusStep step, String currentStatus) {
    final isCompleted = step.isCompleted;
    final isActive = step.status == currentStatus;
    final color = isCompleted ? Colors.green : isActive ? Colors.blue : Colors.grey[400]!;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.2),
            border: Border.all(
              color: color,
              width: isActive ? 2 : 1.5,
            ),
          ),
          child: Center(
            child: Text(
              step.icon,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          step.label,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          step.actor.substring(0, 3).toUpperCase(),
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 7,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }
}
