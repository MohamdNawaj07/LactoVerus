import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';

class VendorInventoryScreen extends StatefulWidget {
  const VendorInventoryScreen({Key? key}) : super(key: key);

  @override
  State<VendorInventoryScreen> createState() => _VendorInventoryScreenState();
}

class _VendorInventoryScreenState extends State<VendorInventoryScreen> {
  final FirestoreService _firestore = FirestoreService();
  final AuthService _auth = AuthService();
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    try {
      final vendorId = _auth.currentUser?.uid ?? 'demo';
      final items = await _firestore.getVendorInventory(vendorId);
      if (mounted) setState(() { _items = items; _isLoading = false; });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _addItem() async {
    final TextEditingController nameC = TextEditingController();
    final TextEditingController qtyC = TextEditingController();
    final TextEditingController buyC = TextEditingController();
    final TextEditingController sellC = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Inventory Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Product Name')),
            TextField(controller: qtyC, decoration: const InputDecoration(labelText: 'Quantity'), keyboardType: TextInputType.number),
            TextField(controller: buyC, decoration: const InputDecoration(labelText: 'Buying Price'), keyboardType: TextInputType.number),
            TextField(controller: sellC, decoration: const InputDecoration(labelText: 'Selling Price'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final inventoryId = DateTime.now().millisecondsSinceEpoch.toString();
              final vendorId = _auth.currentUser?.uid ?? 'demo';
              final item = {
                'inventoryId': inventoryId,
                'vendorId': vendorId,
                'productId': '',
                'productName': nameC.text.trim(),
                'quantity': int.tryParse(qtyC.text) ?? 0,
                'minStockLevel': 5,
                'buyingPrice': double.tryParse(buyC.text) ?? 0,
                'sellingPrice': double.tryParse(sellC.text) ?? 0,
                'location': null,
                'lastUpdated': DateTime.now(),
                'createdAt': DateTime.now(),
              };
              Navigator.pop(context);
              try {
                await _firestore.addInventoryItem(item);
                _loadInventory();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Inventory added')));
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            },
            child: const Text('Add')),
        ],
      ),
    );
  }

  Future<void> _updateQuantity(String inventoryId) async {
    final TextEditingController qtyC = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Quantity'),
        content: TextField(controller: qtyC, decoration: const InputDecoration(labelText: 'Quantity'), keyboardType: TextInputType.number),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: () async {
            final qty = int.tryParse(qtyC.text) ?? 0;
            Navigator.pop(context);
            try {
              await _firestore.updateInventoryItem(inventoryId, {'quantity': qty, 'lastUpdated': DateTime.now()});
              _loadInventory();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Quantity updated')));
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
            }
          }, child: const Text('Save')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory')),
      floatingActionButton: FloatingActionButton(onPressed: _addItem, child: const Icon(Icons.add)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(child: Text('No inventory', style: GoogleFonts.poppins(color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final it = _items[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(it['productName'] ?? ''),
                        subtitle: Text('Qty: ${it['quantity']} | ₹${it['sellingPrice']}'),
                        trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _updateQuantity(it['inventoryId'] ?? '')),
                      ),
                    );
                  },
                ),
    );
  }
}
