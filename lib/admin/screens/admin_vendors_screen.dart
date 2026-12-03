import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';

class AdminVendorsScreen extends StatefulWidget {
  final String adminId;

  const AdminVendorsScreen({
    Key? key,
    required this.adminId,
  }) : super(key: key);

  @override
  State<AdminVendorsScreen> createState() => _AdminVendorsScreenState();
}

class _AdminVendorsScreenState extends State<AdminVendorsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Local Vendors'),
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
                hintText: 'Search vendors...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestoreService.getAllVendorsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.store_outlined,
                            size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text('No vendors',
                            style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                  );
                }

                var vendors = snapshot.data!.docs;

                // Filter by search query
                if (_searchQuery.isNotEmpty) {
                  vendors = vendors
                      .where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final vendorName = (data['vendorName'] ?? data['fullName'] ?? '').toString().toLowerCase();
                        final email = (data['email'] ?? '').toString().toLowerCase();
                        return vendorName.contains(_searchQuery) || email.contains(_searchQuery);
                      })
                      .toList();
                }

                if (vendors.isEmpty) {
                  return Center(
                    child: Text('No vendors found',
                        style: Theme.of(context).textTheme.titleMedium),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: vendors.length,
                  itemBuilder: (context, index) {
                    final doc = vendors[index];
                    final vendorId = doc.id;
                    final data = doc.data() as Map<String, dynamic>;

                    return _buildVendorCard(context, vendorId, data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVendorCard(BuildContext context, String vendorId,
      Map<String, dynamic> data) {
    final vendorName = data['vendorName'] ?? data['fullName'] ?? 'Unknown';
    final email = data['email'] ?? 'N/A';
    final phone = data['phone'] ?? 'N/A';
    final address = data['address'] ?? 'N/A';
    final isActive = data['isActive'] ?? true;
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Icon(
          Icons.store,
          color: isActive ? Colors.green : Colors.red,
        ),
        title: Text(vendorName,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(email, style: Theme.of(context).textTheme.bodySmall),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Email', email),
                _buildInfoRow('Phone', phone),
                _buildInfoRow('Address', address),
                if (createdAt != null)
                  _buildInfoRow('Member Since', '${createdAt.day}/${createdAt.month}/${createdAt.year}'),
                const SizedBox(height: 16),
                _buildStatusSection(isActive),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _showVendorDetails(context, vendorId, data),
                        icon: const Icon(Icons.visibility),
                        label: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _toggleVendorStatus(
                            context, vendorId, isActive),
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
          Expanded(
            child: Text(value,
                style: const TextStyle(fontWeight: FontWeight.bold),
                textAlign: TextAlign.end),
          ),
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

  void _showVendorDetails(BuildContext context, String vendorId,
      Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Vendor Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailField('Vendor Name', data['vendorName']),
              _buildDetailField('Phone', data['phone']),
              _buildDetailField('Email', data['email']),
              _buildDetailField('Address', data['address']),
              _buildDetailField('City', data['city']),
              _buildDetailField('State', data['state']),
              _buildDetailField('Pincode', data['pincode']),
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

  void _toggleVendorStatus(BuildContext context, String vendorId,
      bool currentStatus) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(currentStatus ? 'Suspend Vendor' : 'Activate Vendor'),
        content: Text(currentStatus
            ? 'Are you sure you want to suspend this vendor?'
            : 'Are you sure you want to activate this vendor?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                if (currentStatus) {
                  await _firestoreService.suspendVendor(vendorId);
                } else {
                  await _firestoreService.activateVendor(vendorId);
                }

                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(currentStatus
                        ? 'Vendor suspended'
                        : 'Vendor activated'),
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
