import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/theme.dart';

/// Customer Order Tracking Screen - Track orders
class CustomerOrderTrackingScreen extends StatefulWidget {
  const CustomerOrderTrackingScreen({Key? key}) : super(key: key);

  @override
  State<CustomerOrderTrackingScreen> createState() =>
      _CustomerOrderTrackingScreenState();
}

class _CustomerOrderTrackingScreenState extends State<CustomerOrderTrackingScreen> {
  String _selectedStatus = 'all'; // all, pending, confirmed, completed, cancelled

  @override
  Widget build(BuildContext context) {
    final customerId = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        elevation: 0,
        backgroundColor: AppTheme.primaryColor,
      ),
      body: Column(
        children: [
          // Status filter
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildStatusChip('all', 'All'),
                        const SizedBox(width: 8),
                        _buildStatusChip('pending', 'Pending'),
                        const SizedBox(width: 8),
                        _buildStatusChip('confirmed', 'Confirmed'),
                        const SizedBox(width: 8),
                        _buildStatusChip('completed', 'Completed'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Orders list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _getOrdersStream(customerId),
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
                          Icons.shopping_bag_outlined,
                          size: 80,
                          color: AppTheme.greyLight,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No orders yet',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: AppTheme.greyDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Start shopping to place your first order',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppTheme.greyDark,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final orders = snapshot.data!.docs;

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index].data() as Map<String, dynamic>;
                    return _buildOrderCard(order);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Get orders stream based on filter
  Stream<QuerySnapshot> _getOrdersStream(String customerId) {
    final baseQuery = FirebaseFirestore.instance
        .collection('customer_orders')
        .where('customerId', isEqualTo: customerId)
        .orderBy('orderDate', descending: true);

    if (_selectedStatus == 'all') {
      return baseQuery.snapshots();
    } else {
      return baseQuery.where('status', isEqualTo: _selectedStatus).snapshots();
    }
  }

  /// Build status filter chip
  Widget _buildStatusChip(String status, String label) {
    final isSelected = _selectedStatus == status;
    return GestureDetector(
      onTap: () => setState(() => _selectedStatus = status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : AppTheme.greyLight,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected ? AppTheme.white : AppTheme.greyDark,
          ),
        ),
      ),
    );
  }

  /// Build order card
  Widget _buildOrderCard(Map<String, dynamic> order) {
    final orderId = order['orderId'] ?? 'N/A';
    final vendorName = order['vendorName'] ?? 'Dairy Vendor';
    final totalAmount = (order['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final status = order['status'] ?? 'pending';
    final orderDate =
        (order['orderDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final items = order['items'] as List<dynamic>? ?? [];

    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);

    return GestureDetector(
      onTap: () => _showOrderDetails(order),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.greyLight),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            // Order header
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order ID: ${orderId.substring(0, 8)}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vendorName,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.greyDark,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(statusIcon, color: AppTheme.white, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          status.toUpperCase(),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Order details
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Items: ${items.length}',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      Text(
                        '₹${totalAmount.toStringAsFixed(2)}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ordered: ${orderDate.toString().split('.')[0]}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppTheme.greyDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Status timeline
                  _buildStatusTimeline(status),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build status timeline
  Widget _buildStatusTimeline(String status) {
    final statuses = ['pending', 'confirmed', 'completed'];
    final currentIndex = statuses.indexOf(status);

    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < statuses.length; i++) ...[
              Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: i <= currentIndex
                          ? AppTheme.freshColor
                          : AppTheme.greyLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _getStatusIcon(statuses[i]),
                      color: i <= currentIndex ? AppTheme.white : AppTheme.greyDark,
                      size: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    statuses[i],
                    style: GoogleFonts.poppins(
                      fontSize: 9,
                      color: AppTheme.greyDark,
                    ),
                  ),
                ],
              ),
              if (i < statuses.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    color: i < currentIndex
                        ? AppTheme.freshColor
                        : AppTheme.greyLight,
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }

  /// Get status color
  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'completed':
        return AppTheme.freshColor;
      case 'cancelled':
        return AppTheme.errorColor;
      default:
        return AppTheme.greyDark;
    }
  }

  /// Get status icon
  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'pending':
        return Icons.access_time;
      case 'confirmed':
        return Icons.check_circle_outline;
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.info;
    }
  }

  /// Show order details dialog
  void _showOrderDetails(Map<String, dynamic> order) {
    final items = order['items'] as List<dynamic>? ?? [];
    final deliveryAddress = order['deliveryAddress'] ?? 'N/A';
    final totalAmount = (order['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final orderDate =
        (order['orderDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final expectedDeliveryDate =
        (order['expectedDeliveryDate'] as Timestamp?)?.toDate() ??
            DateTime.now().add(const Duration(days: 2));

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Order Details',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailSection('Items', [
                ...items
                    .map((item) => '• ${item['productName']} (Qty: ${item['quantity']})')
                    .toList(),
              ]),
              const SizedBox(height: 12),
              _buildDetailSection('Order Information', [
                'Order Date: ${orderDate.toString().split('.')[0]}',
                'Expected Delivery: ${expectedDeliveryDate.toString().split('.')[0]}',
                'Total Amount: ₹${totalAmount.toStringAsFixed(2)}',
              ]),
              const SizedBox(height: 12),
              _buildDetailSection('Delivery Address', [
                deliveryAddress,
              ]),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Build detail section
  Widget _buildDetailSection(String title, List<String> details) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        ...details
            .map((detail) => Text(
                  detail,
                  style: GoogleFonts.poppins(fontSize: 11),
                ))
            .toList(),
      ],
    );
  }
}
