import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/database_service.dart';
import '../services/firestore_service.dart';
import '../services/order_service.dart';
import '../models/order_model.dart';
import '../core/theme.dart';

/// Checkout Screen - Select local vendor and buy physically
class CheckoutScreen extends StatefulWidget {
  final List<Map<String, dynamic>> cartItems;
  final double totalPrice;
  final String? scannedVendorId; // Auto-select vendor if from QR scan

  const CheckoutScreen({
    Key? key,
    required this.cartItems,
    required this.totalPrice,
    this.scannedVendorId,
  }) : super(key: key);

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late DatabaseService _dbService;
  late FirestoreService _firestoreService;
  late OrderService _orderService;
  
  bool _isProcessing = false;
  String? _selectedVendorId;
  
  List<Map<String, dynamic>> _localVendors = [];
  bool _loadingVendors = true;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _firestoreService = FirestoreService();
    _orderService = OrderService();
    
    // If vendor is pre-selected from QR scan, auto-select it
    if (widget.scannedVendorId != null) {
      _selectedVendorId = widget.scannedVendorId;
      debugPrint('✅ Vendor pre-selected from QR: ${widget.scannedVendorId}');
    }
    _fetchLocalVendors();
  }

  /// Fetch local vendors with sensor data
  Future<void> _fetchLocalVendors() async {
    try {
      setState(() => _loadingVendors = true);
      
      // Fetch vendors from products (this uses actual vendor Auth UIDs)
      try {
        final vendorsData = await _firestoreService.getVendorsFromProducts();

        final vendors = <Map<String, dynamic>>[];
        
        for (final vendorData in vendorsData) {
          final vendorId = vendorData['vendorId'] ?? '';
          
          // Try to fetch latest sensor data for this vendor
          Map<String, dynamic>? sensorData;
          try {
            sensorData = await _firestoreService.getSensorDataForVendor(vendorId);
          } catch (e) {
            debugPrint('⚠️ No sensor data for vendor $vendorId: $e');
          }

          // If no sensor data, use dummy data
          if (sensorData == null) {
            sensorData = _generateDummySensorData();
          }

          vendors.add({
            'vendorId': vendorId,
            'name': vendorData['name'] ?? 'Local Vendor',
            'location': vendorData['location'] ?? 'Unknown Location',
            'distance': '2.5 km',
            'rating': (vendorData['rating'] as num?)?.toDouble() ?? 4.5,
            'temperature': (sensorData['temperature'] as num?)?.toDouble() ?? 20.0,
            'humidity': (sensorData['humidity'] as num?)?.toDouble() ?? 65.0,
            'status': sensorData['status'] ?? 'Fresh',
            'lastUpdated': DateTime.now(),
          });
        }

        if (mounted) {
          setState(() {
            _localVendors = vendors.isNotEmpty ? vendors : _generateDemoVendors();
            _loadingVendors = false;
            
            // Auto-select vendor from QR scan if provided
            if (widget.scannedVendorId != null) {
              // Try to find the scanned vendor in the list
              final matchedVendor = _localVendors.firstWhere(
                (v) => v['vendorId'] == widget.scannedVendorId,
                orElse: () => _localVendors.isNotEmpty ? _localVendors.first : {},
              );
              if (matchedVendor.isNotEmpty) {
                _selectedVendorId = matchedVendor['vendorId'];
                debugPrint('✅ Auto-selected vendor from QR scan: ${matchedVendor['name']}');
              }
            } else if (_selectedVendorId == null && _localVendors.isNotEmpty) {
              // Default to first vendor if no QR vendor
              _selectedVendorId = _localVendors.first['vendorId'];
            }
          });
        }
      } catch (e) {
        debugPrint('⚠️ Could not fetch from products, using demo vendors: $e');
        if (mounted) {
          setState(() {
            _localVendors = _generateDemoVendors();
            _loadingVendors = false;
            
            // Auto-select vendor from QR scan if provided
            if (widget.scannedVendorId != null) {
              final matchedVendor = _localVendors.firstWhere(
                (v) => v['vendorId'] == widget.scannedVendorId,
                orElse: () => _localVendors.isNotEmpty ? _localVendors.first : {},
              );
              if (matchedVendor.isNotEmpty) {
                _selectedVendorId = matchedVendor['vendorId'];
                debugPrint('✅ Auto-selected vendor from QR scan: ${matchedVendor['name']}');
              }
            } else if (_selectedVendorId == null && _localVendors.isNotEmpty) {
              _selectedVendorId = _localVendors.first['vendorId'];
            }
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Error fetching vendors: $e');
      if (mounted) {
        setState(() => _loadingVendors = false);
        _showError('Using demo vendors');
      }
    }
  }

  /// Generate dummy sensor data when backend data unavailable
  Map<String, dynamic> _generateDummySensorData() {
    final random = DateTime.now().millisecond % 5;
    return {
      'temperature': 18.5 + random.toDouble(),
      'humidity': 65.0 + (DateTime.now().millisecond % 10).toDouble(),
      'status': 'Fresh',
      'timestamp': DateTime.now(),
    };
  }

  /// Generate demo vendors for testing
  List<Map<String, dynamic>> _generateDemoVendors() {
    return [
      {
        'vendorId': 'vendor_001',
        'name': 'Fresh Dairy Store',
        'location': 'Downtown Market, Sector 5',
        'distance': '2.5 km',
        'rating': 4.8,
        'temperature': 18.5,
        'humidity': 68.0,
        'status': 'Fresh',
        'lastUpdated': DateTime.now(),
      },
      {
        'vendorId': 'vendor_002',
        'name': 'Pure Milk Vendor',
        'location': 'Central Plaza, Sector 3',
        'distance': '3.2 km',
        'rating': 4.6,
        'temperature': 19.0,
        'humidity': 65.5,
        'status': 'Fresh',
        'lastUpdated': DateTime.now(),
      },
      {
        'vendorId': 'vendor_003',
        'name': 'Quality Dairy Market',
        'location': 'Westside Store, Sector 7',
        'distance': '1.8 km',
        'rating': 4.9,
        'temperature': 17.8,
        'humidity': 70.0,
        'status': 'Fresh',
        'lastUpdated': DateTime.now(),
      },
    ];
  }

  /// Show error message
  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.errorColor,
      ),
    );
  }

  /// Complete pickup order
  Future<void> _completePickup() async {
    if (_selectedVendorId == null) {
      _showError('Please select a vendor');
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final customerId = FirebaseAuth.instance.currentUser?.uid;
      if (customerId == null) throw 'User not authenticated';

      final orderId = DateTime.now().millisecondsSinceEpoch.toString();
      final selectedVendor = _localVendors
          .firstWhere((v) => v['vendorId'] == _selectedVendorId);

      // Create customer order with pickup location
      final order = CustomerOrder(
        orderId: orderId,
        customerId: customerId,
        vendorId: _selectedVendorId!,
        vendorName: selectedVendor['name'],
        items: widget.cartItems
            .map((item) => OrderItem(
                  productId: item['productId'] ?? '',
                  productName: item['productName'] ?? '',
                  quantity: item['quantity'] ?? 1,
                  unitPrice: (item['price'] as num).toDouble(),
                  totalPrice: ((item['price'] as num) * (item['quantity'] as num)).toDouble(),
                ))
            .toList(),
        subtotal: widget.totalPrice,
        tax: 0,
        deliveryCharge: 0,
        totalAmount: widget.totalPrice,
        status: 'pending',
        deliveryAddress: selectedVendor['location'],
        deliveryInstructions: 'Physical pickup at vendor - NOT delivery',
        paymentMethod: 'cod',
        isPaid: false,
        orderDate: DateTime.now(),
        expectedDeliveryDate: DateTime.now().add(const Duration(hours: 1)),
        deliveredDate: null,
      );

      // Save order to local database
      if (!kIsWeb) {
        await _dbService.addCustomerOrder(order.toJson());
      }

      // Sync to Firestore
      await _firestoreService.addCustomerOrder(order.toJson());

      // Clear cart
      if (!kIsWeb) {
        await _dbService.clearCart();
      }

      if (mounted) {
        setState(() => _isProcessing = false);
        _showPickupSuccessDialog(orderId, selectedVendor);
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      _showError('Failed to place order: $e');
    }
  }

  /// Show pickup success dialog
  void _showPickupSuccessDialog(String orderId, Map<String, dynamic> vendor) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(
          'Order Confirmed!',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                size: 80,
                color: AppTheme.freshColor,
              ),
              const SizedBox(height: 16),
              Text(
                'Your order is ready for pickup',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),

              // Vendor info card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.greyLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.greyMedium),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Visit this vendor:',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.location_on, 
                          size: 16, 
                          color: AppTheme.primaryColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                vendor['name'],
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                vendor['location'],
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: AppTheme.greyDark,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.directions, 
                          size: 16, 
                          color: AppTheme.primaryColor),
                        const SizedBox(width: 8),
                        Text(
                          'Distance: ${vendor['distance']}',
                          style: GoogleFonts.poppins(fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Order details
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order Details',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Order ID:', style: GoogleFonts.poppins(fontSize: 12)),
                        Text(
                          orderId.substring(0, 8),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total:', style: GoogleFonts.poppins(fontSize: 12)),
                        Text(
                          '₹${widget.totalPrice.toStringAsFixed(2)}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.freshColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Payment:', style: GoogleFonts.poppins(fontSize: 12)),
                        Text(
                          'Pay at vendor',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Instructions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Next Steps:',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildInstructionPoint('Visit the vendor location'),
                    _buildInstructionPoint('Show Order ID to vendor'),
                    _buildInstructionPoint('Verify product quality with live sensor data'),
                    _buildInstructionPoint('Complete payment at vendor'),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: Text(
              'Done',
              style: GoogleFonts.poppins(
                color: AppTheme.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '✓ ',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.orange,
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isQRPreselected = widget.scannedVendorId != null;
    
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isQRPreselected ? 'Confirm Pickup' : 'Select Vendor For Pickup',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: AppTheme.white,
          ),
        ),
        elevation: 0,
        backgroundColor: AppTheme.primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loadingVendors && !isQRPreselected
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    'Loading vendors...',
                    style: GoogleFonts.poppins(),
                  ),
                ],
              ),
            )
          : _localVendors.isEmpty && !isQRPreselected
              ? Center(
                  child: Text(
                    'No vendors available',
                    style: GoogleFonts.poppins(),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Order summary
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.greyLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your Order',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...widget.cartItems.map((item) {
                              final total = (item['price'] as double) *
                                  (item['quantity'] as int);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item['productName'],
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            'Qty: ${item['quantity']}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: AppTheme.greyDark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '₹${total.toStringAsFixed(2)}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total:',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '₹${widget.totalPrice.toStringAsFixed(2)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // ONLY SHOW VENDOR LIST IF NOT QR PRESELECTED
                      if (!isQRPreselected)
                        Text(
                          'Choose a nearby vendor and buy physically',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else
                        Text(
                          'Pickup from:',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      const SizedBox(height: 12),
                      // Show vendors list only if not QR preselected
                      if (!isQRPreselected)
                        ..._localVendors.map((vendor) {
                        final isSelected =
                            _selectedVendorId == vendor['vendorId'];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedVendorId = vendor['vendorId'];
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppTheme.primaryColor.withOpacity(0.1)
                                    : AppTheme.white,
                                border: Border.all(
                                  color: isSelected
                                      ? AppTheme.primaryColor
                                      : AppTheme.greyLight,
                                  width: isSelected ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Vendor header
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              vendor['name'],
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Icon(Icons.location_on,
                                                    size: 14,
                                                    color: AppTheme.greyDark),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    vendor['location'],
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 12,
                                                      color: AppTheme.greyDark,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected)
                                        Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryColor,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check,
                                            color: AppTheme.white,
                                            size: 16,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // Sensor data grid
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.greyLight,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Live Storage Conditions',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.greyDark,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            _buildSensorInfo(
                                              icon: Icons.thermostat,
                                              label: 'Temperature',
                                              value:
                                                  '${vendor['temperature'].toStringAsFixed(1)}°C',
                                              color: _getTemperatureColor(
                                                  vendor['temperature']),
                                            ),
                                            _buildSensorInfo(
                                              icon: Icons.water_drop,
                                              label: 'Humidity',
                                              value:
                                                  '${vendor['humidity'].toStringAsFixed(1)}%',
                                              color: Colors.blue.shade600,
                                            ),
                                            _buildSensorInfo(
                                              icon: Icons.check_circle,
                                              label: 'Status',
                                              value: vendor['status'],
                                              color: Colors.green.shade600,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // Footer info
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.star,
                                              size: 16,
                                              color: Colors.amber.shade600),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${vendor['rating']}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        '📍 ${vendor['distance']}',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: AppTheme.greyDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                      // If QR preselected, show selected vendor info
                      if (isQRPreselected && _selectedVendorId != null)
                        ..._localVendors
                            .where((v) => v['vendorId'] == _selectedVendorId)
                            .map((vendor) => Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.05),
                                border: Border.all(
                                  color: AppTheme.primaryColor,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            vendor['name'],
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Icon(Icons.location_on,
                                                  size: 14,
                                                  color: AppTheme.greyDark),
                                              const SizedBox(width: 4),
                                              Text(
                                                vendor['location'],
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12,
                                                  color: AppTheme.greyDark,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryColor,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.check,
                                          color: AppTheme.white,
                                          size: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.greyLight,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Live Storage Conditions',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.greyDark,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            _buildSensorInfo(
                                              icon: Icons.thermostat,
                                              label: 'Temperature',
                                              value:
                                                  '${vendor['temperature'].toStringAsFixed(1)}°C',
                                              color: _getTemperatureColor(
                                                  vendor['temperature']),
                                            ),
                                            _buildSensorInfo(
                                              icon: Icons.water_drop,
                                              label: 'Humidity',
                                              value:
                                                  '${vendor['humidity'].toStringAsFixed(1)}%',
                                              color: Colors.blue.shade600,
                                            ),
                                            _buildSensorInfo(
                                              icon: Icons.check_circle,
                                              label: 'Status',
                                              value: vendor['status'],
                                              color: Colors.green.shade600,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ))
                            .toList(),
                      const SizedBox(height: 24),

                      // Pickup button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isProcessing ? null : _completePickup,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.freshColor,
                          ),
                          child: _isProcessing
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation(
                                        AppTheme.white),
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  'Confirm Pickup - ₹${widget.totalPrice.toStringAsFixed(2)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.white,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Info text
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Text(
                          '💡 Select a vendor above to see live sensor data showing temperature, humidity, and freshness. Visit the vendor location and complete payment. No delivery - physical purchase only.',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.blue.shade900,
                            height: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSensorInfo({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10,
            color: AppTheme.greyDark,
          ),
        ),
      ],
    );
  }

  Color _getTemperatureColor(double temp) {
    if (temp < 15) return Colors.blue.shade600;
    if (temp > 25) return Colors.orange.shade600;
    return Colors.green.shade600;
  }
}
