import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';
import '../core/constants.dart';

/// Admin QR Limit Management Screen - shows QR limit AND usage per user
class AdminQRLimitManagementScreen extends StatefulWidget {
  const AdminQRLimitManagementScreen({Key? key}) : super(key: key);

  @override
  State<AdminQRLimitManagementScreen> createState() =>
      _AdminQRLimitManagementScreenState();
}

class _AdminQRLimitManagementScreenState
    extends State<AdminQRLimitManagementScreen> {
  late FirestoreService _firestoreService;
  late AuthService _authService;

  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _roleFilter = 'all';

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _authService = AuthService();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      setState(() => _isLoading = true);

      final firestore = FirebaseFirestore.instance;
      final snapshot = await firestore
          .collection(AppConstants.usersCollection)
          .where('role', whereIn: ['manufacturer', 'local_vendor'])
          .get();

      final allUsers = snapshot.docs
          .map((doc) => {
                'uid': doc.id,
                'email': doc.data()['email'] ?? 'Unknown',
                'fullName': doc.data()['fullName'] ?? 'Unknown',
                'role': doc.data()['role'] ?? 'unknown',
                'isActive': doc.data()['isActive'] ?? true,
              })
          .toList();

      // Apply filters
      var users = allUsers.where((user) {
        if (_roleFilter != 'all' && user['role'] != _roleFilter) return false;
        if (_searchQuery.isNotEmpty) {
          return user['email'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
              user['fullName'].toString().toLowerCase().contains(_searchQuery.toLowerCase());
        }
        return true;
      }).toList();

      // Fetch QR limits and usage simultaneously
      final enrichedUsers = <Map<String, dynamic>>[];
      for (final user in users) {
        final uid = user['uid'] as String;
        final role = user['role'] as String;
        int limit = 10;
        int used = 0;

        try {
          limit = await _firestoreService.getQRLimitForUser(uid);
        } catch (_) {}

        try {
          if (role == 'manufacturer') {
            used = await _firestoreService.getManufacturerQRCodeCount(uid);
          } else if (role == 'local_vendor') {
            used = await _firestoreService.getVendorQRCodeCount(uid);
          }
        } catch (_) {}

        enrichedUsers.add({
          ...user,
          'limit': limit,
          'used': used,
          'remaining': (limit - used).clamp(0, 9999),
        });
      }

      if (mounted) {
        setState(() {
          _users = enrichedUsers;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading users: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  void _showQRLimitDialog(Map<String, dynamic> user) {
    final controller = TextEditingController(text: user['limit'].toString());
    final limit = user['limit'] as int;
    final used = user['used'] as int;
    final remaining = user['remaining'] as int;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.qr_code_2, color: Colors.indigo),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Edit QR Limit',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(user['fullName'], style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
            Text(user['email'], style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            Row(children: [
              _statChip('Used', '$used', Colors.orange),
              const SizedBox(width: 8),
              _statChip('Limit', '$limit', Colors.blue),
              const SizedBox(width: 8),
              _statChip('Left', '$remaining', remaining > 0 ? Colors.green : Colors.red),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'New QR Limit',
                hintText: 'Enter new limit...',
                border: const OutlineInputBorder(),
                helperText: 'Currently used: $used QR codes',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          ElevatedButton(
            onPressed: () async {
              final newLimit = int.tryParse(controller.text);
              if (newLimit == null || newLimit < 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a valid number')),
                );
                return;
              }
              try {
                await _firestoreService.setQRLimitForUser(user['uid'], newLimit);
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('QR limit updated to $newLimit for ${user['fullName']}'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  _loadUsers();
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
            ),
            child: Text('Update', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: color, fontSize: 14)),
          Text(label, style: GoogleFonts.poppins(fontSize: 10, color: color)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Limit Management'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadUsers,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Stats summary
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.indigo.shade50, Colors.blue.shade50],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.indigo.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _summaryItem('Total Users', '${_users.length}', Icons.people, Colors.indigo),
                      _summaryItem(
                        'Manufacturers',
                        '${_users.where((u) => u['role'] == 'manufacturer').length}',
                        Icons.factory,
                        Colors.orange,
                      ),
                      _summaryItem(
                        'Local Vendors',
                        '${_users.where((u) => u['role'] == 'local_vendor').length}',
                        Icons.store,
                        Colors.green,
                      ),
                    ],
                  ),
                ),

                // Search + filter
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      TextField(
                        onChanged: (v) { _searchQuery = v; _loadUsers(); },
                        decoration: InputDecoration(
                          hintText: 'Search by name or email...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('all', 'All Users'),
                            const SizedBox(width: 8),
                            _filterChip('manufacturer', 'Manufacturers'),
                            const SizedBox(width: 8),
                            _filterChip('local_vendor', 'Local Vendors'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                Expanded(
                  child: _users.isEmpty
                      ? Center(
                          child: Text(
                            'No users found',
                            style: GoogleFonts.poppins(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: _users.length,
                          itemBuilder: (context, index) => _buildUserCard(_users[index]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _summaryItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
        Text(label, style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _filterChip(String value, String label) {
    final isSelected = _roleFilter == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) { _roleFilter = value; _loadUsers(); },
      selectedColor: Colors.indigo.withOpacity(0.2),
      labelStyle: GoogleFonts.poppins(
        color: isSelected ? Colors.indigo : Colors.grey.shade700,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        fontSize: 12,
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final limit = user['limit'] as int;
    final used = user['used'] as int;
    final remaining = user['remaining'] as int;
    final role = user['role'] as String;
    final isActive = user['isActive'] as bool;
    final usagePercent = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;

    Color usageColor;
    if (usagePercent >= 0.9) usageColor = Colors.red;
    else if (usagePercent >= 0.7) usageColor = Colors.orange;
    else usageColor = Colors.green;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: role == 'manufacturer' ? Colors.orange.shade50 : Colors.green.shade50,
                  child: Icon(
                    role == 'manufacturer' ? Icons.factory : Icons.store,
                    color: role == 'manufacturer' ? Colors.orange : Colors.green,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user['fullName'],
                              style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          if (!isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text('Suspended',
                                  style: GoogleFonts.poppins(fontSize: 10, color: Colors.red, fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                      Text(user['email'],
                          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Usage bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('QR Usage', style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600)),
                Text(
                  '$used / $limit used',
                  style: GoogleFonts.poppins(
                    fontSize: 12, fontWeight: FontWeight.w600,
                    color: usageColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: usagePercent,
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(usageColor),
              ),
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                _miniChip('Limit: $limit', Colors.blue),
                const SizedBox(width: 6),
                _miniChip('Used: $used', Colors.orange),
                const SizedBox(width: 6),
                _miniChip('Left: $remaining', remaining > 0 ? Colors.green : Colors.red),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => _showQRLimitDialog(user),
                  icon: const Icon(Icons.edit, size: 14),
                  label: const Text('Edit'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    textStyle: GoogleFonts.poppins(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}
