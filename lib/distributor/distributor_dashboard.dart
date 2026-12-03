import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/theme.dart';
import '../auth/login_screen.dart';
import '../services/firestore_service.dart';

/// Simple Distributor Dashboard - Only manage status changes
class DistributorDashboard extends StatefulWidget {
  const DistributorDashboard({Key? key}) : super(key: key);

  @override
  State<DistributorDashboard> createState() => _DistributorDashboardState();
}

class _DistributorDashboardState extends State<DistributorDashboard> {
  int _screenSelected = 0; // 0 = Orders, 1 = Vendor Requests
  String? _distributorId;
  bool _isLoading = false;
  List<Map<String, dynamic>> _activeOrders = [];
  List<Map<String, dynamic>> _pastOrders = [];
  List<Map<String, dynamic>> _vendorRequests = [];
  final FirestoreService _firestoreService = FirestoreService();

  @override
  void initState() {
    super.initState();
    _distributorId = FirebaseAuth.instance.currentUser?.uid;
    _fetchData();
  }

  /// Fetch all data based on selected tab
  Future<void> _fetchData() async {
    if (_screenSelected == 0) {
      _fetchActiveOrders();
    } else {
      _fetchVendorRequests();
    }
  }

  /// Fetch active orders (not delivered/completed)
  Future<void> _fetchActiveOrders() async {
    try {
      setState(() => _isLoading = true);
      final docs = await FirebaseFirestore.instance
          .collection('vendor_order_requests')
          .where('distributorId', isEqualTo: _distributorId)
          .get();

      setState(() {
        _activeOrders = docs.docs
            .map((doc) => {'id': doc.id, ...doc.data()})
            .where((data) {
              final status = data['distributorStatus'] as String?;
              return status == 'pending' || status == 'approved' || status == 'in_transit';
            })
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching active orders: $e');
      setState(() => _isLoading = false);
    }
  }

  /// Fetch past orders (delivered/completed)
  Future<void> _fetchVendorRequests() async {
    try {
      setState(() => _isLoading = true);
      _vendorRequests = await _firestoreService.getDistributorAssignments(_distributorId ?? '');
      setState(() => _isLoading = false);
    } catch (e) {
      debugPrint('Error fetching vendor requests: $e');
      setState(() => _isLoading = false);
    }
  }

  /// Update order status
  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('vendor_order_requests')
          .doc(orderId)
          .update({
        'distributorStatus': newStatus,
        'lastUpdated': Timestamp.now(),
      });

      // Refresh orders
      await _fetchData();

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated to ${_formatStatusLabel(newStatus)}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Update assignment status for vendor requests
  Future<void> _updateAssignmentStatus(String assignmentId, String newStatus) async {
    try {
      // Update the assignment status
      await FirebaseFirestore.instance
          .collection('distributor_assignments')
          .doc(assignmentId)
          .update({
        'status': newStatus,
        'lastUpdatedAt': Timestamp.now(),
        'updatedBy': 'distributor',
      });

      // Refresh vendor requests
      await _fetchData();

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated to ${_formatStatusLabel(newStatus)}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error updating assignment status: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Format status label
  String _formatStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'approved':
        return 'Approved';
      case 'in_transit':
        return 'In Transit';
      case 'delivered':
        return 'Delivered';
      case 'completed':
        return 'Completed';
      default:
        return status;
    }
  }

  /// Get status color
  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'approved':
        return Colors.blue;
      case 'in_transit':
        return Colors.cyan;
      case 'delivered':
        return Colors.green;
      case 'completed':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Distributor - Order Management',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Active/Past toggle buttons
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: ToggleButtons(
                borderRadius: BorderRadius.circular(10),
                selectedColor: Colors.white,
                fillColor: AppTheme.primaryColor,
                color: Colors.black87,
                textStyle: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                constraints: BoxConstraints(
                  minWidth: (MediaQuery.of(context).size.width - 48) / 2,
                ),
                isSelected: [_screenSelected == 0, _screenSelected == 1],
                onPressed: (index) {
                  setState(() => _screenSelected = index);
                  _fetchData();
                },
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Text('Active Orders'),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Text('Vendor Requests'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Orders list
            Expanded(
              child: _buildOrdersList(),
            ),
          ],
        ),
      ),
    );
  }

  /// Build orders/requests list based on selected tab
  Widget _buildOrdersList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_screenSelected == 0) {
      // Active Orders Tab
      if (_activeOrders.isEmpty) {
        return Center(
          child: Text(
            'No active orders',
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: AppTheme.greyDark,
            ),
          ),
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _activeOrders.length,
        itemBuilder: (context, index) => _buildOrderCard(_activeOrders[index]),
      );
    } else {
      // Vendor Requests Tab
      if (_vendorRequests.isEmpty) {
        return Center(
          child: Text(
            'No vendor requests',
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: AppTheme.greyDark,
            ),
          ),
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _vendorRequests.length,
        itemBuilder: (context, index) => _buildVendorRequestCard(_vendorRequests[index]),
      );
    }
  }

  /// Build individual order card
  Widget _buildOrderCard(Map<String, dynamic> order) {
    final orderId = order['id'] ?? 'Unknown';
    final vendorName = order['vendorName'] ?? 'Vendor';
    final vendorLocation = order['vendorLocation'] ?? 'Location N/A';
    final manufacturerName = order['manufacturerName'] ?? 'Manufacturer';
    final status = order['distributorStatus'] ?? 'pending';
    final expectedDeliveryDate =
        (order['expectedDeliveryDate'] as Timestamp?)?.toDate();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            spreadRadius: 1,
            blurRadius: 5,
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with order ID and status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Order ID: ${orderId.substring(0, 8)}',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    vendorName,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.greyDark,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _getStatusColor(status).withOpacity(0.2),
                  border: Border.all(
                    color: _getStatusColor(status),
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _formatStatusLabel(status),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _getStatusColor(status),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          // Order details
          _buildDetailRow('From', manufacturerName, Icons.factory),
          const SizedBox(height: 8),
          _buildDetailRow('To', vendorName, Icons.location_on),
          const SizedBox(height: 8),
          _buildDetailRow('Location', vendorLocation, Icons.map),
          if (expectedDeliveryDate != null) ...[
            const SizedBox(height: 8),
            _buildDetailRow(
              'Expected Delivery',
              '${expectedDeliveryDate.day}/${expectedDeliveryDate.month}/${expectedDeliveryDate.year}',
              Icons.calendar_today,
            ),
          ],
          const SizedBox(height: 16),
          // Status update dropdown (only for active orders)
          if (_screenSelected == 0)
            SizedBox(
              width: double.infinity,
              child: DropdownButtonFormField<String>(
                value: status,
                decoration: InputDecoration(
                  labelText: 'Update Status',
                  labelStyle: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.greyDark,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppTheme.greyLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppTheme.greyLight),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                isExpanded: true,
                items: [
                  'pending',
                  'approved',
                  'in_transit',
                  'delivered',
                  'completed'
                ]
                    .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            _formatStatusLabel(s),
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                        ))
                    .toList(),
                onChanged: (newStatus) {
                  if (newStatus != null && newStatus != status) {
                    _updateOrderStatus(order['id'], newStatus);
                  }
                },
              ),
            )
          else
            Center(
              child: Text(
                'Status: ${_formatStatusLabel(status)}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _getStatusColor(status),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Build detail row with icon
  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: AppTheme.primaryColor,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppTheme.greyDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.black,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Build vendor request card from distributor assignment
  Widget _buildVendorRequestCard(Map<String, dynamic> request) {
    final requestId = request['requestId'] ?? 'Unknown';
    final vendorName = request['vendorName'] ?? 'Vendor';
    final manufacturerName = request['manufacturerName'] ?? 'Manufacturer';
    final items = List<Map<String, dynamic>>.from(request['items'] ?? []);
    final status = request['status'] ?? 'pending';
    final assignedAt = (request['assignedAt'] as Timestamp?)?.toDate();
    final expectedDeliveryDate = (request['expectedDeliveryDate'] is Timestamp)
        ? (request['expectedDeliveryDate'] as Timestamp).toDate()
        : (request['expectedDeliveryDate'] is DateTime)
            ? request['expectedDeliveryDate']
            : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.greyLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with request ID and status badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Request #${requestId.substring(0, 8)}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.black,
                      ),
                    ),
                    Text(
                      vendorName,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppTheme.greyDark,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _formatStatusLabel(status),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _getStatusColor(status),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            // Request details
            _buildDetailRow('From Manufacturer', manufacturerName, Icons.factory),
            const SizedBox(height: 8),
            _buildDetailRow('Items Count', '${items.length} product(s)', Icons.shopping_cart),
            if (expectedDeliveryDate != null) ...[
              const SizedBox(height: 8),
              _buildDetailRow(
                'Expected Delivery',
                '${expectedDeliveryDate.day}/${expectedDeliveryDate.month}/${expectedDeliveryDate.year}',
                Icons.calendar_today,
              ),
            ],
            if (assignedAt != null) ...[
              const SizedBox(height: 8),
              _buildDetailRow(
                'Assigned On',
                '${assignedAt.day}/${assignedAt.month}/${assignedAt.year}',
                Icons.access_time,
              ),
            ],
            const SizedBox(height: 16),
            // Items List
            Text(
              'Items:',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.greyDark,
              ),
            ),
            const SizedBox(height: 8),
            ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '• ${item['productName'] ?? 'Unknown'} - Qty: ${item['quantity'] ?? 0}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.black,
                ),
              ),
            )),
            const SizedBox(height: 16),
            // Status update dropdown
            SizedBox(
              width: double.infinity,
              child: DropdownButtonFormField<String>(
                value: status,
                decoration: InputDecoration(
                  labelText: 'Update Status',
                  labelStyle: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.greyDark,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppTheme.greyLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppTheme.greyLight),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                isExpanded: true,
                items: [
                  'pending',
                  'approved',
                  'in_transit',
                  'delivered',
                ]
                    .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            _formatStatusLabel(s),
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                        ))
                    .toList(),
                onChanged: (newStatus) {
                  if (newStatus != null && newStatus != status) {
                    _updateAssignmentStatus(request['assignmentId'], newStatus);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
