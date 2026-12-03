import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product_model.dart';
import '../models/sensor_model.dart';
import '../core/constants.dart';

/// Service for handling Firestore database operations
class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==================== PRODUCT OPERATIONS ====================

  /// Add a new product to Firestore
  Future<void> addProduct(ProductModel product) async {
    try {
      await _firestore
          .collection(AppConstants.productsCollection)
          .doc(product.id)
          .set(product.toJson());
    } catch (e) {
      throw 'Failed to add product: ${e.toString()}';
    }
  }

  /// Get all products by owner ID
  Future<List<ProductModel>> getProductsByOwner(String ownerId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .where('ownerId', isEqualTo: ownerId)
          .get();

      // Sort locally instead of using orderBy to avoid composite index requirement
      final products = snapshot.docs
          .map((doc) => ProductModel.fromJson(doc.data()))
          .toList();
      
      // Sort by createdAt descending
      products.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      
      return products;
    } catch (e) {
      throw 'Failed to fetch products: ${e.toString()}';
    }
  }

  /// Get products by vendor (filters by ownerId and addedBy='local_vendor')
  Future<List<ProductModel>> getProductsByVendor(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .where('ownerId', isEqualTo: vendorId)
          .get();

      // Sort locally instead of using orderBy to avoid composite index requirement
      final products = snapshot.docs
          .map((doc) => ProductModel.fromJson(doc.data()))
          .toList();
      
      // Sort by createdAt descending
      products.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      
      return products;
    } catch (e) {
      throw 'Failed to fetch vendor products: ${e.toString()}';
    }
  }

  /// Get product by ID
  Future<ProductModel?> getProductById(String productId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.productsCollection)
          .doc(productId)
          .get();

      if (doc.exists) {
        return ProductModel.fromJson(doc.data()!);
      }
      return null;
    } catch (e) {
      throw 'Failed to fetch product: ${e.toString()}';
    }
  }

  /// Get product by QR code
  Future<ProductModel?> getProductByQRCode(String qrCode) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .where('qrCode', isEqualTo: qrCode)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        return ProductModel.fromJson(snapshot.docs.first.data());
      }
      return null;
    } catch (e) {
      throw 'Failed to fetch product by QR: ${e.toString()}';
    }
  }

  /// Update product
  Future<void> updateProduct(ProductModel product) async {
    try {
      await _firestore
          .collection(AppConstants.productsCollection)
          .doc(product.id)
          .update({
        'productName': product.productName,
        'batch': product.batch,
        'price': product.price,
        'manufacturingDate': Timestamp.fromDate(product.manufacturingDate),
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      throw 'Failed to update product: ${e.toString()}';
    }
  }

  /// Delete product
  Future<void> deleteProduct(String productId) async {
    try {
      await _firestore
          .collection(AppConstants.productsCollection)
          .doc(productId)
          .delete();
    } catch (e) {
      throw 'Failed to delete product: ${e.toString()}';
    }
  }

  // ==================== SENSOR DATA OPERATIONS ====================

  /// Store sensor data in Firestore
  Future<void> storeSensorData(SensorModel sensorData) async {
    try {
      await _firestore
          .collection(AppConstants.sensorsCollection)
          .doc(sensorData.id)
          .set(sensorData.toJson());
    } catch (e) {
      throw 'Failed to store sensor data: ${e.toString()}';
    }
  }

  /// Get latest sensor data for a product
  Future<SensorModel?> getLatestSensorData(String productId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.sensorsCollection)
          .where('productId', isEqualTo: productId)
          .limit(100) // Get more records and sort locally to avoid composite index
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      // Sort locally by timestamp descending and get the latest
      final sorted = snapshot.docs.toList()
        ..sort((a, b) {
          final timeA = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
          final timeB = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
          return timeB.compareTo(timeA); // descending
        });

      return SensorModel.fromJson(sorted.first.data());
    } catch (e) {
      throw 'Failed to fetch sensor data: ${e.toString()}';
    }
  }

  /// Get all sensor data for a product (historical)
  Future<List<SensorModel>> getSensorDataHistory(String productId, {int limit = 50}) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.sensorsCollection)
          .where('productId', isEqualTo: productId)
          .limit(limit)
          .get();

      // Sort locally by timestamp descending to avoid composite index
      final sorted = snapshot.docs.toList()
        ..sort((a, b) {
          final timeA = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
          final timeB = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
          return timeB.compareTo(timeA); // descending
        });

      return sorted.map((doc) => SensorModel.fromJson(doc.data())).toList();
    } catch (e) {
      throw 'Failed to fetch sensor history: ${e.toString()}';
    }
  }

  /// Real-time stream of sensor data for a product
  Stream<SensorModel?> streamLatestSensorData(String productId) {
    return _firestore
        .collection(AppConstants.sensorsCollection)
        .where('productId', isEqualTo: productId)
        .limit(100) // Get more docs and sort in code to avoid composite index
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) {
        return null;
      }

      // Sort locally by timestamp descending and get the latest
      final sorted = snapshot.docs.toList()
        ..sort((a, b) {
          final timeA = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
          final timeB = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
          return timeB.compareTo(timeA);
        });

      return SensorModel.fromJson(sorted.first.data());
    });
  }

  // ==================== UTILITY OPERATIONS ====================

  /// Check if product exists
  Future<bool> productExists(String productId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.productsCollection)
          .doc(productId)
          .get();
      return doc.exists;
    } catch (e) {
      return false;
    }
  }

  /// Get total products count for an owner
  Future<int> getProductsCountByOwner(String ownerId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .where('ownerId', isEqualTo: ownerId)
          .count()
          .get();
      return snapshot.count ?? 0;
    } catch (e) {
      return 0;
    }
  }

  /// Get average verification status for owner's products
  /// Returns percentage of Fresh products
  Future<double> getProductQualityScore(String ownerId) async {
    try {
      final products = await getProductsByOwner(ownerId);
      if (products.isEmpty) return 0.0;

      int freshCount = 0;
      for (var product in products) {
        final latestSensor = await getLatestSensorData(product.id);
        if (latestSensor?.verificationStatus == 'Fresh') {
          freshCount++;
        }
      }

      return (freshCount / products.length) * 100;
    } catch (e) {
      return 0.0;
    }
  }

  // ==================== CLOUD STORAGE INTEGRATION ====================

  /// Save test report to Cloud Storage
  Future<String?> saveTestReportToCloud({
    required String productId,
    required String reportContent,
    required String fileName,
  }) async {
    try {
      // This would be implemented with Firebase Storage
      // For now, we'll return a placeholder URL
      return 'gs://dairy-auth-project.appspot.com/reports/$fileName';
    } catch (e) {
      throw 'Failed to save report to cloud: ${e.toString()}';
    }
  }

  /// Get test reports from Cloud Storage
  Future<List<String>> getTestReports(String productId) async {
    try {
      // This would fetch from Firebase Storage
      // For now, return empty list as placeholder
      return [];
    } catch (e) {
      throw 'Failed to fetch test reports: ${e.toString()}';
    }
  }

  /// Get all products (for customer browsing)
  Future<List<ProductModel>> getAllProducts() async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => ProductModel.fromJson(doc.data())).toList();
    } catch (e) {
      throw 'Failed to fetch all products: ${e.toString()}';
    }
  }

  /// Add order to Firestore
  Future<void> addOrder(Map<String, dynamic> order) async {
    try {
      await _firestore
          .collection('orders')
          .doc(order['id'])
          .set(order);
    } catch (e) {
      throw 'Failed to place order: ${e.toString()}';
    }
  }

  // ==================== VENDOR ORDER OPERATIONS ====================

  /// Get orders for a vendor
  Future<List<Map<String, dynamic>>> getVendorOrders(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('vendor_orders')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      // Sort locally to avoid requiring composite index
      final orders = snapshot.docs.map((doc) => doc.data()).toList();
      orders.sort((a, b) {
        final dateA = (a['orderDate'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final dateB = (b['orderDate'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return dateB.compareTo(dateA); // descending
      });
      return orders;
    } catch (e) {
      throw 'Failed to fetch vendor orders: ${e.toString()}';
    }
  }

  /// Update vendor order status
  Future<void> updateVendorOrderStatus(String orderId, String status) async {
    try {
      await _firestore
          .collection('vendor_orders')
          .doc(orderId)
          .update({'status': status});
    } catch (e) {
      throw 'Failed to update order status: ${e.toString()}';
    }
  }

  /// Add vendor order
  Future<void> addVendorOrder(Map<String, dynamic> order) async {
    try {
      await _firestore
          .collection('vendor_orders')
          .doc(order['orderId'])
          .set(order);
    } catch (e) {
      throw 'Failed to add vendor order: ${e.toString()}';
    }
  }

  // ==================== INVENTORY OPERATIONS ====================

  /// Get vendor inventory
  Future<List<Map<String, dynamic>>> getVendorInventory(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('vendor_inventory')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw 'Failed to fetch inventory: ${e.toString()}';
    }
  }

  /// Update inventory item
  Future<void> updateInventoryItem(String inventoryId, Map<String, dynamic> data) async {
    try {
      await _firestore
          .collection('vendor_inventory')
          .doc(inventoryId)
          .update(data);
    } catch (e) {
      throw 'Failed to update inventory: ${e.toString()}';
    }
  }

  /// Add inventory item
  Future<void> addInventoryItem(Map<String, dynamic> item) async {
    try {
      await _firestore
          .collection('vendor_inventory')
          .doc(item['inventoryId'])
          .set(item);
    } catch (e) {
      throw 'Failed to add inventory item: ${e.toString()}';
    }
  }

  // ==================== MANUFACTURER REQUEST OPERATIONS ====================

  /// Get manufacturer requests for vendor
  Future<List<Map<String, dynamic>>> getManufacturerRequests(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('manufacturer_requests')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      // Sort by requestDate on client side to avoid needing composite index
      final requests = snapshot.docs.map((doc) => doc.data()).toList();
      requests.sort((a, b) {
        final dateA = (a['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();
        final dateB = (b['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      return requests;
    } catch (e) {
      throw 'Failed to fetch manufacturer requests: ${e.toString()}';
    }
  }

  /// Create manufacturer request
  Future<void> createManufacturerRequest(Map<String, dynamic> request) async {
    try {
      await _firestore
          .collection('manufacturer_requests')
          .doc(request['requestId'])
          .set(request);
    } catch (e) {
      throw 'Failed to create manufacturer request: ${e.toString()}';
    }
  }

  /// Update request status
  Future<void> updateRequestStatus(String requestId, String status) async {
    try {
      await _firestore
          .collection('manufacturer_requests')
          .doc(requestId)
          .update({'status': status, 'approvalDate': Timestamp.now()});
    } catch (e) {
      throw 'Failed to update request status: ${e.toString()}';
    }
  }

  /// Update manufacturer request
  Future<void> updateManufacturerRequest(String requestId, Map<String, dynamic> updates) async {
    try {
      await _firestore
          .collection('manufacturer_requests')
          .doc(requestId)
          .update(updates);
    } catch (e) {
      throw 'Failed to update request: ${e.toString()}';
    }
  }

  /// Delete/Cancel manufacturer request (only pending)
  Future<void> cancelManufacturerRequest(String requestId) async {
    try {
      await _firestore
          .collection('manufacturer_requests')
          .doc(requestId)
          .delete();
    } catch (e) {
      throw 'Failed to cancel request: ${e.toString()}';
    }
  }

  // ==================== SALES OPERATIONS ====================

  /// Get sales history for vendor
  Future<List<Map<String, dynamic>>> getSalesHistory(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('sales_history')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      // Sort locally to avoid requiring composite index
      final sales = snapshot.docs.map((doc) => doc.data()).toList();
      sales.sort((a, b) {
        final dateA = (a['saleDate'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final dateB = (b['saleDate'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return dateB.compareTo(dateA); // descending
      });
      return sales;
    } catch (e) {
      throw 'Failed to fetch sales history: ${e.toString()}';
    }
  }

  /// Add sales record
  Future<void> addSaleRecord(Map<String, dynamic> sale) async {
    try {
      await _firestore
          .collection('sales_history')
          .doc(sale['saleId'])
          .set(sale);
    } catch (e) {
      throw 'Failed to add sale record: ${e.toString()}';
    }
  }

  // ==================== VENDOR PROFILE OPERATIONS ====================

  /// Get vendor profile
  Future<Map<String, dynamic>?> getVendorProfile(String vendorId) async {
    try {
      final doc = await _firestore
          .collection('local_vendors')
          .doc(vendorId)
          .get();

      return doc.exists ? doc.data() : null;
    } catch (e) {
      throw 'Failed to fetch vendor profile: ${e.toString()}';
    }
  }

  /// Update or create vendor profile
  Future<void> updateVendorProfile(String vendorId, Map<String, dynamic> data) async {
    try {
      await _firestore
          .collection('local_vendors')
          .doc(vendorId)
          .set(data, SetOptions(merge: true));
    } catch (e) {
      throw 'Failed to update vendor profile: ${e.toString()}';
    }
  }

  /// Get all manufacturers
  Future<List<Map<String, dynamic>>> getAllManufacturers() async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: 'manufacturer')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw 'Failed to fetch manufacturers: ${e.toString()}';
    }
  }

  // ==================== MANUFACTURER PRODUCT OPERATIONS ====================

  /// Get products by manufacturer
  Future<List<ProductModel>> getProductsByManufacturer(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .where('ownerId', isEqualTo: manufacturerId)
          .where('addedBy', isEqualTo: 'manufacturer')
          .get();
      
      final products = snapshot.docs
          .map((doc) => ProductModel.fromJson(doc.data()))
          .toList();
      
      // Sort by createdAt descending
      products.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      
      return products;
    } catch (e) {
      throw 'Failed to get manufacturer products: ${e.toString()}';
    }
  }

  /// Add manufacturer product with secure QR data
  Future<void> addManufacturerProduct(Map<String, dynamic> product) async {
    try {
      await _firestore
          .collection('manufacturer_products')
          .doc(product['productId'])
          .set(product);
    } catch (e) {
      throw 'Failed to add manufacturer product: ${e.toString()}';
    }
  }

  /// Get manufacturer products
  Future<List<Map<String, dynamic>>> getManufacturerProducts(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('manufacturer_products')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw 'Failed to fetch manufacturer products: ${e.toString()}';
    }
  }

  /// Update manufacturer product
  Future<void> updateManufacturerProduct(String productId, Map<String, dynamic> data) async {
    try {
      await _firestore
          .collection('manufacturer_products')
          .doc(productId)
          .update(data);
    } catch (e) {
      throw 'Failed to update manufacturer product: ${e.toString()}';
    }
  }

  // ==================== SECURE QR CODE OPERATIONS ====================

  /// Add secure QR code (hashed)
  Future<void> addSecureQRCode(Map<String, dynamic> qrCode) async {
    try {
      await _firestore
          .collection('secure_qr_codes')
          .doc(qrCode['qrId'])
          .set(qrCode);
    } catch (e) {
      throw 'Failed to add secure QR code: ${e.toString()}';
    }
  }

  /// Get QR codes for product
  Future<List<Map<String, dynamic>>> getQRCodesForProduct(String productId) async {
    try {
      final snapshot = await _firestore
          .collection('secure_qr_codes')
          .where('productId', isEqualTo: productId)
          .get();

      // Sort locally
      final qrCodes = snapshot.docs.map((doc) => doc.data()).toList();
      qrCodes.sort((a, b) {
        final aTime = (a['generatedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final bTime = (b['generatedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });

      return qrCodes;
    } catch (e) {
      throw 'Failed to fetch QR codes: ${e.toString()}';
    }
  }

  /// Get latest secure QR code for a product
  Future<Map<String, dynamic>?> getSecureQRCodeByProductId(String productId) async {
    try {
      final qrCodes = await getQRCodesForProduct(productId);
      return qrCodes.isNotEmpty ? qrCodes.first : null;
    } catch (e) {
      throw 'Failed to fetch QR code: ${e.toString()}';
    }
  }

  /// Verify QR code by hash
  Future<Map<String, dynamic>?> verifyQRCodeByHash(String qrDataHash) async {
    try {
      final snapshot = await _firestore
          .collection('secure_qr_codes')
          .where('qrDataHash', isEqualTo: qrDataHash)
          .limit(1)
          .get();

      return snapshot.docs.isNotEmpty ? snapshot.docs.first.data() : null;
    } catch (e) {
      throw 'Failed to verify QR code: ${e.toString()}';
    }
  }

  /// Get QR code count for manufacturer (limit: 10 per manufacturer)
  Future<int> getManufacturerQRCodeCount(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('secure_qr_codes')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .count()
          .get();

      return snapshot.count ?? 0;
    } catch (e) {
      throw 'Failed to get QR code count: ${e.toString()}';
    }
  }

  /// Get secure QR code by QR ID (document ID)
  Future<Map<String, dynamic>?> getSecureQRCodeById(String qrId) async {
    try {
      final doc = await _firestore
          .collection('secure_qr_codes')
          .doc(qrId)
          .get();

      return doc.exists ? doc.data() : null;
    } catch (e) {
      throw 'Failed to fetch QR code by ID: ${e.toString()}';
    }
  }

  /// Save scanned QR code to user/vendor/manufacturer portal history
  Future<void> saveScanHistory(Map<String, dynamic> scanData) async {
    try {
      await _firestore
          .collection('scan_history')
          .doc()
          .set(scanData);
    } catch (e) {
      throw 'Failed to save scan history: ${e.toString()}';
    }
  }

  /// Get scan history for a user
  Future<List<Map<String, dynamic>>> getScanHistory(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('scan_history')
          .where('userId', isEqualTo: userId)
          .orderBy('scannedAt', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw 'Failed to fetch scan history: ${e.toString()}';
    }
  }

  /// Get QR codes saved by manufacturer (secure_qr_codes collection)
  Future<List<Map<String, dynamic>>> getManufacturerSavedQRs(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('secure_qr_codes')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      // Sort locally instead of using orderBy to avoid index requirement
      final qrs = snapshot.docs.map((doc) => doc.data()).toList();
      
      // Sort by generatedAt descending
      qrs.sort((a, b) {
        final timeA = (a['generatedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final timeB = (b['generatedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return timeB.compareTo(timeA); // descending
      });
      
      return qrs;
    } catch (e) {
      throw 'Failed to fetch manufacturer QRs: ${e.toString()}';
    }
  }

  /// Get QR codes saved by vendor
  Future<List<Map<String, dynamic>>> getVendorSavedQRs(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('scan_history')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      // Sort locally instead of using orderBy to avoid index requirement
      final qrs = snapshot.docs.map((doc) => doc.data()).toList();
      
      // Sort by scannedAt descending
      qrs.sort((a, b) {
        final timeA = (a['scannedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final timeB = (b['scannedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return timeB.compareTo(timeA); // descending
      });
      
      return qrs;
    } catch (e) {
      throw 'Failed to fetch vendor QRs: ${e.toString()}';
    }
  }

  // ==================== VENDOR REQUEST RESPONSE OPERATIONS ====================

  /// Get pending vendor requests for manufacturer
  Future<List<Map<String, dynamic>>> getPendingVendorRequests(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('manufacturer_requests')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      // Filter by status locally to avoid composite index requirement
      final pendingDocs = snapshot.docs.where((doc) {
        final data = doc.data();
        return data['status'] == 'pending';
      });

      // Sort by requestDate on client side
      final requests = pendingDocs.map((doc) => doc.data()).toList();
      requests.sort((a, b) {
        final dateA = (a['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();
        final dateB = (b['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      return requests;
    } catch (e) {
      throw 'Failed to fetch pending requests: ${e.toString()}';
    }
  }

  /// Stream of pending vendor requests (for real-time updates)
  Stream<List<Map<String, dynamic>>> getPendingVendorRequestsStream(String manufacturerId) {
    return _firestore
        .collection('manufacturer_requests')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .snapshots()
        .map((snapshot) {
          // Filter pendings locally to avoid composite index
          final pendingDocs = snapshot.docs.where((doc) {
            final data = doc.data();
            return data['status'] == 'pending';
          });
          final requests = pendingDocs.map((doc) => doc.data()).toList();
          // Sort by requestDate descending
          requests.sort((a, b) {
            final dateA = (a['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();
            final dateB = (b['requestDate'] as Timestamp?)?.toDate() ?? DateTime.now();
            return dateB.compareTo(dateA);
          });
          return requests;
        });
  }

  /// Add vendor request response
  Future<void> addVendorRequestResponse(Map<String, dynamic> response) async {
    try {
      await _firestore
          .collection('vendor_request_responses')
          .doc(response['responseId'])
          .set(response);
    } catch (e) {
      throw 'Failed to add vendor request response: ${e.toString()}';
    }
  }

  /// Get vendor request responses for manufacturer
  Future<List<Map<String, dynamic>>> getVendorRequestResponses(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('vendor_request_responses')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      // Sort locally to avoid composite index requirement
      final responses = snapshot.docs.map((doc) => doc.data()).toList();
      responses.sort((a, b) {
        final dateA = (a['respondedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final dateB = (b['respondedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return dateB.compareTo(dateA); // descending
      });
      return responses;
    } catch (e) {
      throw 'Failed to fetch vendor request responses: ${e.toString()}';
    }
  }

  /// Create distributor assignment for approved request
  Future<void> createDistributorAssignment(Map<String, dynamic> assignment) async {
    try {
      await _firestore
          .collection('distributor_assignments')
          .doc(assignment['assignmentId'])
          .set(assignment);
    } catch (e) {
      throw 'Failed to create distributor assignment: ${e.toString()}';
    }
  }

  /// Get distributor assignments - real-time stream
  Stream<QuerySnapshot> getDistributorAssignmentsStream(String distributorId) {
    return _firestore
        .collection('distributor_assignments')
        .where('distributorId', isEqualTo: distributorId)
        .snapshots();
  }

  /// Get distributor assignments (future-based)
  Future<List<Map<String, dynamic>>> getDistributorAssignments(String distributorId) async {
    try {
      final snapshot = await _firestore
          .collection('distributor_assignments')
          .where('distributorId', isEqualTo: distributorId)
          .get();

      // Sort locally instead of using orderBy
      final assignments = snapshot.docs.map((doc) => doc.data()).toList();
      
      // Sort by assignedAt descending
      assignments.sort((a, b) {
        final aTime = (a['assignedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final bTime = (b['assignedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      
      return assignments;
    } catch (e) {
      throw 'Failed to fetch distributor assignments: ${e.toString()}';
    }
  }

  /// Get distributor assignment by request ID
  Future<Map<String, dynamic>?> getDistributorAssignmentByRequestId(String requestId) async {
    try {
      final snapshot = await _firestore
          .collection('distributor_assignments')
          .where('requestId', isEqualTo: requestId)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      return snapshot.docs.first.data();
    } catch (e) {
      throw 'Failed to fetch distributor assignment by request ID: ${e.toString()}';
    }
  }

  // ==================== MANUFACTURER ORDER OPERATIONS ====================

  /// Add manufacturer order
  Future<void> addManufacturerOrder(Map<String, dynamic> order) async {
    try {
      await _firestore
          .collection('manufacturer_orders')
          .doc(order['orderId'])
          .set(order);
    } catch (e) {
      throw 'Failed to add manufacturer order: ${e.toString()}';
    }
  }

  /// Get manufacturer orders
  Future<List<Map<String, dynamic>>> getManufacturerOrders(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('manufacturer_orders')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      // Sort locally to avoid composite index requirement
      final orders = snapshot.docs.map((doc) => doc.data()).toList();
      orders.sort((a, b) {
        final dateA = (a['createdAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final dateB = (b['createdAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return dateB.compareTo(dateA); // descending
      });
      return orders;
    } catch (e) {
      throw 'Failed to fetch manufacturer orders: ${e.toString()}';
    }
  }

  /// Update manufacturer order status
  Future<void> updateManufacturerOrderStatus(String orderId, String status) async {
    try {
      await _firestore
          .collection('manufacturer_orders')
          .doc(orderId)
          .update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw 'Failed to update order status: ${e.toString()}';
    }
  }

  /// Update manufacturer request status
  Future<void> updateManufacturerRequestStatus(String requestId, String status) async {
    try {
      await _firestore
          .collection('manufacturer_requests')
          .doc(requestId)
          .update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw 'Failed to update request status: ${e.toString()}';
    }
  }

  /// Get manufacturer statistics
  Future<Map<String, dynamic>> getManufacturerStats(String manufacturerId) async {
    try {
      // Validate manufacturerId
      if (manufacturerId.isEmpty) {
        return {
          'totalProducts': 0,
          'totalOrders': 0,
          'totalQRCodes': 0,
        };
      }

      final productsSnapshot = await _firestore
          .collection('manufacturer_products')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      final ordersSnapshot = await _firestore
          .collection('manufacturer_orders')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      final qrSnapshot = await _firestore
          .collection('secure_qr_codes')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .get();

      return {
        'totalProducts': productsSnapshot.docs.length,
        'totalOrders': ordersSnapshot.docs.length,
        'totalQRCodes': qrSnapshot.docs.length,
      };
    } catch (e) {
      // Return empty stats instead of throwing
      return {
        'totalProducts': 0,
        'totalOrders': 0,
        'totalQRCodes': 0,
      };
    }
  }

  /// Get manufacturer profile
  Future<Map<String, dynamic>?> getManufacturerProfile(String manufacturerId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(manufacturerId)
          .get();

      return doc.exists ? doc.data() : null;
    } catch (e) {
      throw 'Failed to fetch manufacturer profile: ${e.toString()}';
    }
  }

  /// Update or create manufacturer profile
  Future<void> updateManufacturerProfile(String manufacturerId, Map<String, dynamic> data) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(manufacturerId)
          .set(data, SetOptions(merge: true));
    } catch (e) {
      throw 'Failed to update manufacturer profile: ${e.toString()}';
    }
  }

  // ==================== ADMIN OPERATIONS ====================

  /// Add QR limit request
  Future<void> addQRLimitRequest(Map<String, dynamic> request) async {
    try {
      await _firestore
          .collection('admin_requests')
          .doc(request['requestId'])
          .set(request);
    } catch (e) {
      throw 'Failed to add QR limit request: ${e.toString()}';
    }
  }

  /// Get pending QR limit requests
  Stream<QuerySnapshot> getPendingQRLimitRequests() {
    return _firestore
        .collection('admin_requests')
        .where('status', isEqualTo: 'pending')
        .orderBy('requestedAt', descending: true)
        .snapshots();
  }

  /// Approve QR limit request
  Future<void> approveQRLimitRequest(String requestId, String adminId, String notes) async {
    try {
      await _firestore
          .collection('admin_requests')
          .doc(requestId)
          .update({
        'status': 'approved',
        'approvedBy': adminId,
        'adminNotes': notes,
        'respondedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Failed to approve request: ${e.toString()}';
    }
  }

  /// Reject QR limit request
  Future<void> rejectQRLimitRequest(String requestId, String adminId, String notes) async {
    try {
      await _firestore
          .collection('admin_requests')
          .doc(requestId)
          .update({
        'status': 'rejected',
        'approvedBy': adminId,
        'adminNotes': notes,
        'respondedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Failed to reject request: ${e.toString()}';
    }
  }

  /// Get all manufacturers for admin (stream version)
  Stream<QuerySnapshot> getAllManufacturersStream() {
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: 'manufacturer')
        .snapshots();
  }

  /// Get all vendors for admin (stream version)
  Stream<QuerySnapshot> getAllVendorsStream() {
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: 'local_vendor')
        .snapshots();
  }

  /// Get all distributors
  Future<List<Map<String, dynamic>>> getAllDistributors() async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: 'distributor')
          .get();

      final result = snapshot.docs.map((doc) {
        final data = doc.data();
        data['uid'] = doc.id; // Add the document ID as uid
        print('DEBUG getAllDistributors: Doc ID=${doc.id}, UID field=${data['uid']}, email=${data['email']}');
        return data;
      }).toList();
      
      print('DEBUG: Total distributors fetched: ${result.length}');
      return result;
    } catch (e) {
      throw 'Failed to fetch distributors: ${e.toString()}';
    }
  }

  /// Get all distributors (stream version)
  Stream<QuerySnapshot> getAllDistributorsStream() {
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: 'distributor')
        .snapshots();
  }

  /// Suspend manufacturer (writes to users collection where manufacturers are stored)
  Future<void> suspendManufacturer(String manufacturerId) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(manufacturerId)
          .update({'isActive': false, 'suspendedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw 'Failed to suspend manufacturer: ${e.toString()}';
    }
  }

  /// Activate manufacturer
  Future<void> activateManufacturer(String manufacturerId) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(manufacturerId)
          .update({'isActive': true, 'activatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw 'Failed to activate manufacturer: ${e.toString()}';
    }
  }

  /// Suspend vendor (writes to users collection where vendors are stored)
  Future<void> suspendVendor(String vendorId) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(vendorId)
          .update({'isActive': false, 'suspendedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw 'Failed to suspend vendor: ${e.toString()}';
    }
  }

  /// Activate vendor
  Future<void> activateVendor(String vendorId) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(vendorId)
          .update({'isActive': true, 'activatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      throw 'Failed to activate vendor: ${e.toString()}';
    }
  }

  /// Get platform analytics
  Future<Map<String, dynamic>> getPlatformAnalytics() async {
    try {
      final manufacturersCount = await _firestore
          .collection('manufacturers')
          .count()
          .get();

      final vendorsCount = await _firestore
          .collection('vendors')
          .count()
          .get();

      final productsCount = await _firestore
          .collection('manufacturer_products')
          .count()
          .get();

      final ordersCount = await _firestore
          .collection('manufacturer_orders')
          .count()
          .get();

      final qrCodesCount = await _firestore
          .collection('secure_qr_codes')
          .count()
          .get();

      return {
        'totalManufacturers': manufacturersCount.count,
        'totalVendors': vendorsCount.count,
        'totalProducts': productsCount.count,
        'totalOrders': ordersCount.count,
        'totalQRCodes': qrCodesCount.count,
        'lastUpdated': DateTime.now(),
      };
    } catch (e) {
      throw 'Failed to get platform analytics: ${e.toString()}';
    }
  }

  /// Add audit log
  Future<void> addAuditLog(Map<String, dynamic> log) async {
    try {
      await _firestore
          .collection('audit_logs')
          .doc(log['logId'])
          .set(log);
    } catch (e) {
      throw 'Failed to add audit log: ${e.toString()}';
    }
  }

  /// Get audit logs
  Stream<QuerySnapshot> getAuditLogs() {
    return _firestore
        .collection('audit_logs')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots();
  }

  /// Get admin settings
  Future<Map<String, dynamic>?> getAdminSettings() async {
    try {
      final doc = await _firestore
          .collection('admin_settings')
          .doc('default')
          .get();

      return doc.exists ? doc.data() : null;
    } catch (e) {
      throw 'Failed to fetch admin settings: ${e.toString()}';
    }
  }

  /// Update admin settings
  Future<void> updateAdminSettings(Map<String, dynamic> settings) async {
    try {
      await _firestore
          .collection('admin_settings')
          .doc('default')
          .set(settings, SetOptions(merge: true));
    } catch (e) {
      throw 'Failed to update admin settings: ${e.toString()}';
    }
  }

  // ==================== CUSTOMER ORDER OPERATIONS ====================

  /// Add customer order
  Future<void> addCustomerOrder(Map<String, dynamic> order) async {
    try {
      await _firestore
          .collection('customer_orders')
          .doc(order['orderId'])
          .set(order);
    } catch (e) {
      throw 'Failed to add customer order: ${e.toString()}';
    }
  }

  /// Get real-time customer orders
  Stream<QuerySnapshot> getCustomerOrdersStream(String customerId) {
    return _firestore
        .collection('customer_orders')
        .where('customerId', isEqualTo: customerId)
        .orderBy('orderDate', descending: true)
        .snapshots();
  }

  /// Get vendor orders (orders for a vendor from customers)
  Stream<QuerySnapshot> getVendorOrdersStream(String vendorId) {
    return _firestore
        .collection('customer_orders')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('orderDate', descending: true)
        .snapshots();
  }

  /// Update customer order status
  Future<void> updateCustomerOrderStatus(String orderId, String status) async {
    try {
      await _firestore
          .collection('customer_orders')
          .doc(orderId)
          .update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update order status: ${e.toString()}';
    }
  }

  /// Mark customer order as delivered
  Future<void> markCustomerOrderDelivered(String orderId) async {
    try {
      await _firestore
          .collection('customer_orders')
          .doc(orderId)
          .update({
            'status': 'delivered',
            'deliveredDate': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to mark order as delivered: ${e.toString()}';
    }
  }

  // ==================== DISTRIBUTOR ORDER OPERATIONS ====================

  /// Add distributor order
  Future<void> addDistributorOrder(Map<String, dynamic> order) async {
    try {
      await _firestore
          .collection('distributor_orders')
          .doc(order['orderId'])
          .set(order);
    } catch (e) {
      throw 'Failed to add distributor order: ${e.toString()}';
    }
  }

  /// Get distributor orders
  Stream<QuerySnapshot> getDistributorOrdersStream(String distributorId) {
    return _firestore
        .collection('distributor_orders')
        .where('distributorId', isEqualTo: distributorId)
        .orderBy('orderDate', descending: true)
        .snapshots();
  }

  /// Get manufacturer distributor orders
  Stream<QuerySnapshot> getManufacturerDistributorOrdersStream(String manufacturerId) {
    return _firestore
        .collection('distributor_orders')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .orderBy('orderDate', descending: true)
        .snapshots();
  }

  /// Update distributor order status
  Future<void> updateDistributorOrderStatus(String orderId, String status) async {
    try {
      await _firestore
          .collection('distributor_orders')
          .doc(orderId)
          .update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update distributor order status: ${e.toString()}';
    }
  }

  // ==================== ORDER TRACKING OPERATIONS ====================

  /// Add order tracking
  Future<void> addOrderTracking(Map<String, dynamic> tracking) async {
    try {
      await _firestore
          .collection('order_tracking')
          .add(tracking);
    } catch (e) {
      throw 'Failed to add order tracking: ${e.toString()}';
    }
  }

  /// Get order tracking history
  Stream<QuerySnapshot> getOrderTrackingStream(String orderId) {
    return _firestore
        .collection('order_tracking')
        .where('orderId', isEqualTo: orderId)
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // ==================== INVOICE OPERATIONS ====================

  /// Add invoice
  Future<void> addInvoice(Map<String, dynamic> invoice) async {
    try {
      await _firestore
          .collection('invoices')
          .doc(invoice['invoiceId'])
          .set(invoice);
    } catch (e) {
      throw 'Failed to add invoice: ${e.toString()}';
    }
  }

  /// Get customer invoices
  Stream<QuerySnapshot> getCustomerInvoicesStream(String customerId) {
    return _firestore
        .collection('invoices')
        .where('customerId', isEqualTo: customerId)
        .orderBy('invoiceDate', descending: true)
        .snapshots();
  }

  /// Get vendor invoices
  Stream<QuerySnapshot> getVendorInvoicesStream(String vendorId) {
    return _firestore
        .collection('invoices')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('invoiceDate', descending: true)
        .snapshots();
  }

  /// Update invoice status
  Future<void> updateInvoiceStatus(String invoiceId, String status) async {
    try {
      await _firestore
          .collection('invoices')
          .doc(invoiceId)
          .update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update invoice status: ${e.toString()}';
    }
  }

  // ==================== DISTRIBUTOR ASSIGNMENT OPERATIONS ====================

  /// Add distributor assignment (Manufacturer assigns distributor to vendor order)
  Future<void> addDistributorAssignment(Map<String, dynamic> assignment) async {
    try {
      await _firestore
          .collection('distributor_assignments')
          .doc(assignment['assignmentId'])
          .set(assignment);
    } catch (e) {
      throw 'Failed to add distributor assignment: ${e.toString()}';
    }
  }

  /// Get manufacturer assignments (real-time)
  Stream<QuerySnapshot> getManufacturerAssignmentsStream(String manufacturerId) {
    return _firestore
        .collection('distributor_assignments')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .orderBy('assignedDate', descending: true)
        .snapshots();
  }

  /// Get vendor assignments (to see which distributor is assigned)
  Stream<QuerySnapshot> getVendorAssignmentsStream(String vendorId) {
    return _firestore
        .collection('distributor_assignments')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('assignedDate', descending: true)
        .snapshots();
  }

  /// Update assignment status
  Future<void> updateAssignmentStatus(String assignmentId, String status) async {
    try {
      await _firestore
          .collection('distributor_assignments')
          .doc(assignmentId)
          .update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update assignment status: ${e.toString()}';
    }
  }

  // ==================== DISTRIBUTOR DELIVERY OPERATIONS ====================

  /// Add distributor delivery order
  Future<void> addDistributorDeliveryOrder(Map<String, dynamic> deliveryOrder) async {
    try {
      await _firestore
          .collection('distributor_delivery_orders')
          .doc(deliveryOrder['deliveryOrderId'])
          .set(deliveryOrder);
    } catch (e) {
      throw 'Failed to add delivery order: ${e.toString()}';
    }
  }

  /// Get deliveries for distributor (real-time tracking)
  Stream<QuerySnapshot> getDistributorDeliveriesStream(String distributorId) {
    return _firestore
        .collection('distributor_delivery_orders')
        .where('distributorId', isEqualTo: distributorId)
        .orderBy('createdDate', descending: true)
        .snapshots();
  }

  /// Get deliveries for vendor (to track distributor delivery status)
  Stream<QuerySnapshot> getVendorDeliveriesStream(String vendorId) {
    return _firestore
        .collection('distributor_delivery_orders')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('createdDate', descending: true)
        .snapshots();
  }

  /// Update delivery order status
  Future<void> updateDeliveryStatus(String deliveryOrderId, String status) async {
    try {
      await _firestore
          .collection('distributor_delivery_orders')
          .doc(deliveryOrderId)
          .update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update delivery status: ${e.toString()}';
    }
  }

  /// Update delivery location (GPS tracking)
  Future<void> updateDeliveryLocation(String deliveryOrderId, double latitude, double longitude) async {
    try {
      await _firestore
          .collection('distributor_delivery_orders')
          .doc(deliveryOrderId)
          .update({
            'latitude': latitude,
            'longitude': longitude,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update delivery location: ${e.toString()}';
    }
  }

  /// Mark delivery as picked up
  Future<void> markDeliveryPickedUp(String deliveryOrderId) async {
    try {
      await _firestore
          .collection('distributor_delivery_orders')
          .doc(deliveryOrderId)
          .update({
            'status': 'picked_up',
            'pickedUpDate': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to mark delivery as picked up: ${e.toString()}';
    }
  }

  /// Mark delivery as delivered
  Future<void> markDeliveryDelivered(String deliveryOrderId) async {
    try {
      await _firestore
          .collection('distributor_delivery_orders')
          .doc(deliveryOrderId)
          .update({
            'status': 'delivered',
            'deliveredDate': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to mark delivery as delivered: ${e.toString()}';
    }
  }

  // ============== PAYMENT OPERATIONS ==============

  /// Add payment record
  Future<void> addPayment(Map<String, dynamic> payment) async {
    try {
      await _firestore
          .collection('payments')
          .doc(payment['paymentId'])
          .set({
            ...payment,
            'createdAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to add payment: ${e.toString()}';
    }
  }

  /// Update payment status
  Future<void> updatePaymentStatus(String paymentId, String status) async {
    try {
      await _firestore
          .collection('payments')
          .doc(paymentId)
          .update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update payment status: ${e.toString()}';
    }
  }

  /// Update payment transaction ID
  Future<void> updatePaymentTransaction(String paymentId, String transactionId) async {
    try {
      await _firestore
          .collection('payments')
          .doc(paymentId)
          .update({
            'transactionId': transactionId,
            'updatedAt': DateTime.now().toIso8601String(),
          });
    } catch (e) {
      throw 'Failed to update payment transaction: ${e.toString()}';
    }
  }

  // ==================== QR CODE LIMIT MANAGEMENT ====================

  /// Get QR code generation limit for a user (default: 10)
  Future<int> getQRLimitForUser(String userId) async {
    try {
      final doc = await _firestore
          .collection('qr_limits')
          .doc(userId)
          .get();

      if (doc.exists) {
        return doc.data()?['limit'] ?? 10;
      }
      
      // Create default limit of 10 if not exists
      await _firestore
          .collection('qr_limits')
          .doc(userId)
          .set({
            'userId': userId,
            'limit': 10,
            'createdAt': DateTime.now(),
            'updatedAt': DateTime.now(),
          });
      
      return 10;
    } catch (e) {
      throw 'Failed to get QR limit: ${e.toString()}';
    }
  }

  /// Set QR code generation limit for a user (admin only)
  Future<void> setQRLimitForUser(String userId, int newLimit) async {
    try {
      await _firestore
          .collection('qr_limits')
          .doc(userId)
          .set({
            'userId': userId,
            'limit': newLimit,
            'updatedAt': DateTime.now(),
          }, SetOptions(merge: true));
    } catch (e) {
      throw 'Failed to set QR limit: ${e.toString()}';
    }
  }

  /// Get QR code count for local vendor (limit: defined in qr_limits)
  Future<int> getVendorQRCodeCount(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('qr_codes')
          .where('vendorId', isEqualTo: vendorId)
          .count()
          .get();

      return snapshot.count ?? 0;
    } catch (e) {
      throw 'Failed to get vendor QR code count: ${e.toString()}';
    }
  }

  /// Check if user can generate more QR codes
  Future<bool> canGenerateMoreQRCode(String userId, String role) async {
    try {
      final limit = await getQRLimitForUser(userId);
      
      int currentCount;
      if (role == 'manufacturer') {
        currentCount = await getManufacturerQRCodeCount(userId);
      } else if (role == 'local_vendor') {
        currentCount = await getVendorQRCodeCount(userId);
      } else {
        return false; // Only manufacturers and vendors can generate QR codes
      }

      return currentCount < limit;
    } catch (e) {
      throw 'Failed to check QR limit: ${e.toString()}';
    }
  }

  /// Get remaining QR code count for user
  Future<int> getRemainingQRCodeCount(String userId, String role) async {
    try {
      final limit = await getQRLimitForUser(userId);
      
      int currentCount;
      if (role == 'manufacturer') {
        currentCount = await getManufacturerQRCodeCount(userId);
      } else if (role == 'local_vendor') {
        currentCount = await getVendorQRCodeCount(userId);
      } else {
        return 0;
      }

      return (limit - currentCount).clamp(0, double.infinity).toInt();
    } catch (e) {
      throw 'Failed to get remaining QR count: ${e.toString()}';
    }
  }

  /// Get all local vendors with their details
  Future<List<Map<String, dynamic>>> getLocalVendors() async {
    try {
      final snapshot = await _firestore
          .collection('local_vendors')
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw 'Failed to fetch local vendors: ${e.toString()}';
    }
  }

  /// Get latest sensor data for a vendor
  Future<Map<String, dynamic>?> getSensorDataForVendor(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('sensor_data')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }
      
      // Sort locally by timestamp descending and get the latest
      final sorted = snapshot.docs.toList()..sort((a, b) {
        final timeA = (a.data()['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final timeB = (b.data()['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return timeB.compareTo(timeA); // descending
      });
      
      return sorted.first.data();
    } catch (e) {
      throw 'Failed to fetch sensor data for vendor: ${e.toString()}';
    }
  }

  // ==================== PURITY TEST OPERATIONS ====================

  /// Add purity test result
  Future<void> addPurityTest(Map<String, dynamic> test) async {
    try {
      await _firestore
          .collection('purity_tests')
          .doc(test['testId'] as String)
          .set(test);
    } catch (e) {
      throw 'Failed to add purity test: ${e.toString()}';
    }
  }

  /// Get purity tests for product
  Future<List<Map<String, dynamic>>> getPurityTestsForProduct(String productId) async {
    try {
      final snapshot = await _firestore
          .collection('purity_tests')
          .where('productId', isEqualTo: productId)
          .get();

      final tests = snapshot.docs.map((doc) => doc.data()).toList();
      // Sort by timestamp descending
      tests.sort((a, b) {
        final timeA = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final timeB = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return timeB.compareTo(timeA);
      });

      return tests;
    } catch (e) {
      throw 'Failed to fetch purity tests: ${e.toString()}';
    }
  }

  /// Get purity tests for vendor
  Future<List<Map<String, dynamic>>> getPurityTestsForVendor(String vendorId) async {
    try {
      final snapshot = await _firestore
          .collection('purity_tests')
          .where('vendorId', isEqualTo: vendorId)
          .get();

      final tests = snapshot.docs.map((doc) => doc.data()).toList();
      // Sort by timestamp descending
      tests.sort((a, b) {
        final timeA = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final timeB = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return timeB.compareTo(timeA);
      });

      return tests;
    } catch (e) {
      throw 'Failed to fetch purity tests for vendor: ${e.toString()}';
    }
  }

  /// Get all vendors based on unique vendorIds from products
  /// This ensures we get vendors with their correct Firebase Auth UIDs
  Future<List<Map<String, dynamic>>> getVendorsFromProducts() async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.productsCollection)
          .get();

      // Get unique vendor IDs (using ownerId which is the vendor's Auth UID)
      final vendorMap = <String, Map<String, dynamic>>{};
      
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final vendorId = data['ownerId'] ?? ''; // Use ownerId as vendorId
        
        if (vendorId.isNotEmpty && !vendorMap.containsKey(vendorId)) {
          vendorMap[vendorId] = {
            'vendorId': vendorId,
            'name': '${data['productName'] ?? 'Local'} Vendor',
            'location': 'Local Area',
            'rating': 4.5,
          };
        }
      }

      return vendorMap.values.toList();
    } catch (e) {
      throw 'Failed to fetch vendors from products: ${e.toString()}';
    }
  }

  // ==================== VENDOR ORDER REQUEST OPERATIONS ====================

  /// Create vendor order request with OTP approval
  Future<void> createVendorOrderRequest(Map<String, dynamic> request) async {
    try {
      await _firestore
          .collection('vendor_order_requests')
          .doc(request['requestId'])
          .set(request);
    } catch (e) {
      throw 'Failed to create vendor order request: ${e.toString()}';
    }
  }

  /// Get vendor order requests for manufacturer
  Stream<QuerySnapshot> getManufacturerOrderRequestsStream(String manufacturerId) {
    return _firestore
        .collection('vendor_order_requests')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .orderBy('requestDate', descending: true)
        .snapshots();
  }

  /// Get vendor order requests for vendor
  Stream<QuerySnapshot> getVendorOrderRequestsStream(String vendorId) {
    return _firestore
        .collection('vendor_order_requests')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('requestDate', descending: true)
        .snapshots();
  }

  /// Get vendor order requests for distributor
  Stream<QuerySnapshot> getDistributorOrderRequestsStream(String distributorId) {
    return _firestore
        .collection('vendor_order_requests')
        .where('distributorId', isEqualTo: distributorId)
        .orderBy('requestDate', descending: true)
        .snapshots();
  }

  /// Approve order request (manufacturer generates OTP)
  Future<void> approveOrderRequestWithOTP(
    String requestId, 
    String otp,
    String manufacturerId,
  ) async {
    try {
      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update({
            'approvalOTP': otp,
            'otpGeneratedTime': Timestamp.now(),
            'manufacturerStatus': 'otp_sent',
            'status': 'pending',  // Still pending vendor OTP approval
          });
    } catch (e) {
      throw 'Failed to approve order with OTP: ${e.toString()}';
    }
  }

  /// Verify OTP and approve order (local vendor confirms)
  Future<void> verifyOTPAndApproveOrder(
    String requestId,
    String otp,
  ) async {
    try {
      final doc = await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .get();

      if (!doc.exists) {
        throw 'Order request not found';
      }

      final data = doc.data() as Map<String, dynamic>;
      final storedOTP = data['approvalOTP'] as String?;

      if (storedOTP != otp) {
        throw 'Invalid OTP';
      }

      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update({
            'isOTPApproved': true,
            'approvalDate': Timestamp.now(),
            'status': 'approved',
          });
    } catch (e) {
      throw 'Failed to verify OTP: ${e.toString()}';
    }
  }

  /// Update order status (for status tracking through chain)
  Future<void> updateOrderStatus(
    String requestId,
    String newStatus,
    String updatedBy, // 'manufacturer', 'distributor', 'vendor'
  ) async {
    try {
      final updateMap = <String, dynamic>{
        'status': newStatus,
      };

      if (updatedBy == 'manufacturer') {
        updateMap['manufacturerStatus'] = newStatus;
        updateMap['manufacturerCompletedDate'] = Timestamp.now();
      } else if (updatedBy == 'distributor') {
        updateMap['distributorStatus'] = newStatus;
        updateMap['distributorCompletedDate'] = Timestamp.now();
      }

      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update(updateMap);
    } catch (e) {
      throw 'Failed to update order status: ${e.toString()}';
    }
  }

  /// Verify QR code and mark order as complete
  Future<void> verifyQRAndCompleteOrder(
    String requestId,
    String productQRId,
    String verificationNotes,
  ) async {
    try {
      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update({
            'qrVerified': true,
            'qrVerificationDate': Timestamp.now(),
            'qrVerificationNotes': verificationNotes,
            'status': 'completed',
            'deliveredDate': Timestamp.now(),
          });
    } catch (e) {
      throw 'Failed to verify QR and complete order: ${e.toString()}';
    }
  }

  /// Get manufacturer approved requests (vendor_request_responses with approved status)
  Future<List<Map<String, dynamic>>> getManufacturerApprovedRequests(String manufacturerId) async {
    try {
      final snapshot = await _firestore
          .collection('vendor_request_responses')
          .where('manufacturerId', isEqualTo: manufacturerId)
          .where('status', isEqualTo: 'approved')
          .get();

      final responses = snapshot.docs.map((doc) => {'responseId': doc.id, ...doc.data()}).toList();
      
      // Sort by respondedAt descending
      responses.sort((a, b) {
        final aTime = (a['respondedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        final bTime = (b['respondedAt'] as Timestamp?)?.toDate() ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      
      return responses;
    } catch (e) {
      throw 'Failed to fetch manufacturer approved requests: ${e.toString()}';
    }
  }

  /// Stream for manufacturer approved requests with real-time updates
  Stream<QuerySnapshot> getManufacturerApprovedRequestsStream(String manufacturerId) {
    return _firestore
        .collection('vendor_request_responses')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .where('status', isEqualTo: 'approved')
        .snapshots();
  }

  /// Get single vendor order request
  Future<Map<String, dynamic>?> getVendorOrderRequest(String requestId) async {
    try {
      final doc = await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .get();

      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      throw 'Failed to fetch order request: ${e.toString()}';
    }
  }

  // ==================== DYNAMIC STATUS UPDATE OPERATIONS ====================

  /// Update order status at specific stage in supply chain
  /// Actor can be: 'manufacturer', 'distributor', 'vendor'
  /// Status can be: 'assigned', 'in_transit', 'dispatched', 'delivered', 'completed'
  Future<void> updateOrderStatusByActor(
    String requestId,
    String statusStage,
    String actor,
  ) async {
    try {
      final statusMap = <String, dynamic>{
        '${actor}_status': statusStage,
        '${actor}_status_date': Timestamp.now(),
      };

      // Update overall status based on actor and stage
      if (actor == 'manufacturer') {
        statusMap['status'] = 'processing';
      } else if (actor == 'distributor') {
        if (statusStage == 'in_transit') {
          statusMap['status'] = 'in_transit';
        } else if (statusStage == 'delivered') {
          statusMap['status'] = 'delivered';
        } else if (statusStage == 'dispatched') {
          statusMap['status'] = 'processing';
        }
      } else if (actor == 'vendor') {
        if (statusStage == 'received') {
          statusMap['status'] = 'delivered';
        } else if (statusStage == 'completed') {
          statusMap['status'] = 'completed';
        }
      }

      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update(statusMap);
    } catch (e) {
      throw 'Failed to update order status: ${e.toString()}';
    }
  }

  /// Get detailed status history for an order
  Future<Map<String, dynamic>?> getOrderStatusDetail(String requestId) async {
    try {
      final doc = await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .get();

      if (!doc.exists) return null;

      final data = doc.data() as Map<String, dynamic>;
      
      return {
        'manufacturerStatus': data['manufacturer_status'],
        'manufacturerStatusDate': data['manufacturer_status_date'],
        'distributorStatus': data['distributor_status'],
        'distributorStatusDate': data['distributor_status_date'],
        'vendorStatus': data['vendor_status'],
        'vendorStatusDate': data['vendor_status_date'],
        'overallStatus': data['status'],
      };
    } catch (e) {
      throw 'Failed to fetch order status detail: ${e.toString()}';
    }
  }

  /// Update manufacturer status during dispatch
  Future<void> updateManufacturerDispatchStatus(
    String requestId,
    String status, // 'assigned', 'dispatched', 'in_transit'
  ) async {
    try {
      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update({
            'manufacturer_status': status,
            'manufacturer_status_date': Timestamp.now(),
          });
    } catch (e) {
      throw 'Failed to update manufacturer dispatch status: ${e.toString()}';
    }
  }

  /// Update distributor status during delivery
  Future<void> updateDistributorDeliveryStatus(
    String requestId,
    String status, // 'assigned', 'in_transit', 'dispatched', 'delivered'
  ) async {
    try {
      final updateMap = <String, dynamic>{
        'distributor_status': status,
        'distributor_status_date': Timestamp.now(),
      };

      // Update overall status
      if (status == 'in_transit') {
        updateMap['status'] = 'in_transit';
      } else if (status == 'delivered') {
        updateMap['status'] = 'delivered';
      }

      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update(updateMap);
    } catch (e) {
      throw 'Failed to update distributor delivery status: ${e.toString()}';
    }
  }

  /// Update vendor receiving status
  Future<void> updateVendorReceivingStatus(
    String requestId,
    String status, // 'received', 'verified', 'completed'
  ) async {
    try {
      final updateMap = <String, dynamic>{
        'vendor_status': status,
        'vendor_status_date': Timestamp.now(),
      };

      // Update overall status
      if (status == 'received') {
        updateMap['status'] = 'delivered';
      } else if (status == 'completed') {
        updateMap['status'] = 'completed';
      }

      await _firestore
          .collection('vendor_order_requests')
          .doc(requestId)
          .update(updateMap);
    } catch (e) {
      throw 'Failed to update vendor receiving status: ${e.toString()}';
    }
  }
}

