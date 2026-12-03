import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/order_service.dart';
import 'distributor_qr_display_screen.dart';

/// Distributor Assignments Screen - View assigned deliveries with two tabs
class DistributorAssignmentsScreen extends StatefulWidget {
  const DistributorAssignmentsScreen({Key? key}) : super(key: key);

  @override
  State<DistributorAssignmentsScreen> createState() =>
      _DistributorAssignmentsScreenState();
}

class _DistributorAssignmentsScreenState
    extends State<DistributorAssignmentsScreen>
    with TickerProviderStateMixin {
  final OrderService _orderService = OrderService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late String _distributorId;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _distributorId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Deliveries'),
        elevation: 0,
        backgroundColor: Colors.blue.shade700,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.local_shipping),
              text: 'Active Orders',
            ),
            Tab(
              icon: Icon(Icons.history),
              text: 'Past Orders',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOrdersList(['pending', 'in_transit']),
          _buildOrdersList(['delivered', 'canceled']),
        ],
      ),
    );
  }

  Widget _buildOrdersList(List<String> statuses) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('distributor_assignments')
          .where('distributorId', isEqualTo: _distributorId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text('Error: ${snapshot.error}'),
              ],
            ),
          );
        }

        final assignments = snapshot.data?.docs
                .map((doc) => doc.data() as Map<String, dynamic>)
                .toList() ??
            [];

        final filtered = assignments
            .where((a) => statuses.contains(a['status'] as String?))
            .toList();

        filtered.sort((a, b) {
          final aTime = (a['assignedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
          final bTime = (b['assignedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
          return bTime.compareTo(aTime);
        });

        if (filtered.isEmpty) {
          final emptyMessage = statuses.contains('pending')
              ? 'No active orders'
              : 'No past orders';
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  statuses.contains('pending')
                      ? Icons.assignment_late
                      : Icons.history,
                  size: 64,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 16),
                Text(emptyMessage),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final assignment = filtered[index];
            return _AssignmentTile(assignment, _orderService);
          },
        );
      },
    );
  }
}

/// Assignment Tile Widget
class _AssignmentTile extends StatelessWidget {
  final Map<String, dynamic> assignment;
  final OrderService orderService;

  const _AssignmentTile(this.assignment, this.orderService);

  @override
  Widget build(BuildContext context) {
    final status = assignment['status'] as String?;
    final statusColor = _getStatusColor(status);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: statusColor.withOpacity(0.2),
          ),
          child: Icon(Icons.local_shipping, color: statusColor),
        ),
        title: Text(
          assignment['vendorName'] ?? 'Unknown Vendor',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Text(
              'From: ${assignment['manufacturerName'] ?? 'Unknown'}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 4),
            Text(
              'Expected: ${_formatDate(assignment['expectedDeliveryDate'])}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            (status ?? '').replaceAll('_', ' ').toUpperCase(),
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.bold,
              fontSize: 10,
            ),
          ),
        ),
        onTap: () {
          _showAssignmentDetails(context, assignment);
        },
      ),
    );
  }

  void _showAssignmentDetails(
      BuildContext context, Map<String, dynamic> assignment) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Assignment Details',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            _DetailRow('Vendor', assignment['vendorName'] ?? 'N/A'),
            _DetailRow('Manufacturer', assignment['manufacturerName'] ?? 'N/A'),
            _DetailRow('Distributor', assignment['distributorName'] ?? 'N/A'),
            _DetailRow('Distributor Phone', assignment['distributorPhone'] ?? 'N/A'),
            _DetailRow(
              'Status',
              (assignment['status'] as String?)?.replaceAll('_', ' ').toUpperCase() ?? 'N/A',
            ),
            _DetailRow(
              'Assigned Date',
              _formatDate(assignment['assignedAt']),
            ),
            _DetailRow(
              'Expected Delivery',
              _formatDate(assignment['expectedDeliveryDate']),
            ),
            if (assignment['deliveredDate'] != null)
              _DetailRow(
                'Delivered Date',
                _formatDate(assignment['deliveredDate']),
              ),
            const SizedBox(height: 12),
            // Display items
            if (assignment['items'] != null && (assignment['items'] as List).isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Items:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  ...(assignment['items'] as List).map((item) {
                    final productName = item['productName'] ?? 'Unknown';
                    final quantity = item['quantity'] ?? 0;
                    final unitPrice = item['unitPrice'] ?? 0.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '• $productName: $quantity units @ Rs.$unitPrice',
                        style: const TextStyle(fontSize: 12),
                      ),
                    );
                  }).toList(),
                  const SizedBox(height: 12),
                ],
              ),
            if (assignment['notes'] != null && (assignment['notes'] as String).isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Notes:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  Text(
                    assignment['notes'] as String,
                    style: const TextStyle(fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DistributorQRDisplayScreen(
                        assignment: assignment,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2),
                label: const Text('View QR Codes'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _showActionDialog(context, assignment);
                },
                icon: const Icon(Icons.edit),
                label: const Text('Update Status'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showActionDialog(BuildContext context, Map<String, dynamic> assignment) {
    final currentStatus = assignment['status'] as String?;
    final nextActions = _getNextActions(currentStatus);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Assignment Status'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: nextActions
              .map((action) => ListTile(
                    title: Text(action['label'] as String? ?? 'Update'),
                    onTap: () {
                      Navigator.pop(context);
                      orderService.updateAssignmentStatus(
                        assignment['assignmentId'] as String,
                        action['status'] as String? ?? 'pending',
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Status updated to ${action['label']}'),
                        ),
                      );
                    },
                  ))
              .toList(),
        ),
      ),
    );
  }

  List<Map<String, String>> _getNextActions(String? currentStatus) {
    switch (currentStatus) {
      case 'pending':
        return [
          {'label': 'Accept Assignment', 'status': 'accepted'},
        ];
      case 'accepted':
        return [
          {'label': 'Start Delivery', 'status': 'in_transit'},
        ];
      case 'in_transit':
        return [
          {'label': 'Mark Delivered', 'status': 'delivered'},
        ];
      default:
        return [];
    }
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      case 'in_transit':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      DateTime? parsedDate;
      
      if (date is Timestamp) {
        parsedDate = date.toDate();
      } else if (date is String) {
        parsedDate = DateTime.parse(date);
      } else if (date is DateTime) {
        parsedDate = date;
      } else {
        return 'N/A';
      }
      
      return '${parsedDate.day}/${parsedDate.month}/${parsedDate.year}';
    } catch (e) {
      return 'N/A';
    }
  }
}

/// Detail Row Widget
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
          Text(label, style: const TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
