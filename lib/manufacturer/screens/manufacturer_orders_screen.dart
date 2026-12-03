import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/manufacturer_product_model.dart';
import '../../services/firestore_service.dart';
import '../../services/database_service.dart';
import '../../core/constants.dart';

class ManufacturerOrdersScreen extends StatefulWidget {
  final String manufacturerId;

  const ManufacturerOrdersScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<ManufacturerOrdersScreen> createState() =>
      _ManufacturerOrdersScreenState();
}

class _ManufacturerOrdersScreenState extends State<ManufacturerOrdersScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final DatabaseService _databaseService = DatabaseService();
  String _selectedStatus = 'all';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            onSelected: (status) {
              setState(() {
                _selectedStatus = status;
              });
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem<String>(
                value: 'all',
                child: Text('All Orders'),
              ),
              const PopupMenuItem<String>(
                value: 'pending',
                child: Text('Pending'),
              ),
              const PopupMenuItem<String>(
                value: 'shipped',
                child: Text('Shipped'),
              ),
              const PopupMenuItem<String>(
                value: 'delivered',
                child: Text('Delivered'),
              ),
            ],
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _firestoreService.getManufacturerOrders(widget.manufacturerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shopping_bag_outlined,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No orders yet',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('Orders from vendors will appear here',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            );
          }

          var orders = snapshot.data!;

          // Filter by status
          if (_selectedStatus != 'all') {
            orders = orders
                .where((orderData) =>
                    (orderData as Map<String, dynamic>)['status'] ==
                    _selectedStatus)
                .toList();
          }

          if (orders.isEmpty) {
            return Center(
              child: Text('No $_selectedStatus orders',
                  style: Theme.of(context).textTheme.titleMedium),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final orderData = orders[index] as Map<String, dynamic>;
              final orderId = orderData['orderId'] ?? '';

              return _buildOrderCard(context, orderId, orderData);
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(
      BuildContext context, String orderId, Map<String, dynamic> orderData) {
    final vendorName = orderData['vendorName'] ?? 'Unknown Vendor';
    final totalAmount = orderData['totalAmount'] ?? 0.0;
    final status = orderData['status'] ?? 'pending';
    final items = List<Map<String, dynamic>>.from(
        orderData['items'] as List<dynamic>? ?? []);
    final createdAt = (orderData['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vendorName,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('Order #${orderId.substring(0, 8)}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            _buildStatusBadge(status),
          ],
        ),
        subtitle: Text(
          '₹${totalAmount.toStringAsFixed(2)} • Created: ${createdAt.toString().split('.')[0]}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Order Items:',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 12),
                ...items.map((item) => _buildItemRow(context, item)),
                const SizedBox(height: 16),
                _buildOrderDetails(context, orderData),
                const SizedBox(height: 20),
                _buildStatusUpdateButtons(context, orderId, status),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bgColor;
    Color textColor;

    switch (status) {
      case 'pending':
        bgColor = Colors.orange[100]!;
        textColor = Colors.orange[800]!;
        break;
      case 'shipped':
        bgColor = Colors.blue[100]!;
        textColor = Colors.blue[800]!;
        break;
      case 'delivered':
        bgColor = Colors.green[100]!;
        textColor = Colors.green[800]!;
        break;
      default:
        bgColor = Colors.grey[200]!;
        textColor = Colors.grey[800]!;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildItemRow(BuildContext context, Map<String, dynamic> item) {
    final productName = item['productName'] ?? 'Unknown Product';
    final quantity = item['quantity'] ?? 0;
    final unitPrice = item['unitPrice'] ?? 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(productName,
                    style: Theme.of(context).textTheme.bodyMedium),
                Text('Qty: $quantity × ₹${unitPrice.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Text('₹${(quantity * unitPrice).toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildOrderDetails(
      BuildContext context, Map<String, dynamic> orderData) {
    final shippedAt = (orderData['shippedAt'] as Timestamp?)?.toDate();
    final deliveredAt = (orderData['deliveredAt'] as Timestamp?)?.toDate();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const SizedBox(height: 8),
        if (shippedAt != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(Icons.local_shipping, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Text('Shipped: ${shippedAt.toString().split('.')[0]}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        if (deliveredAt != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(Icons.check_circle, size: 16, color: Colors.green),
                const SizedBox(width: 8),
                Text('Delivered: ${deliveredAt.toString().split('.')[0]}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStatusUpdateButtons(
      BuildContext context, String orderId, String currentStatus) {
    if (currentStatus == 'delivered') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green[700]),
            const SizedBox(width: 8),
            Text('Order Delivered',
                style: TextStyle(
                  color: Colors.green[700],
                  fontWeight: FontWeight.bold,
                )),
          ],
        ),
      );
    }

    if (currentStatus == 'shipped') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _updateOrderStatus(context, orderId, 'delivered'),
          icon: const Icon(Icons.check),
          label: const Text('Mark as Delivered'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _updateOrderStatus(context, orderId, 'shipped'),
        icon: const Icon(Icons.local_shipping),
        label: const Text('Mark as Shipped'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue,
        ),
      ),
    );
  }

  void _updateOrderStatus(
      BuildContext context, String orderId, String newStatus) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Mark as ${newStatus.toUpperCase()}?'),
        content: Text('Are you sure you want to mark this order as $newStatus?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _firestoreService.updateManufacturerOrderStatus(
                    orderId, newStatus);
                await _databaseService
                    .updateManufacturerOrderStatus(orderId, newStatus);

                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Order marked as $newStatus')),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }
}
