import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';

class AdminManufacturersScreen extends StatefulWidget {
  final String adminId;

  const AdminManufacturersScreen({
    Key? key,
    required this.adminId,
  }) : super(key: key);

  @override
  State<AdminManufacturersScreen> createState() =>
      _AdminManufacturersScreenState();
}

class _AdminManufacturersScreenState extends State<AdminManufacturersScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manufacturers'),
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
              decoration: InputDecoration(
                hintText: 'Search manufacturers...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestoreService.getAllManufacturersStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.factory_outlined,
                            size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text('No manufacturers',
                            style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                  );
                }

                var manufacturers = snapshot.data!.docs;

                // Filter by search query
                if (_searchQuery.isNotEmpty) {
                  manufacturers = manufacturers
                      .where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final companyName = (data['companyName'] ?? data['fullName'] ?? '').toString().toLowerCase();
                        final email = (data['email'] ?? '').toString().toLowerCase();
                        return companyName.contains(_searchQuery) || email.contains(_searchQuery);
                      })
                      .toList();
                }

                if (manufacturers.isEmpty) {
                  return Center(
                    child: Text('No manufacturers found',
                        style: Theme.of(context).textTheme.titleMedium),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: manufacturers.length,
                  itemBuilder: (context, index) {
                    final doc = manufacturers[index];
                    final manufacturerId = doc.id;
                    final data = doc.data() as Map<String, dynamic>;

                    return _buildManufacturerCard(
                        context, manufacturerId, data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManufacturerCard(BuildContext context, String manufacturerId,
      Map<String, dynamic> data) {
    final companyName = data['companyName'] ?? data['fullName'] ?? 'Unknown';
    final contactPerson = data['contactPerson'] ?? data['fullName'] ?? 'N/A';
    final email = data['email'] ?? 'N/A';
    final phone = data['phone'] ?? 'N/A';
    final isActive = data['isActive'] ?? true;
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Icon(
          Icons.factory,
          color: isActive ? Colors.green : Colors.red,
        ),
        title: Text(companyName,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(email,
            style: Theme.of(context).textTheme.bodySmall),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Contact', contactPerson),
                _buildInfoRow('Email', email),
                _buildInfoRow('Phone', phone),
                if (createdAt != null)
                  _buildInfoRow('Member Since', '${createdAt.day}/${createdAt.month}/${createdAt.year}'),
                const SizedBox(height: 16),
                _buildStatusSection(isActive),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _showManufacturerDetails(
                            context, manufacturerId, data),
                        icon: const Icon(Icons.visibility),
                        label: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _toggleManufacturerStatus(
                            context, manufacturerId, isActive),
                        icon: Icon(isActive ? Icons.block : Icons.check),
                        label: Text(isActive ? 'Suspend' : 'Activate'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isActive ? Colors.red : Colors.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStatusSection(bool isActive) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isActive ? Colors.green[50] : Colors.red[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isActive ? Colors.green[200]! : Colors.red[200]!,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.block,
            color: isActive ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 12),
          Text(
            isActive ? 'Status: Active' : 'Status: Suspended',
            style: TextStyle(
              color: isActive ? Colors.green[700] : Colors.red[700],
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void _showManufacturerDetails(BuildContext context, String manufacturerId,
      Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Manufacturer Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailField('Company Name', data['companyName']),
              _buildDetailField('Contact Person', data['contactPerson']),
              _buildDetailField('Phone', data['phone']),
              _buildDetailField('Email', data['email']),
              _buildDetailField('Address', data['address']),
              _buildDetailField('City', data['city']),
              _buildDetailField('State', data['state']),
              _buildDetailField('Pincode', data['pincode']),
              _buildDetailField('Certification', data['certification']),
              _buildDetailField('Description', data['description']),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailField(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(value?.toString() ?? 'N/A',
              style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  void _toggleManufacturerStatus(BuildContext context, String manufacturerId,
      bool currentStatus) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(currentStatus ? 'Suspend Manufacturer' : 'Activate Manufacturer'),
        content: Text(currentStatus
            ? 'Are you sure you want to suspend this manufacturer?'
            : 'Are you sure you want to activate this manufacturer?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                if (currentStatus) {
                  await _firestoreService.suspendManufacturer(manufacturerId);
                } else {
                  await _firestoreService.activateManufacturer(manufacturerId);
                }

                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(currentStatus
                        ? 'Manufacturer suspended'
                        : 'Manufacturer activated'),
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: currentStatus ? Colors.red : Colors.green,
            ),
            child: Text(currentStatus ? 'Suspend' : 'Activate'),
          ),
        ],
      ),
    );
  }
}
