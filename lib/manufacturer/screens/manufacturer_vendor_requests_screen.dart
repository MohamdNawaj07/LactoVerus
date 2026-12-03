import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/manufacturer_product_model.dart';
import '../../services/firestore_service.dart';
import '../../services/database_service.dart';
import '../../core/constants.dart';

class ManufacturerVendorRequestsScreen extends StatefulWidget {
  final String manufacturerId;

  const ManufacturerVendorRequestsScreen({
    Key? key,
    required this.manufacturerId,
  }) : super(key: key);

  @override
  State<ManufacturerVendorRequestsScreen> createState() =>
      _ManufacturerVendorRequestsScreenState();
}

class _ManufacturerVendorRequestsScreenState
    extends State<ManufacturerVendorRequestsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final DatabaseService _databaseService = DatabaseService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendor Requests'),
        elevation: 0,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _firestoreService.getPendingVendorRequestsStream(widget.manufacturerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('Error loading requests',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(snapshot.error.toString(),
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox_outlined,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No pending requests',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('Requests from vendors will appear here',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snapshot.data!.length,
            itemBuilder: (context, index) {
              final requestData = snapshot.data![index] as Map<String, dynamic>;
              final requestId = requestData['requestId'] ?? '';

              return _buildRequestCard(context, requestId, requestData);
            },
          );
        },
      ),
    );
  }

  Widget _buildRequestCard(BuildContext context, String requestId,
      Map<String, dynamic> requestData) {
    final vendorId = requestData['vendorId'] ?? '';
    final vendorName = requestData['vendorName'] ?? 'Unknown Vendor';
    final items = List<Map<String, dynamic>>.from(
        requestData['items'] as List<dynamic>? ?? []);
    final requestedAt =
        (requestData['requestedAt'] as Timestamp?)?.toDate() ?? DateTime.now();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vendorName,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${items.length} items requested',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        subtitle: Text(
          'Requested: ${requestedAt.toString().split('.')[0]}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Requested Items:',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 12),
                ...items.map((item) => _buildItemRow(context, item)),
                const SizedBox(height: 24),
                _buildActionButtons(context, requestId, vendorId, vendorName,
                    items, requestData),
              ],
            ),
          ),
        ],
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
                Text('Qty: $quantity × ₹$unitPrice',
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

  Widget _buildActionButtons(
      BuildContext context,
      String requestId,
      String vendorId,
      String vendorName,
      List<Map<String, dynamic>> items,
      Map<String, dynamic> requestData) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _showApprovalDialog(
                    context, requestId, vendorId, vendorName, items),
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
                onPressed: () =>
                    _rejectRequest(context, requestId, vendorId, vendorName),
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
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _showPartialApprovalDialog(
                context, requestId, vendorId, vendorName, items),
            icon: const Icon(Icons.playlist_add_check),
            label: const Text('Partial Approval'),
          ),
        ),
      ],
    );
  }

  void _showApprovalDialog(BuildContext context, String requestId,
      String vendorId, String vendorName, List<Map<String, dynamic>> items) {
    final expectedShipmentController = TextEditingController();
    final notesController = TextEditingController();
    String? selectedDistributorId;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
          title: const Text('Approve Request'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: expectedShipmentController,
                  decoration: const InputDecoration(
                    labelText: 'Expected Shipment Date',
                    hintText: 'YYYY-MM-DD',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    hintText: 'Add any notes about this approval',
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _firestoreService.getAllDistributors(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const CircularProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return Text('Error: ${snapshot.error}');
                    }
                    
                    final distributors = snapshot.data ?? [];
                    
                    if (distributors.isEmpty) {
                      return const Text('No distributors available');
                    }
                    
                    // DEBUG: Log all available distributors
                    print('DEBUG DROPDOWN:');
                    for (var dist in distributors) {
                      print('  Distributor - Name: ${dist['fullName'] ?? dist['email']}, UID: ${dist['uid']}');
                    }
                    
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Select Distributor',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey[400]!),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: DropdownButton<String>(
                            isExpanded: true,
                            underline: const SizedBox(),
                            hint: const Text('Select a distributor'),
                            value: selectedDistributorId,
                            items: distributors
                                .where((d) => (d['uid'] ?? '').isNotEmpty)
                                .map((distributor) {
                              // The uid field in the user document IS the UID
                              final uid = distributor['uid'] as String? ?? '';
                              final name = distributor['fullName'] ??
                                  distributor['email'] ??
                                  'Unknown';
                              print('DEBUG Dropdown Item: Name=$name, UID=$uid');
                              return DropdownMenuItem<String>(
                                value: uid,
                                child: Text('$name ($uid)'),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null && value.isNotEmpty) {
                                print('DEBUG: Selected Distributor ID: $value');
                                setState(() {
                                  selectedDistributorId = value;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (expectedShipmentController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter shipment date')),
                  );
                  return;
                }
                
                if (selectedDistributorId == null || selectedDistributorId!.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please select a distributor')),
                  );
                  return;
                }
                
                // Create ApprovedItem list - handle different field names
                final approvedItems = items
                    .map((item) {
                      return {
                        'productId': item['productId'] ?? '',
                        'productName': item['productName'] ?? '',
                        'quantity': item['quantity'] ?? item['requestedQuantity'] ?? 0,
                        'unitPrice': item['unitPrice'] ?? item['pricePerUnit'] ?? 0.0,
                      };
                    })
                    .toList();

                // Create response with distributor assignment
                final response = VendorRequestResponse(
                  responseId: DateTime.now().millisecondsSinceEpoch.toString(),
                  requestId: requestId,
                  vendorId: vendorId,
                  vendorName: vendorName,
                  manufacturerId: widget.manufacturerId,
                  approvedItems: [],
                  rejectedItems: [],
                  status: VendorRequestResponseStatus.approved,
                  notes: notesController.text,
                  respondedAt: DateTime.now(),
                  expectedShipmentDate:
                      DateTime.parse(expectedShipmentController.text),
                );

                try {
                  // Save to Firestore
                  await _firestoreService.addVendorRequestResponse(response.toJson());
                  
                  // Update original request status to approved
                  await _firestoreService.updateManufacturerRequestStatus(requestId, 'approved');

                  // Create distributor assignment
                  final assignmentId = DateTime.now().millisecondsSinceEpoch.toString();
                  
                  // DEBUG: Log what we're about to save
                  print('DEBUG ASSIGNMENT CREATION:');
                  print('  selectedDistributorId: $selectedDistributorId');
                  print('  selectedDistributorId type: ${selectedDistributorId.runtimeType}');
                  print('  selectedDistributorId isEmpty: ${selectedDistributorId?.isEmpty ?? 'null'}');
                  
                  if (selectedDistributorId == null || selectedDistributorId!.isEmpty) {
                    throw 'Please select a distributor';
                  }

                  // Get distributor name
                  final allDistributors = await _firestoreService.getAllDistributors();
                  String? distributorName;
                  for (var dist in allDistributors) {
                    if (dist['uid'] == selectedDistributorId) {
                      distributorName = dist['fullName'] ?? dist['email'] ?? 'Unknown Distributor';
                      break;
                    }
                  }
                  
                  await _firestoreService.createDistributorAssignment({
                    'assignmentId': assignmentId,
                    'requestId': requestId,
                    'manufacturerId': widget.manufacturerId,
                    'distributorId': selectedDistributorId,
                    'distributorName': distributorName ?? 'Unknown Distributor',
                    'vendorId': vendorId,
                    'vendorName': vendorName,
                    'items': approvedItems,
                    'status': 'pending',
                    'assignedAt': Timestamp.now(),
                    'expectedDeliveryDate': DateTime.parse(expectedShipmentController.text),
                    'notes': notesController.text,
                  });

                  // Save to SQLite (if not web)
                  if (!kIsWeb) {
                    await _databaseService.addVendorRequestResponse(response.toJson());
                  }

                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Request approved and distributor assigned')),
                  );
                } catch (e) {
                  print('Approval error: $e');
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
              ),
              child: const Text('Approve'),
            ),
          ],
        );
        },
      ),
    );
  }

  void _showPartialApprovalDialog(
      BuildContext context,
      String requestId,
      String vendorId,
      String vendorName,
      List<Map<String, dynamic>> items) {
    final selectedItems = <Map<String, dynamic>, bool>{};
    for (var item in items) {
      selectedItems[item] = false;
    }
    final expectedShipmentController = TextEditingController();
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Partial Approval'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Select items to approve:'),
                const SizedBox(height: 12),
                ...items.map((item) {
                  return CheckboxListTile(
                    title: Text(item['productName'] ?? 'Unknown'),
                    subtitle: Text('Qty: ${item['quantity']}'),
                    value: selectedItems[item] ?? false,
                    onChanged: (value) {
                      setState(() {
                        selectedItems[item] = value ?? false;
                      });
                    },
                  );
                }),
                const SizedBox(height: 12),
                TextField(
                  controller: expectedShipmentController,
                  decoration: const InputDecoration(
                    labelText: 'Expected Shipment Date',
                    hintText: 'YYYY-MM-DD',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    hintText: 'Add any notes about this approval',
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final approvedItems = <ApprovedItem>[];
                final rejectedItems = <RejectedItem>[];

                for (var item in items) {
                  if (selectedItems[item] ?? false) {
                    approvedItems.add(ApprovedItem(
                      productId: item['productId'] ?? '',
                      productName: item['productName'] ?? '',
                      requestedQuantity: item['requestedQuantity'] ?? 0,
                      approvedQuantity: item['requestedQuantity'] ?? 0,
                      pricePerUnit: (item['pricePerUnit'] ?? 0).toDouble(),
                    ));
                  } else {
                    rejectedItems.add(RejectedItem(
                      productId: item['productId'] ?? '',
                      productName: item['productName'] ?? '',
                      requestedQuantity: item['requestedQuantity'] ?? 0,
                      reason: 'Not approved in partial approval',
                    ));
                  }
                }

                final response = VendorRequestResponse(
                  responseId: DateTime.now().millisecondsSinceEpoch.toString(),
                  requestId: requestId,
                  vendorId: vendorId,
                  vendorName: vendorName,
                  manufacturerId: widget.manufacturerId,
                  approvedItems: approvedItems,
                  rejectedItems: rejectedItems,
                  status: VendorRequestResponseStatus.partiallyApproved,
                  notes: notesController.text,
                  respondedAt: DateTime.now(),
                  expectedShipmentDate:
                      DateTime.parse(expectedShipmentController.text),
                );

                try {
                  await _firestoreService.addVendorRequestResponse(response.toJson());
                  
                  // Update original request status to partially approved
                  await _firestoreService.updateManufacturerRequestStatus(requestId, 'partially_approved');
                  
                  await _databaseService.addVendorRequestResponse(response.toJson());

                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Partial approval sent successfully')),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
              ),
              child: const Text('Send Partial Approval'),
            ),
          ],
        ),
      ),
    );
  }

  void _rejectRequest(BuildContext context, String requestId, String vendorId,
      String vendorName) {
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject Request'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(
            labelText: 'Rejection Reason',
            hintText: 'Please provide a reason for rejection',
          ),
          maxLines: 4,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final response = VendorRequestResponse(
                responseId: DateTime.now().millisecondsSinceEpoch.toString(),
                requestId: requestId,
                vendorId: vendorId,
                vendorName: vendorName,
                manufacturerId: widget.manufacturerId,
                approvedItems: [],
                rejectedItems: [],
                status: VendorRequestResponseStatus.rejected,
                notes: reasonController.text.isNotEmpty
                    ? reasonController.text
                    : 'Request rejected',
                respondedAt: DateTime.now(),
                expectedShipmentDate: null,
              );

              try {
                await _firestoreService.addVendorRequestResponse(response.toJson());
                
                // Update original request status to rejected
                await _firestoreService.updateManufacturerRequestStatus(requestId, 'rejected');
                
                await _databaseService.addVendorRequestResponse(response.toJson());

                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Request rejected')),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }
}
