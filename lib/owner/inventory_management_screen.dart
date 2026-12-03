import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import '../services/firestore_service.dart';
import '../services/database_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

class InventoryManagementScreen extends StatefulWidget {
  const InventoryManagementScreen({Key? key}) : super(key: key);

  @override
  State<InventoryManagementScreen> createState() => _InventoryManagementScreenState();
}

class _InventoryManagementScreenState extends State<InventoryManagementScreen> {
  late FirestoreService _firestoreService;
  late DatabaseService _databaseService;
  late AuthService _authService;
  List<Map<String, dynamic>> _inventory = [];
  bool _isLoading = true;
  double _totalValue = 0.0;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _databaseService = DatabaseService();
    _authService = AuthService();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    try {
      final vendorId = _authService.currentUser?.uid ?? 'demo';
      final inventory = await _firestoreService.getVendorInventory(vendorId);
      
      double totalValue = 0.0;
      for (var item in inventory) {
        totalValue += ((item['quantity'] ?? 0) as int) * ((item['sellingPrice'] ?? 0) as num).toDouble();
      }

      if (mounted) {
        setState(() {
          _inventory = inventory;
          _totalValue = totalValue;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading inventory: $e')),
        );
      }
    }
  }

  Future<void> _addInventoryItem() async {
    final TextEditingController productController = TextEditingController();
    final TextEditingController qtyController = TextEditingController();
    final TextEditingController buyingController = TextEditingController();
    final TextEditingController sellingController = TextEditingController();
    final TextEditingController minStockController = TextEditingController(text: '5');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Inventory Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: productController,
                decoration: const InputDecoration(labelText: 'Product Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: buyingController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Buying Price (₹)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: sellingController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Selling Price (₹)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: minStockController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Min Stock Level'),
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
              final vendorId = _authService.currentUser?.uid ?? 'demo';
              final inventoryId = const Uuid().v4();

              final item = {
                'inventoryId': inventoryId,
                'vendorId': vendorId,
                'productId': const Uuid().v4(),
                'productName': productController.text,
                'quantity': int.tryParse(qtyController.text) ?? 0,
                'minStockLevel': int.tryParse(minStockController.text) ?? 5,
                'buyingPrice': double.tryParse(buyingController.text) ?? 0.0,
                'sellingPrice': double.tryParse(sellingController.text) ?? 0.0,
                'lastUpdated': DateTime.now(),
              };

              try {
                await _firestoreService.addInventoryItem(item);
                _loadInventory();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Item added successfully!')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateQuantity(String inventoryId, int currentQty) async {
    final TextEditingController qtyController = TextEditingController(text: currentQty.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Quantity'),
        content: TextField(
          controller: qtyController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'New Quantity'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final newQty = int.tryParse(qtyController.text) ?? currentQty;
                await _firestoreService.updateInventoryItem(
                  inventoryId,
                  {'quantity': newQty, 'lastUpdated': DateTime.now()},
                );
                _loadInventory();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Quantity updated!')),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Management'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Inventory summary cards
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Items',
                                  style: GoogleFonts.poppins(color: Colors.grey),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _inventory.length.toString(),
                                  style: GoogleFonts.poppins(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Inventory Value',
                                  style: GoogleFonts.poppins(color: Colors.grey),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '₹${_totalValue.toStringAsFixed(0)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Inventory list
                Expanded(
                  child: _inventory.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.inventory_2, size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              Text(
                                'No inventory items',
                                style: GoogleFonts.poppins(color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _inventory.length,
                          itemBuilder: (context, index) {
                            final item = _inventory[index];
                            final isLowStock = (item['quantity'] ?? 0) <= (item['minStockLevel'] ?? 5);
                            final itemValue = ((item['quantity'] ?? 0) as int) * ((item['sellingPrice'] ?? 0) as num).toDouble();

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              color: isLowStock ? Colors.red.withOpacity(0.1) : null,
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item['productName'] ?? 'Unknown',
                                                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Qty: ${item['quantity']} | Min: ${item['minStockLevel']}',
                                                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isLowStock)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: Colors.red,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              'Low Stock',
                                              style: GoogleFonts.poppins(
                                                fontSize: 10,
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Value: ₹${itemValue.toStringAsFixed(0)}',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            color: Colors.green,
                                          ),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () => _updateQuantity(
                                            item['inventoryId'],
                                            item['quantity'] ?? 0,
                                          ),
                                          icon: const Icon(Icons.edit, size: 16),
                                          label: const Text('Update'),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addInventoryItem,
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
    );
  }
}
