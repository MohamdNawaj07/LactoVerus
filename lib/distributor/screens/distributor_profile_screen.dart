import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Distributor Profile Screen - Manage distributor information
class DistributorProfileScreen extends StatefulWidget {
  const DistributorProfileScreen({Key? key}) : super(key: key);

  @override
  State<DistributorProfileScreen> createState() =>
      _DistributorProfileScreenState();
}

class _DistributorProfileScreenState extends State<DistributorProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late String _distributorId;
  bool _isEditing = false;

  // Controllers
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _locationController;
  late TextEditingController _vehicleTypeController;
  late TextEditingController _licenseController;

  @override
  void initState() {
    super.initState();
    _distributorId = _auth.currentUser?.uid ?? '';
    _initializeControllers();
    _loadProfileData();
  }

  void _initializeControllers() {
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
    _locationController = TextEditingController();
    _vehicleTypeController = TextEditingController();
    _licenseController = TextEditingController();
  }

  Future<void> _loadProfileData() async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_distributorId)
          .get();

      if (doc.exists) {
        final data = doc.data() ?? {};
        setState(() {
          _nameController.text = data['displayName'] ?? '';
          _emailController.text = data['email'] ?? '';
          _phoneController.text = data['phone'] ?? '';
          _locationController.text = data['location'] ?? '';
          _vehicleTypeController.text = data['vehicleType'] ?? '';
          _licenseController.text = data['licenseNumber'] ?? '';
        });
      }
    } catch (e) {
      print('Error loading profile: $e');
    }
  }

  Future<void> _updateProfile() async {
    try {
      await _firestore.collection('users').doc(_distributorId).set({
        'displayName': _nameController.text,
        'phone': _phoneController.text,
        'location': _locationController.text,
        'vehicleType': _vehicleTypeController.text,
        'licenseNumber': _licenseController.text,
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

      setState(() => _isEditing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating profile: $e')),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _vehicleTypeController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        elevation: 0,
        backgroundColor: Colors.blue.shade700,
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => setState(() => _isEditing = true),
            )
          else
            TextButton(
              onPressed: _updateProfile,
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile Header
            _ProfileHeader(_auth.currentUser?.photoURL),
            const SizedBox(height: 24),

            // Profile Information Section
            _buildSection(
              title: 'Personal Information',
              children: [
                _buildTextField(
                  label: 'Full Name',
                  controller: _nameController,
                  enabled: _isEditing,
                  icon: Icons.person,
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  label: 'Email',
                  controller: _emailController,
                  enabled: false,
                  icon: Icons.email,
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  label: 'Phone Number',
                  controller: _phoneController,
                  enabled: _isEditing,
                  icon: Icons.phone,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  label: 'Current Location',
                  controller: _locationController,
                  enabled: _isEditing,
                  icon: Icons.location_on,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Vehicle Information Section
            _buildSection(
              title: 'Vehicle Information',
              children: [
                _buildTextField(
                  label: 'Vehicle Type',
                  controller: _vehicleTypeController,
                  enabled: _isEditing,
                  icon: Icons.directions_bike,
                  hintText: 'e.g., Motorcycle, Auto, Car',
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  label: 'License Number',
                  controller: _licenseController,
                  enabled: _isEditing,
                  icon: Icons.card_giftcard,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Statistics Section
            _buildStatisticsSection(),
            const SizedBox(height: 24),

            // Action Buttons
            if (!_isEditing) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Sign Out'),
                        content:
                            const Text('Are you sure you want to sign out?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () async {
                              await _auth.signOut();
                              if (mounted) {
                                Navigator.of(context)
                                    .pushReplacementNamed('/login');
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            child: const Text('Sign Out'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign Out'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => _isEditing = false);
                        _loadProfileData();
                      },
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _updateProfile,
                      child: const Text('Save Changes'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: children),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required bool enabled,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? hintText,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        filled: !enabled,
        fillColor: !enabled ? Colors.grey.shade100 : null,
      ),
    );
  }

  Widget _buildStatisticsSection() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _getStatistics(),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? {};
        final totalDeliveries = stats['totalDeliveries'] ?? 0;
        final completedToday = stats['completedToday'] ?? 0;
        final totalEarnings = stats['totalEarnings'] ?? 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Statistics',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Total Deliveries',
                    value: totalDeliveries.toString(),
                    icon: Icons.local_shipping,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    title: 'Today',
                    value: completedToday.toString(),
                    icon: Icons.check_circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    title: 'Earnings',
                    value: '₹${totalEarnings}',
                    icon: Icons.attach_money,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<Map<String, dynamic>> _getStatistics() async {
    try {
      final deliveries = await _firestore
          .collection('distributor_delivery_orders')
          .where('distributorId', isEqualTo: _distributorId)
          .where('status', isEqualTo: 'delivered')
          .get();

      final now = DateTime.now();
      final completedToday = deliveries.docs
          .where((doc) {
            final deliveredDate = doc['deliveredDate'] as String?;
            if (deliveredDate == null) return false;
            final date = DateTime.parse(deliveredDate);
            return date.day == now.day &&
                date.month == now.month &&
                date.year == now.year;
          })
          .length;

      final totalEarnings = deliveries.docs
          .fold<double>(0, (sum, doc) => sum + ((doc['totalAmount'] as num?) ?? 0).toDouble());

      return {
        'totalDeliveries': deliveries.docs.length,
        'completedToday': completedToday,
        'totalEarnings': totalEarnings.toStringAsFixed(2),
      };
    } catch (e) {
      return {
        'totalDeliveries': 0,
        'completedToday': 0,
        'totalEarnings': 0,
      };
    }
  }
}

/// Profile Header Widget
class _ProfileHeader extends StatelessWidget {
  final String? photoUrl;

  const _ProfileHeader(this.photoUrl);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: [Colors.blue.shade600, Colors.blue.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundImage:
                photoUrl != null ? NetworkImage(photoUrl!) : null,
            child: photoUrl == null
                ? const Icon(Icons.person, size: 40, color: Colors.white)
                : null,
            backgroundColor: Colors.blue.shade800,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FirebaseAuth.instance.currentUser?.displayName ??
                      'Distributor',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  FirebaseAuth.instance.currentUser?.email ?? 'No email',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Stat Card Widget
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.blue.shade600, size: 24),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
