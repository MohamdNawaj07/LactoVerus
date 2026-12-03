import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/database_service.dart';
import '../services/firestore_service.dart';
import '../services/order_service.dart';
import '../core/theme.dart';

/// Vendor Customer Orders Screen - View and manage customer orders
class VendorCustomerOrdersScreen extends StatefulWidget {
  final String vendorId;

  const VendorCustomerOrdersScreen({Key? key, required this.vendorId})
      : super(key: key);

  @override
  State<VendorCustomerOrdersScreen> createState() =>
      _VendorCustomerOrdersScreenState();
}

class _VendorCustomerOrdersScreenState extends State<VendorCustomerOrdersScreen> {
  late FirestoreService _firestoreService;
  late OrderService _orderService;
  String _selectedStatus = 'pending'; // pending, confirmed, cancelled, completed

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _orderService = OrderService();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Orders'),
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
                        _buildStatusChip('pending', 'Pending'),
                        const SizedBox(width: 8),
                        _buildStatusChip('confirmed', 'Confirmed'),
                        const SizedBox(width: 8),
                        _buildStatusChip('completed', 'Completed'),
                        const SizedBox(width: 8),
                        _buildStatusChip('cancelled', 'Cancelled'),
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
              stream: FirebaseFirestore.instance
                  .collection('customer_orders')
                  .where('vendorId', isEqualTo: widget.vendorId)
                  .where('status', isEqualTo: _selectedStatus)
                  .orderBy('orderDate', descending: true)
                  .snapshots(),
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
    final customerName = order['customerName'] ?? 'Unknown Customer';
    final totalAmount = (order['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final status = order['status'] ?? 'pending';
    final orderDate =
        (order['orderDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final items = order['items'] as List<dynamic>? ?? [];

    final statusColor = _getStatusColor(status);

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
                        customerName,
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
                    child: Text(
                      status.toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.white,
                      ),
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
                  // Action buttons
                  if (status == 'pending')
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.errorColor,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () =>
                                _rejectOrder(orderId, customerName),
                            child: Text(
                              'Reject',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.freshColor,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () => _acceptOrder(orderId),
                            child: Text(
                              'Accept',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (status == 'confirmed')
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                      ),
                      onPressed: () => _completeOrder(orderId),
                      child: Text(
                        'Mark as Completed',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.white,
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

  /// Show order details dialog
  void _showOrderDetails(Map<String, dynamic> order) {
    final items = order['items'] as List<dynamic>? ?? [];
    final deliveryAddress = order['deliveryAddress'] ?? 'N/A';
    final customerPhone = order['customerPhone'] ?? 'N/A';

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
              Text(
                'Items Ordered',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              ...items
                  .map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• ${item['productName'] ?? 'Product'} (Qty: ${item['quantity'] ?? 0})',
                          style: GoogleFonts.poppins(fontSize: 11),
                        ),
                      ))
                  .toList(),
              const SizedBox(height: 12),
              Text(
                'Delivery Address',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                deliveryAddress,
                style: GoogleFonts.poppins(fontSize: 11),
              ),
              const SizedBox(height: 12),
              Text(
                'Customer Contact',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                customerPhone,
                style: GoogleFonts.poppins(fontSize: 11),
              ),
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

  /// Accept order
  Future<void> _acceptOrder(String orderId) async {
    try {
      await FirebaseFirestore.instance
          .collection('customer_orders')
          .doc(orderId)
          .update({'status': 'confirmed'});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order accepted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  /// Reject order
  Future<void> _rejectOrder(String orderId, String customerName) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject Order?'),
        content: Text(
          'Are you sure you want to reject order for $customerName?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
            ),
            onPressed: () async {
              Navigator.pop(context);
              try {
                await FirebaseFirestore.instance
                    .collection('customer_orders')
                    .doc(orderId)
                    .update({'status': 'cancelled'});

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Order rejected'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: AppTheme.errorColor,
                    ),
                  );
                }
              }
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  /// Complete order
  Future<void> _completeOrder(String orderId) async {
    try {
      await FirebaseFirestore.instance
          .collection('customer_orders')
          .doc(orderId)
          .update({
            'status': 'completed',
            'completedAt': DateTime.now().toIso8601String(),
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked as completed'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }
}
