import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../services/firestore_service.dart';

class AdminQRLimitRequestsScreen extends StatefulWidget {
  final String adminId;

  const AdminQRLimitRequestsScreen({
    Key? key,
    required this.adminId,
  }) : super(key: key);

  @override
  State<AdminQRLimitRequestsScreen> createState() =>
      _AdminQRLimitRequestsScreenState();
}

class _AdminQRLimitRequestsScreenState
    extends State<AdminQRLimitRequestsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _selectedStatus = 'pending';

  Stream<QuerySnapshot> _getRequestsStream() {
    if (_selectedStatus == 'all') {
      return FirebaseFirestore.instance
          .collection('admin_requests')
          .orderBy('requestedAt', descending: true)
          .snapshots();
    }
    return FirebaseFirestore.instance
        .collection('admin_requests')
        .where('status', isEqualTo: _selectedStatus)
        // .orderBy('requestedAt', descending: true)  // Removed to avoid composite index requirement
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Limit Requests'),
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            initialValue: _selectedStatus,
            onSelected: (status) => setState(() => _selectedStatus = status),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'pending', child: Text('⏳ Pending')),
              const PopupMenuItem(value: 'approved', child: Text('✅ Approved')),
              const PopupMenuItem(value: 'rejected', child: Text('❌ Rejected')),
              const PopupMenuItem(value: 'all', child: Text('📋 All')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Text(
                    _selectedStatus.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _getRequestsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(
                    'Error loading requests.\nCheck Firestore rules.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(color: Colors.grey.shade600),
                  ),
                ],
              ),
            );
          }

          var docs = snapshot.data?.docs.toList() ?? [];
          
          // Manually sort by requestedAt instead of relying on Firestore .orderBy
          // Wait, 'all' still uses .orderBy. If we removed it for 'status', we should sort the list locally
          if (_selectedStatus != 'all') {
            docs.sort((a, b) {
              final aData = a.data() as Map<String, dynamic>;
              final bData = b.data() as Map<String, dynamic>;
              final aTime = (aData['requestedAt'] as Timestamp?)?.toDate();
              final bTime = (bData['requestedAt'] as Timestamp?)?.toDate();
              if (aTime == null && bTime == null) return 0;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime); // Descending
            });
          }

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No $_selectedStatus requests',
                    style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'QR limit requests from manufacturers\nwill appear here',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade400),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              return _buildRequestCard(context, doc.id, data);
            },
          );
        },
      ),
    );
  }

  Widget _buildRequestCard(BuildContext context, String requestId, Map<String, dynamic> data) {
    final manufacturerName = data['manufacturerName'] ?? data['userName'] ?? 'Unknown';
    final manufacturerEmail = data['manufacturerEmail'] ?? data['userEmail'] ?? '';
    final currentLimit = data['currentLimit'] ?? 0;
    final requestedLimit = data['requestedLimit'] ?? 0;
    final reason = data['reason'] ?? 'No reason provided';
    final status = data['status'] ?? 'pending';
    final adminNotes = data['adminNotes'];
    final requestedAt = (data['requestedAt'] as Timestamp?)?.toDate();
    final respondedAt = (data['respondedAt'] as Timestamp?)?.toDate();

    Color statusColor;
    IconData statusIcon;
    switch (status) {
      case 'approved':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'rejected':
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
        break;
      default:
        statusColor = Colors.orange;
        statusIcon = Icons.pending;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: statusColor.withOpacity(0.3), width: 1),
      ),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withOpacity(0.1),
          child: Icon(Icons.factory_outlined, color: statusColor),
        ),
        title: Text(
          manufacturerName,
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (manufacturerEmail.isNotEmpty)
              Text(manufacturerEmail, style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey)),
            Row(
              children: [
                Text(
                  '$currentLimit → $requestedLimit QRs',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.blue.shade700, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 10, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        status.toUpperCase(),
                        style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),

                // Request details
                _infoRow(Icons.calendar_today, 'Requested',
                    requestedAt != null ? DateFormat('dd MMM yyyy, hh:mm a').format(requestedAt) : 'Unknown'),
                if (respondedAt != null)
                  _infoRow(Icons.done_all, 'Responded',
                      DateFormat('dd MMM yyyy, hh:mm a').format(respondedAt)),

                const SizedBox(height: 12),
                Text('Reason:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Text(reason, style: GoogleFonts.poppins(fontSize: 13)),
                ),

                if (adminNotes != null && adminNotes.toString().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Admin Notes:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(adminNotes.toString(), style: GoogleFonts.poppins(fontSize: 13)),
                  ),
                ],

                if (status == 'pending') ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _approveRequest(context, requestId, data),
                          icon: const Icon(Icons.check),
                          label: const Text('Approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _rejectRequest(context, requestId, data),
                          icon: const Icon(Icons.close),
                          label: const Text('Reject'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade500),
          const SizedBox(width: 6),
          Text('$label: ', style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
          Expanded(
            child: Text(value, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  void _approveRequest(BuildContext context, String requestId, Map<String, dynamic> data) {
    final notesController = TextEditingController();
    final requestedLimit = data['requestedLimit'] as int? ?? 0;
    final userId = data['manufacturerId'] ?? data['userId'] ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green),
            const SizedBox(width: 8),
            Text('Approve Request', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will set QR limit to $requestedLimit for ${data['manufacturerName'] ?? 'this user'}.',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Admin Notes (Optional)',
                hintText: 'Add approval notes...',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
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
              try {
                await _firestoreService.approveQRLimitRequest(
                  requestId, widget.adminId, notesController.text,
                );
                // Also update the actual qr_limits for the user
                if (userId.isNotEmpty && requestedLimit > 0) {
                  await _firestoreService.setQRLimitForUser(userId, requestedLimit);
                }
                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Request approved & QR limit updated!'),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            child: Text('Approve', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _rejectRequest(BuildContext context, String requestId, Map<String, dynamic> data) {
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.cancel, color: Colors.red),
            const SizedBox(width: 8),
            Text('Reject Request', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ],
        ),
        content: TextField(
          controller: notesController,
          decoration: const InputDecoration(
            labelText: 'Rejection Reason (Required)',
            hintText: 'Explain why this request is rejected...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          ElevatedButton(
            onPressed: () async {
              if (notesController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please provide a reason')),
                );
                return;
              }
              try {
                await _firestoreService.rejectQRLimitRequest(
                  requestId, widget.adminId, notesController.text,
                );
                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Request rejected'), backgroundColor: Colors.orange),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: Text('Reject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
