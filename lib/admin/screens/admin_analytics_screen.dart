import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';

class AdminAnalyticsScreen extends StatefulWidget {
  final String adminId;

  const AdminAnalyticsScreen({
    Key? key,
    required this.adminId,
  }) : super(key: key);

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Platform Analytics'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _firestoreService.getPlatformAnalytics(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData) {
              return Center(
                child: Text('Error loading analytics',
                    style: Theme.of(context).textTheme.titleMedium),
              );
            }

            final stats = snapshot.data!;
            return Column(
              children: [
                _buildStatsGrid(context, stats),
                const SizedBox(height: 32),
                _buildDetailedStats(context, stats),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context, Map<String, dynamic> stats) {
    final manufacturers = stats['totalManufacturers'] ?? 0;
    final vendors = stats['totalVendors'] ?? 0;
    final products = stats['totalProducts'] ?? 0;
    final orders = stats['totalOrders'] ?? 0;
    final qrCodes = stats['totalQRCodes'] ?? 0;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        _buildStatCard(
          context,
          'Manufacturers',
          manufacturers.toString(),
          Icons.factory,
          Colors.blue,
        ),
        _buildStatCard(
          context,
          'Vendors',
          vendors.toString(),
          Icons.store,
          Colors.green,
        ),
        _buildStatCard(
          context,
          'Products',
          products.toString(),
          Icons.inventory,
          Colors.purple,
        ),
        _buildStatCard(
          context,
          'Orders',
          orders.toString(),
          Icons.shopping_bag,
          Colors.orange,
        ),
        _buildStatCard(
          context,
          'QR Codes',
          qrCodes.toString(),
          Icons.qr_code_2,
          Colors.red,
        ),
      ],
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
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

  Widget _buildDetailedStats(
      BuildContext context, Map<String, dynamic> stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Detailed Overview',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        _buildDetailCard(
          context,
          'Active Manufacturers',
          stats['totalManufacturers']?.toString() ?? '0',
          'Companies producing dairy products',
          Colors.blue,
        ),
        _buildDetailCard(
          context,
          'Active Vendors',
          stats['totalVendors']?.toString() ?? '0',
          'Local vendors distributing products',
          Colors.green,
        ),
        _buildDetailCard(
          context,
          'Total Products',
          stats['totalProducts']?.toString() ?? '0',
          'Products available in the system',
          Colors.purple,
        ),
        _buildDetailCard(
          context,
          'Total Orders',
          stats['totalOrders']?.toString() ?? '0',
          'Orders processed',
          Colors.orange,
        ),
        _buildDetailCard(
          context,
          'QR Codes Generated',
          stats['totalQRCodes']?.toString() ?? '0',
          'Secure QR codes for product verification',
          Colors.red,
        ),
      ],
    );
  }

  Widget _buildDetailCard(
    BuildContext context,
    String title,
    String value,
    String description,
    Color color,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.trending_up, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                value,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
