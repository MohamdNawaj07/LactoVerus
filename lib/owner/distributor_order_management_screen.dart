import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

/// Screen for distributors to manage orders and status updates
class DistributorOrderManagementScreen extends StatefulWidget {
  const DistributorOrderManagementScreen({Key? key}) : super(key: key);

  @override
  State<DistributorOrderManagementScreen> createState() =>
      _DistributorOrderManagementScreenState();
}

class _DistributorOrderManagementScreenState
    extends State<DistributorOrderManagementScreen> {
  late FirestoreService _firestoreService;
  late AuthService _authService;
  String _selectedStatus = 'all';
  String? _distributorId;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _authService = AuthService();
    _distributorId = _authService.currentUser?.uid;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Assignments'),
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
                children: ['all', 'pending', 'approved', 'in_transit', 'delivered', 'completed']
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
          // Assignments list with real-time updates
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _distributorId != null
                  ? _firestoreService.getDistributorOrderRequestsStream(_distributorId!)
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
                          Icons.assignment,
                          size: 80,
                          color: AppTheme.greyLight,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No assignments',
                          style: GoogleFonts.poppins(fontSize: 16, color: AppTheme.greyDark),
                        ),
                      ],
                    ),
                  );
                }

                // Filter assignments based on selected status
                final allAssignments = snapshot.data!.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
                
                final filteredAssignments = _selectedStatus == 'all'
                    ? allAssignments
                    : allAssignments
                        .where((data) {
                          final status = data['distributorStatus'] as String? ?? 'pending';
                          return status == _selectedStatus;
                        })
                        .toList();

                if (filteredAssignments.isEmpty) {
                  return Center(
                    child: Text(
                      'No assignments with status: ${_formatStatusLabel(_selectedStatus)}',
                      style: GoogleFonts.poppins(color: AppTheme.greyDark),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => Future.delayed(const Duration(milliseconds: 500)),
                  child: ListView.builder(
                    itemCount: filteredAssignments.length,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemBuilder: (context, index) {
                      final data = filteredAssignments[index];
                      return _buildOrderCard(data);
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

  Widget _buildOrderCard(Map<String, dynamic> data) {
    final items = data['items'] as List? ?? [];
    final totalAmount = (data['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final vendorName = data['vendorName'] as String? ?? 'Vendor';
    final vendorEmail = data['vendorId'] as String? ?? 'Unknown';
    final manufacturerName = data['manufacturerName'] as String? ?? 'Unknown';
    final status = data['distributorStatus'] as String? ?? 'pending';
    final deliveryAddress = data['deliveryAddress'] as String? ?? 'Unknown';
    final requestId = data['requestId'] as String? ?? '';
    final expectedDate = (data['expectedDeliveryDate'] as Timestamp?)?.toDate() ?? DateTime.now();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with vendor info and status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vendorEmail,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'From: $manufacturerName',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.greyDark,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Status badge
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
                      const SizedBox(height: 2),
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

            // Expected delivery date
            Row(
              children: [
                Icon(Icons.calendar_today, size: 14, color: AppTheme.greyDark),
                const SizedBox(width: 6),
                Text(
                  expectedDate.year == 1970 
                    ? 'Expected: Not Set' 
                    : 'Expected: ${_formatDate(expectedDate)}',
                  style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.greyDark),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Status info for approved
            if (status == 'approved')
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info, color: Colors.orange, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Assignment approved! Ready to dispatch.',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (status == 'pending')
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pending, color: Colors.orange, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Awaiting approval. Please review and approve.',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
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

            // Total amount and actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                // Status-based actions
                if (status == 'pending')
                  ElevatedButton.icon(
                    onPressed: () => _showApprovalDialog(requestId),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  )
                else if (status == 'approved')
                  ElevatedButton.icon(
                    onPressed: () => _updateDeliveryStatus(requestId, 'in_transit'),
                    icon: const Icon(Icons.local_shipping, size: 18),
                    label: const Text('Dispatch'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.cyan,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  )
                else if (status == 'in_transit')
                  ElevatedButton.icon(
                    onPressed: () => _updateDeliveryStatus(requestId, 'delivered'),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Delivered'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.freshColor,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  )
                else if (status == 'delivered')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green, width: 1),
                    ),
                    child: Text(
                      '⏳ Awaiting QR',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.green,
                      ),
                    ),
                  )
                else if (status == 'completed')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '✅ Completed',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.green,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateDeliveryStatus(String requestId, String newStatus) async {
    try {
      await _firestoreService.updateOrderStatus(
        requestId,
        newStatus,
        'distributor',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Status updated to ${_formatStatusLabel(newStatus)}'),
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

  void _showApprovalDialog(String requestId) {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 3));
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Approve Assignment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Set expected delivery date for this assignment',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.primaryColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Expected: ${_formatDate(selectedDate)}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.calendar_today, color: AppTheme.primaryColor),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (picked != null) {
                          setState(() => selectedDate = picked);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                try {
                  // Update status to approved and set expected delivery date
                  await FirebaseFirestore.instance
                      .collection('vendor_order_requests')
                      .doc(requestId)
                      .update({
                    'distributorStatus': 'approved',
                    'expectedDeliveryDate': Timestamp.fromDate(selectedDate),
                  });
                  
                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('✅ Assignment approved for ${_formatDate(selectedDate)}'),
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
              },
              icon: const Icon(Icons.check),
              label: const Text('Approve'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'approved':
        return Colors.blue;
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
      case 'all':
        return 'All';
      default:
        return status;
    }
  }

  String _getStatusIcon(String status) {
    switch (status) {
      case 'pending':
        return '⏳';
      case 'approved':
        return '✅';
      case 'in_transit':
        return '🚚';
      case 'delivered':
        return '📍';
      case 'completed':
        return '✅';
      default:
        return '❓';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
