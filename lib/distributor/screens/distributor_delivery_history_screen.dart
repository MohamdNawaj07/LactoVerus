import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Distributor Delivery History Screen - Track completed deliveries
class DistributorDeliveryHistoryScreen extends StatefulWidget {
  const DistributorDeliveryHistoryScreen({Key? key}) : super(key: key);

  @override
  State<DistributorDeliveryHistoryScreen> createState() =>
      _DistributorDeliveryHistoryScreenState();
}

class _DistributorDeliveryHistoryScreenState
    extends State<DistributorDeliveryHistoryScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late String _distributorId;
  String _selectedPeriod = 'all'; // all, week, month

  @override
  void initState() {
    super.initState();
    _distributorId = FirebaseAuth.instance.currentUser?.uid ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery History'),
        elevation: 0,
        backgroundColor: Colors.blue.shade700,
      ),
      body: Column(
        children: [
          // Period Filter
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                _PeriodChip('All Time', 'all'),
                _PeriodChip('This Week', 'week'),
                _PeriodChip('This Month', 'month'),
              ],
            ),
          ),
          // History List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('distributor_assignments')
                  .where('distributorId', isEqualTo: _distributorId)
                  .where('status', isEqualTo: 'DELIVERED')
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
                        Icon(Icons.history,
                            size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        const Text('No delivery history'),
                      ],
                    ),
                  );
                }

                final allDeliveries = snapshot.data!.docs
                    .map((doc) => doc.data() as Map<String, dynamic>)
                    .toList();

                // Sort locally by completedAt/deliveredDate descending
                allDeliveries.sort((a, b) {
                  final dateA = (a['completedAt'] ?? a['deliveredDate']) as Timestamp?;
                  final dateB = (b['completedAt'] ?? b['deliveredDate']) as Timestamp?;
                  final timeA = dateA?.toDate() ?? DateTime(1970);
                  final timeB = dateB?.toDate() ?? DateTime(1970);
                  return timeB.compareTo(timeA);
                });

                final filteredDeliveries = _filterDeliveries(allDeliveries);

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filteredDeliveries.length,
                  itemBuilder: (context, index) {
                    final delivery = filteredDeliveries[index];
                    return _DeliveryHistoryTile(
                      delivery,
                      onTap: () => _showDeliveryDetails(context, delivery),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _filterDeliveries(
      List<Map<String, dynamic>> deliveries) {
    final now = DateTime.now();

    return deliveries.where((delivery) {
      final dateField = delivery['completedAt'] ?? delivery['deliveredDate'];
      if (dateField == null) return false;

      try {
        final date = dateField is String 
            ? DateTime.parse(dateField)
            : (dateField as Timestamp).toDate();
        final difference = now.difference(date);

        switch (_selectedPeriod) {
          case 'week':
            return difference.inDays <= 7;
          case 'month':
            return difference.inDays <= 30;
          default:
            return true;
        }
      } catch (e) {
        return false;
      }
    }).toList();
  }

  Widget _PeriodChip(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text(label),
        selected: _selectedPeriod == value,
        onSelected: (selected) {
          setState(() => _selectedPeriod = value);
        },
        backgroundColor: Colors.grey.shade200,
        selectedColor: Colors.blue.shade300,
      ),
    );
  }

  void _showDeliveryDetails(
      BuildContext context, Map<String, dynamic> delivery) {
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
              'Delivery Details',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            _HistoryDetailRow('Delivered To', delivery['vendorName'] ?? 'N/A'),
            _HistoryDetailRow(
              'Order Amount',
              '₹${delivery['totalAmount']}',
              valueColor: Colors.green,
            ),
            _HistoryDetailRow(
              'Items',
              '${(delivery['items'] as List?)?.length ?? 0}',
            ),
            _HistoryDetailRow(
              'Delivered Date',
              _formatDate(delivery['deliveredDate']),
            ),
            if (delivery['deliveryLocation'] != null)
              _HistoryDetailRow(
                'Delivery Location',
                delivery['deliveryLocation'] ?? 'N/A',
              ),
            if (delivery['driverNotes'] != null && 
                (delivery['driverNotes'] as String).isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  const Text(
                    'Driver Notes',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      delivery['driverNotes'] ?? '',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final parsedDate = date is String ? DateTime.parse(date) : date as DateTime;
      return '${parsedDate.day}/${parsedDate.month}/${parsedDate.year} ${parsedDate.hour}:${parsedDate.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'N/A';
    }
  }
}

/// Delivery History Tile
class _DeliveryHistoryTile extends StatelessWidget {
  final Map<String, dynamic> delivery;
  final VoidCallback onTap;

  const _DeliveryHistoryTile(this.delivery, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final totalAmount = delivery['totalAmount'] as num?;
    final itemCount = (delivery['items'] as List?)?.length ?? 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.green.shade100,
          ),
          child: Icon(Icons.check_circle, color: Colors.green.shade600),
        ),
        title: Text(
          delivery['vendorName'] ?? 'Unknown Vendor',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Text(
              '$itemCount items | ₹${totalAmount ?? 0}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 4),
            Text(
              'Delivered: ${_formatDate(delivery['deliveredDate'])}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final parsedDate = date is String ? DateTime.parse(date) : date as DateTime;
      return '${parsedDate.day}/${parsedDate.month}/${parsedDate.year}';
    } catch (e) {
      return 'N/A';
    }
  }
}

/// History Detail Row
class _HistoryDetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _HistoryDetailRow(this.label, this.value, {this.valueColor});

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
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
