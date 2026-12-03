import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/order_service.dart';

/// Distributor Delivery Tracking Screen - Real-time delivery tracking with GPS
class DistributorDeliveryTrackingScreen extends StatefulWidget {
  const DistributorDeliveryTrackingScreen({Key? key}) : super(key: key);

  @override
  State<DistributorDeliveryTrackingScreen> createState() =>
      _DistributorDeliveryTrackingScreenState();
}

class _DistributorDeliveryTrackingScreenState
    extends State<DistributorDeliveryTrackingScreen> {
  final OrderService _orderService = OrderService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late String _distributorId;
  String? _selectedDeliveryId;

  @override
  void initState() {
    super.initState();
    _distributorId = FirebaseAuth.instance.currentUser?.uid ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Tracking'),
        elevation: 0,
        backgroundColor: Colors.blue.shade700,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('distributor_assignments')
            .where('distributorId', isEqualTo: _distributorId)
            .where('status', whereIn: ['ACTIVE', 'IN_TRANSIT', 'in_transit'])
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
                  Icon(Icons.directions,
                      size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('No active deliveries'),
                  const SizedBox(height: 8),
                  const Text(
                    'Start a delivery from Assignments',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            );
          }

          final deliveries = snapshot.data!.docs
              .map((doc) => doc.data() as Map<String, dynamic>)
              .toList();

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: deliveries.length,
            itemBuilder: (context, index) {
              final delivery = deliveries[index];
              return _DeliveryCard(
                delivery,
                _orderService,
                onTap: () {
                  setState(() => _selectedDeliveryId = delivery['assignmentId'] ?? delivery['id']);
                  _showTrackingDetails(context, delivery);
                },
              );
            },
          );
        },
      ),
    );
  }

  void _showTrackingDetails(
      BuildContext context, Map<String, dynamic> delivery) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(20),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Delivery Tracking',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),

              // Delivery Info
              _TrackingInfoCard(delivery),
              const SizedBox(height: 16),

              // Current Location
              _CurrentLocationCard(delivery),
              const SizedBox(height: 16),

              // Status Timeline
              _StatusTimelineCard(delivery),
              const SizedBox(height: 16),

              // Action Buttons
              _TrackingActionButtons(
                delivery,
                _orderService,
                onStatusUpdate: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Delivery status updated'),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Delivery Card Widget
class _DeliveryCard extends StatelessWidget {
  final Map<String, dynamic> delivery;
  final OrderService orderService;
  final VoidCallback onTap;

  const _DeliveryCard(this.delivery, this.orderService, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = delivery['status'] as String?;
    final statusColor = _getStatusColor(status);
    final latitude = delivery['latitude'] as double?;
    final longitude = delivery['longitude'] as double?;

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
          child: Icon(
            status == 'in_transit' ? Icons.directions_run : Icons.local_shipping,
            color: statusColor,
          ),
        ),
        title: Text(
          delivery['vendorName'] ?? 'Unknown Vendor',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Text(
              'To: ${delivery['deliveryLocation'] ?? 'Location pending'}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 4),
            if (latitude != null && longitude != null)
              Text(
                'GPS: ${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
                style: TextStyle(fontSize: 11, color: Colors.blue.shade600),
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
        onTap: onTap,
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'picked_up':
        return Colors.blue;
      case 'in_transit':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}

/// Tracking Info Card
class _TrackingInfoCard extends StatelessWidget {
  final Map<String, dynamic> delivery;

  const _TrackingInfoCard(this.delivery);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Delivery To',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      delivery['vendorName'] ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Order Amount',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${delivery['totalAmount']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'From Manufacturer',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      delivery['pickupLocation'] ?? 'Location pending',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Items',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(delivery['items'] as List?)?.length ?? 0} items',
                      style: const TextStyle(fontWeight: FontWeight.bold),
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
}

/// Current Location Card
class _CurrentLocationCard extends StatelessWidget {
  final Map<String, dynamic> delivery;

  const _CurrentLocationCard(this.delivery);

  @override
  Widget build(BuildContext context) {
    final latitude = delivery['latitude'] as double?;
    final longitude = delivery['longitude'] as double?;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, color: Colors.red.shade500),
                const SizedBox(width: 8),
                const Text(
                  'Current Location',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (latitude != null && longitude != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: 200,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.grey.shade200,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Map placeholder
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.map,
                              size: 48,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'GPS Location Map',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                        // GPS marker
                        Icon(
                          Icons.location_on,
                          size: 40,
                          color: Colors.red.shade500,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Coordinates: $latitude, $longitude',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey.shade100,
                ),
                child: const Text(
                  'Location tracking will start when delivery begins',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Status Timeline Card
class _StatusTimelineCard extends StatelessWidget {
  final Map<String, dynamic> delivery;

  const _StatusTimelineCard(this.delivery);

  @override
  Widget build(BuildContext context) {
    final statuses = [
      {'label': 'Picked Up', 'status': 'picked_up', 'icon': Icons.shopping_bag},
      {'label': 'In Transit', 'status': 'in_transit', 'icon': Icons.directions_run},
      {'label': 'Delivered', 'status': 'delivered', 'icon': Icons.check_circle},
    ];

    final currentStatus = delivery['status'] as String?;
    final currentIndex = statuses.indexWhere((s) => s['status'] == currentStatus);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Delivery Status',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(statuses.length, (index) {
                final status = statuses[index];
                final isCompleted = index < currentIndex;
                final isActive = index == currentIndex;

                return Column(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCompleted || isActive
                            ? Colors.blue.shade600
                            : Colors.grey.shade300,
                      ),
                      child: Icon(
                        status['icon'] as IconData?,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      status['label'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                        color: isCompleted || isActive
                            ? Colors.blue.shade600
                            : Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tracking Action Buttons
class _TrackingActionButtons extends StatelessWidget {
  final Map<String, dynamic> delivery;
  final OrderService orderService;
  final VoidCallback onStatusUpdate;

  const _TrackingActionButtons(
    this.delivery,
    this.orderService, {
    required this.onStatusUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final status = delivery['status'] as String?;
    final deliveryOrderId = delivery['deliveryOrderId'] as String?;

    if (deliveryOrderId == null) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status == 'picked_up')
          ElevatedButton.icon(
            onPressed: () async {
              await orderService.markDeliveryPickedUp(deliveryOrderId);
              onStatusUpdate();
            },
            icon: const Icon(Icons.directions_run),
            label: const Text('Start Delivery (In Transit)'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple.shade600,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          )
        else if (status == 'in_transit')
          ElevatedButton.icon(
            onPressed: () async {
              await orderService.markDeliveryDelivered(deliveryOrderId);
              onStatusUpdate();
            },
            icon: const Icon(Icons.check_circle),
            label: const Text('Mark as Delivered'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade600,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            // Show location update dialog
            _showLocationUpdateDialog(context, deliveryOrderId);
          },
          icon: const Icon(Icons.my_location),
          label: const Text('Update Current Location'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ],
    );
  }

  void _showLocationUpdateDialog(BuildContext context, String deliveryOrderId) {
    final latController = TextEditingController();
    final longController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Location'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: latController,
              decoration: const InputDecoration(
                labelText: 'Latitude',
                hintText: 'e.g., 28.7041',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: longController,
              decoration: const InputDecoration(
                labelText: 'Longitude',
                hintText: 'e.g., 77.1025',
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final lat = double.tryParse(latController.text);
              final long = double.tryParse(longController.text);

              if (lat != null && long != null) {
                orderService.updateDeliveryLocation(
                  deliveryOrderId,
                  lat,
                  long,
                );
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Location updated')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid coordinates')),
                );
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }
}
