import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

class ManufacturerRequestsScreen extends StatefulWidget {
  const ManufacturerRequestsScreen({Key? key}) : super(key: key);

  @override
  State<ManufacturerRequestsScreen> createState() => _ManufacturerRequestsScreenState();
}

class _ManufacturerRequestsScreenState extends State<ManufacturerRequestsScreen> {
  late FirestoreService _firestoreService;
  late AuthService _authService;
  List<Map<String, dynamic>> _manufacturers = [];
  String _selectedTab = 'active'; // 'active' or 'past'

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _authService = AuthService();
    _loadManufacturers();
  }

  Future<void> _loadManufacturers() async {
    try {
      final manufacturers = await _firestoreService.getAllManufacturers();
      if (mounted) {
        setState(() {
          _manufacturers = manufacturers;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading manufacturers: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> _filterRequestsByStatus(List<Map<String, dynamic>> requests) {
    if (_selectedTab == 'active') {
      return requests.where((req) {
        final status = req['status'] as String?;
        return status == 'pending' || status == 'approved' || status == 'shipped';
      }).toList();
    } else {
      // Past requests: received, rejected, cancelled
      return requests.where((req) {
        final status = req['status'] as String?;
        return status == 'received' || status == 'rejected' || status == 'cancelled';
      }).toList();
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'shipped':
        return Colors.blue;
      case 'received':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  /// Calculate shelf life based on product type (in days)
  int _getShelfLifeDays(String productType) {
    switch (productType.toLowerCase()) {
      case 'milk':
        return 7; // 7 days
      case 'yogurt':
        return 14; // 14 days
      case 'paneer':
        return 10; // 10 days
      case 'ghee':
        return 365; // 1 year
      case 'cheese':
        return 180; // 6 months
      default:
        return 7;
    }
  }

  /// Auto-calculate expiry date based on manufacturing date and product type
  DateTime _calculateExpiryDate(DateTime manufacturingDate, String productType) {
    return manufacturingDate.add(Duration(days: _getShelfLifeDays(productType)));
  }

  Future<void> _createNewRequest() async {
    String selectedManufacturerId = '';
    String selectedProductType = 'milk';
    final TextEditingController notesController = TextEditingController();
    final Map<String, int> items = {};
    List<Map<String, dynamic>> availableProducts = [];
    DateTime? manufacturingDate;
    DateTime? expiryDate;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('New Manufacturer Request'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Manufacturer dropdown
                DropdownButtonFormField<String>(
                  hint: const Text('Select Manufacturer'),
                  items: _manufacturers.map((mfg) {
                    return DropdownMenuItem<String>(
                      value: mfg['uid'] ?? '',
                      child: Text(mfg['fullName'] ?? 'Unknown'),
                    );
                  }).toList(),
                  onChanged: (value) async {
                    final manufacturerId = value ?? '';
                    setState(() => selectedManufacturerId = manufacturerId);
                    
                    // Fetch manufacturer's actual products from products collection
                    if (manufacturerId.isNotEmpty) {
                      try {
                        // Use getProductsByOwner instead of getManufacturerProducts
                        // Manufacturers save their products in 'products' collection with ownerId
                        final products = await _firestoreService.getProductsByOwner(manufacturerId);
                        // Get first product type - try productType field first, then category
                        if (products.isNotEmpty) {
                          final firstProduct = products[0];
                          selectedProductType = (firstProduct.productType.toString().split('.').last) ?? 'milk';
                        }
                        // Convert ProductModel to Map
                        final productMaps = products.map((p) => {
                          'productId': p.id,
                          'productName': p.productName,
                          'price': p.price,
                          'batch': p.batch,
                          'category': p.productType.toString().split('.').last,
                          'manufacturingDate': p.manufacturingDate,
                        }).toList();
                        
                        setState(() {
                          availableProducts = productMaps;
                          items.clear(); // Clear previous items
                        });
                      } catch (e) {
                        print('Error fetching products: $e');
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error loading products: $e')),
                        );
                      }
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Manufacturing Date Picker
                ElevatedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: manufacturingDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      builder: (context, child) {
                        return Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: ColorScheme.light(
                              primary: Colors.green[600] ?? Colors.green,
                              onPrimary: Colors.white,
                              surface: Colors.white,
                              onSurface: Colors.black,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (picked != null) {
                      setState(() {
                        manufacturingDate = picked;
                        // Auto-calculate expiry date
                        expiryDate = _calculateExpiryDate(picked, selectedProductType);
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(
                    manufacturingDate != null
                        ? 'Mfg: ${manufacturingDate!.day}/${manufacturingDate!.month}/${manufacturingDate!.year}'
                        : 'Select Manufacturing Date',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[100],
                    foregroundColor: Colors.green[700],
                  ),
                ),
                const SizedBox(height: 8),

                // Expiry Date (Auto-calculated with manual override)
                ElevatedButton.icon(
                  onPressed: manufacturingDate != null
                      ? () async {
                          final minDate = manufacturingDate ?? DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: expiryDate ?? minDate.add(Duration(days: _getShelfLifeDays(selectedProductType))),
                            firstDate: minDate,
                            lastDate: DateTime.now().add(const Duration(days: 1095)),
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: ColorScheme.light(
                                    primary: Colors.blue[600] ?? Colors.blue,
                                    onPrimary: Colors.white,
                                    surface: Colors.white,
                                    onSurface: Colors.black,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() {
                              expiryDate = picked;
                            });
                          }
                        }
                      : null,
                  icon: const Icon(Icons.calendar_month, size: 18),
                  label: Text(
                    expiryDate != null
                        ? 'Exp: ${expiryDate!.day}/${expiryDate!.month}/${expiryDate!.year}'
                        : 'Expiry Date (Auto-calculated)',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: expiryDate != null ? Colors.blue[100] : Colors.grey[100],
                    foregroundColor: expiryDate != null ? Colors.blue[700] : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 16),
                // Dynamic items from manufacturer
                if (availableProducts.isNotEmpty) ...[
                  Text(
                    'Available Products',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...availableProducts.map((product) {
                    final productId = product['productId'] ?? '';
                    final productName = product['productName'] ?? 'Unknown';
                    final price = (product['price'] as num?)?.toDouble() ?? 0.0;
                    
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(productName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text('₹$price/unit', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: TextField(
                            keyboardType: TextInputType.number,
                            onChanged: (value) {
                              setState(() {
                                items[productId] = int.tryParse(value) ?? 0;
                              });
                            },
                            decoration: InputDecoration(
                              hintText: '0',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ] else if (selectedManufacturerId.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No products available from this manufacturer'),
                  ),
                ] else ...[
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Select a manufacturer to see available products'),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Additional notes',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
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
              onPressed: selectedManufacturerId.isEmpty || items.isEmpty || manufacturingDate == null
                  ? null
                  : () async {
                      await _submitRequest(
                        selectedManufacturerId,
                        items,
                        notesController.text,
                        manufacturingDate!,
                        expiryDate,
                      );
                      if (mounted) Navigator.pop(context);
                    },
              child: const Text('Send Request'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitRequest(
    String manufacturerId,
    Map<String, int> items,
    String notes,
    DateTime manufacturingDate,
    DateTime? expiryDate,
  ) async {
    try {
      final vendorId = _authService.currentUser?.uid ?? 'demo';
      final requestId = const Uuid().v4();
      
      // Fetch manufacturer's products to get prices and names from 'products' collection
      final manufacturerProducts = await _firestoreService.getProductsByOwner(manufacturerId);
      
      // Create a map of product IDs to products
      final productMap = <String, Map<String, dynamic>>{};
      for (var product in manufacturerProducts) {
        final productId = product.id;
        productMap[productId] = {
          'productId': productId,
          'productName': product.productName,
          'price': product.price,
          'manufacturingDate': product.manufacturingDate,
        };
      }
      
      // Create items list with prices from manufacturer's products
      final itemsList = items.entries.map((e) {
        final product = productMap[e.key];
        final price = (product?['price'] as num?)?.toDouble() ?? 0.0;
        final productName = product?['productName'] ?? e.key;
        
        return {
          'productId': e.key,
          'productName': productName,
          'quantity': e.value,
          'unitPrice': price,  // Include manufacturer's current price
          'totalPrice': price * e.value,
        };
      }).toList();


      final request = {
        'requestId': requestId,
        'vendorId': vendorId,
        'vendorName': _authService.currentUser?.email ?? 'Vendor',
        'manufacturerId': manufacturerId,
        'manufacturerName': _manufacturers
            .firstWhere(
              (m) => m['uid'] == manufacturerId,
              orElse: () => {'fullName': 'Unknown'},
            )['fullName'] ?? 'Unknown',
        'items': itemsList,
        'status': 'pending',
        'requestDate': DateTime.now(),
        'approvalDate': null,
        'notes': notes,
        'manufacturingDate': manufacturingDate,
        'expiryDate': expiryDate ?? _calculateExpiryDate(manufacturingDate, 'milk'),
        'totalQuantity': items.values.fold<int>(0, (a, b) => a + b),
        'estimatedTotalCost': itemsList.fold<double>(0, (sum, item) => sum + (item['totalPrice'] as num).toDouble()),
      };

      await _firestoreService.createManufacturerRequest(request);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request sent successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _updateRequestStatus(String requestId, String newStatus) async {
    try {
      await _firestoreService.updateRequestStatus(requestId, newStatus);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status updated to $newStatus')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _editRequest(Map<String, dynamic> request) async {
    if (request['status'] != 'pending') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Can only edit pending requests')),
      );
      return;
    }

    String selectedManufacturerId = request['manufacturerId'] ?? '';
    final Map<String, int> items = {};
    final TextEditingController notesController = TextEditingController(text: request['notes'] ?? '');

    // Convert items list to map
    if (request['items'] != null) {
      for (var item in request['items']) {
        items[item['id']] = item['quantity'] ?? 0;
      }
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Edit Manufacturer Request'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  hint: const Text('Select Manufacturer'),
                  value: selectedManufacturerId.isEmpty ? null : selectedManufacturerId,
                  items: _manufacturers.map((mfg) {
                    return DropdownMenuItem<String>(
                      value: mfg['uid'] ?? '',
                      child: Text(mfg['fullName'] ?? 'Unknown'),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => selectedManufacturerId = value ?? '');
                  },
                ),
                const SizedBox(height: 16),
                ...[
                  {'name': 'Milk (Liters)', 'id': 'milk'},
                  {'name': 'Yogurt (Cups)', 'id': 'yogurt'},
                  {'name': 'Ghee (Kg)', 'id': 'ghee'},
                  {'name': 'Paneer (Kg)', 'id': 'paneer'},
                ].map((item) {
                  return Row(
                    children: [
                      Expanded(child: Text(item['name'] ?? '')),
                      SizedBox(
                        width: 60,
                        child: TextField(
                          keyboardType: TextInputType.number,
                          onChanged: (value) {
                            setState(() => items[item['id'] as String] = int.tryParse(value) ?? 0);
                          },
                          decoration: InputDecoration(
                            hintText: items[item['id'] as String]?.toString() ?? '0',
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
                const SizedBox(height: 16),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Additional notes',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  final selectedMfgId = selectedManufacturerId.isEmpty 
                    ? (request['manufacturerId'] ?? '') 
                    : selectedManufacturerId;
                  
                  // Fetch manufacturer's products from 'products' collection using getProductsByOwner
                  final manufacturerProducts = await _firestoreService.getProductsByOwner(selectedMfgId);
                  
                  // Map product IDs to products with prices
                  final productMap = <String, Map<String, dynamic>>{};
                  for (var product in manufacturerProducts) {
                    final productId = product.id;
                    productMap[productId] = {
                      'productId': productId,
                      'productName': product.productName,
                      'price': product.price,
                    };
                  }
                  
                  // Create items list with prices
                  final itemsList = [];
                  items.forEach((id, quantity) {
                    if (quantity > 0) {
                      final product = productMap[id];
                      final price = (product?['price'] as num?)?.toDouble() ?? 0.0;
                      itemsList.add({
                        'productId': id,
                        'productName': product?['productName'] ?? id,
                        'quantity': quantity,
                        'unitPrice': price,
                        'totalPrice': price * quantity,
                      });
                    }
                  });
                  
                  final totalCost = itemsList.fold<double>(0, (sum, item) => sum + (item['totalPrice'] as num).toDouble());

                  await _firestoreService.updateManufacturerRequest(request['requestId'], {
                    'manufacturerId': selectedMfgId,
                    'items': itemsList,
                    'notes': notesController.text,
                    'totalQuantity': items.values.fold<int>(0, (a, b) => a + b),
                    'estimatedTotalCost': totalCost,
                  });

                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Request updated successfully!')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelRequest(String requestId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request?'),
        content: const Text('Are you sure you want to cancel this request?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _firestoreService.cancelManufacturerRequest(requestId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request cancelled')),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendorId = _authService.currentUser?.uid ?? 'demo';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manufacturer Requests'),
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _firestoreService.getManufacturerRequests(vendorId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading requests',
                    style: GoogleFonts.poppins(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Error: ${snapshot.error}',
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.shopping_cart, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(
                    'No requests yet',
                    style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _createNewRequest,
                    icon: const Icon(Icons.add),
                    label: const Text('Create Request'),
                  ),
                ],
              ),
            );
          }

          final allRequests = snapshot.data ?? [];
          final filteredRequests = _filterRequestsByStatus(allRequests);

          return Column(
            children: [
              // Tab buttons for Active and Past
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 'active'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: _selectedTab == 'active'
                                    ? Colors.blue
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                          child: Text(
                            'Active Requests',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _selectedTab == 'active'
                                  ? Colors.blue
                                  : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 'past'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: _selectedTab == 'past'
                                    ? Colors.blue
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                          child: Text(
                            'Past Requests',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _selectedTab == 'past'
                                  ? Colors.blue
                                  : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Requests list
              Expanded(
                child: filteredRequests.isEmpty
                    ? Center(
                        child: Text(
                          'No ${_selectedTab} requests',
                          style: GoogleFonts.poppins(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: filteredRequests.length,
                        itemBuilder: (context, index) {
                          final request = filteredRequests[index];
                          return _buildRequestCard(context, request);
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createNewRequest,
        icon: const Icon(Icons.add),
        label: const Text('New Request'),
      ),
    );
  }

  Widget _buildRequestCard(BuildContext context, Map<String, dynamic> request) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request['manufacturerName'] ?? 'Unknown',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Items: ${request['totalQuantity'] ?? 0}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(request['status']).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    request['status'].toString().toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _getStatusColor(request['status']),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (request['notes'] != null && request['notes'].toString().isNotEmpty)
              Text(
                'Notes: ${request['notes']}',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if (request['status'] == 'pending')
                  ElevatedButton.icon(
                    onPressed: () => _editRequest(request),
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                    ),
                  ),
                if (request['status'] == 'pending')
                  ElevatedButton.icon(
                    onPressed: () => _cancelRequest(request['requestId']),
                    icon: const Icon(Icons.close),
                    label: const Text('Cancel'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                  ),
                ElevatedButton.icon(
                  onPressed: () => _showRequestDetails(request),
                  icon: const Icon(Icons.info),
                  label: const Text('Details'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showRequestDetails(Map<String, dynamic> request) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Request Details',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _detailRow('Manufacturer', request['manufacturerName'] ?? ''),
            _detailRow('Total Items', request['totalQuantity'].toString()),
            _detailRow('Status', request['status'].toString()),
            _detailRow('Requested On', request['requestDate'].toString().split(' ')[0]),
            if (request['approvalDate'] != null)
              _detailRow('Approved On', request['approvalDate'].toString().split(' ')[0]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.poppins(color: Colors.grey)),
          Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
