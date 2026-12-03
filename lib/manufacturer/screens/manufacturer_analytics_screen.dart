import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';
import '../../core/constants.dart';

class ManufacturerAnalyticsScreen extends StatefulWidget {
  final String manufacturerId;

  const ManufacturerAnalyticsScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<ManufacturerAnalyticsScreen> createState() =>
      _ManufacturerAnalyticsScreenState();
}

class _ManufacturerAnalyticsScreenState
    extends State<ManufacturerAnalyticsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  @override
  Widget build(BuildContext context) {
    // Validate manufacturerId
    if (widget.manufacturerId.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Analytics'),
          elevation: 0,
        ),
        body: const Center(
          child: Text('Manufacturer ID not available'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: _firestoreService
                  .getManufacturerStats(widget.manufacturerId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData) {
                  return Center(
                    child: Text('Error loading statistics',
                        style: Theme.of(context).textTheme.titleMedium),
                  );
                }

                final stats = snapshot.data!;
                return Column(
                  children: [
                    _buildStatsGrid(context, stats),
                    const SizedBox(height: 32),
                    _buildProductsAnalytics(context),
                    const SizedBox(height: 32),
                    _buildOrdersAnalytics(context),
                    const SizedBox(height: 32),
                    _buildQRCodeAnalytics(context),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context, Map<String, dynamic> stats) {
    final productsCount = stats['productsCount'] ?? 0;
    final ordersCount = stats['ordersCount'] ?? 0;
    final qrCodesCount = stats['qrCodesCount'] ?? 0;
    final totalRevenue = (stats['totalRevenue'] ?? 0).toDouble();

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        _buildStatCard(
          context,
          'Products',
          productsCount.toString(),
          Icons.inventory,
          Colors.blue,
        ),
        _buildStatCard(
          context,
          'Orders',
          ordersCount.toString(),
          Icons.shopping_bag,
          Colors.green,
        ),
        _buildStatCard(
          context,
          'QR Codes',
          qrCodesCount.toString(),
          Icons.qr_code_2,
          Colors.purple,
        ),
        _buildStatCard(
          context,
          'Revenue',
          '₹${totalRevenue.toStringAsFixed(0)}',
          Icons.currency_rupee,
          Colors.orange,
        ),
      ],
    );
  }

  Widget _buildStatCard(BuildContext context, String title, String value,
      IconData icon, Color color) {
    return Card(
      elevation: 2,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [color.withOpacity(0.1), color.withOpacity(0.05)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                ),
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductsAnalytics(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Products Overview',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('manufacturers')
              .doc(widget.manufacturerId)
              .collection('products')
              .limit(5)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Text('No products yet',
                    style: Theme.of(context).textTheme.bodySmall),
              );
            }

            final products = snapshot.data!.docs;

            return Column(
              children: products.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final productName = data['productName'] ?? 'Unknown';
                final quantity = data['quantity'] ?? 0;
                final price = data['price'] ?? 0.0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(productName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.bold)),
                              Text('Stock: $quantity',
                                  style:
                                      Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('₹${price.toStringAsFixed(2)}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            Text('per unit',
                                style:
                                    Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildOrdersAnalytics(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Orders Status',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('manufacturers')
              .doc(widget.manufacturerId)
              .collection('orders')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Text('No orders yet',
                    style: Theme.of(context).textTheme.bodySmall),
              );
            }

            final docs = snapshot.data!.docs;
            int pendingCount = 0;
            int shippedCount = 0;
            int deliveredCount = 0;

            for (var doc in docs) {
              final status = (doc.data() as Map<String, dynamic>)['status'];
              if (status == 'pending') pendingCount++;
              if (status == 'shipped') shippedCount++;
              if (status == 'delivered') deliveredCount++;
            }

            return Column(
              children: [
                _buildStatusRow(context, 'Pending Orders', pendingCount,
                    Colors.orange, Icons.schedule),
                _buildStatusRow(context, 'Shipped Orders', shippedCount,
                    Colors.blue, Icons.local_shipping),
                _buildStatusRow(context, 'Delivered Orders', deliveredCount,
                    Colors.green, Icons.check_circle),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatusRow(BuildContext context, String label, int count,
      Color color, IconData icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: Theme.of(context).textTheme.bodyMedium),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                count.toString(),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQRCodeAnalytics(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'QR Code Security',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('manufacturers')
              .doc(widget.manufacturerId)
              .collection('secure_qr_codes')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Text('No QR codes generated yet',
                    style: Theme.of(context).textTheme.bodySmall),
              );
            }

            final docs = snapshot.data!.docs;
            int verifiedCount = 0;
            int totalCount = docs.length;

            for (var doc in docs) {
              final isVerified =
                  (doc.data() as Map<String, dynamic>)['isVerified'] ?? false;
              if (isVerified) verifiedCount++;
            }

            final verificationRate =
                totalCount > 0 ? (verifiedCount / totalCount * 100).toInt() : 0;

            return Column(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Total QR Codes',
                                style: Theme.of(context).textTheme.bodyMedium),
                            Text(totalCount.toString(),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Verified',
                                style: Theme.of(context).textTheme.bodyMedium),
                            Text('$verifiedCount/$totalCount',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(
                          value: verificationRate / 100,
                          minHeight: 8,
                          backgroundColor: Colors.grey[300],
                          valueColor: AlwaysStoppedAnimation<Color>(
                            verificationRate >= 80
                                ? Colors.green
                                : Colors.orange,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Verification Rate: $verificationRate%',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: verificationRate >= 80
                                    ? Colors.green
                                    : Colors.orange,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
