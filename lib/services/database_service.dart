import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:io' show Platform;
import '../models/purity_test_model.dart';

/// SQLite Database Service for local purity test storage
/// Note: SQLite is not available on web platform
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  static Database? _database;
  static bool _isWebPlatform = false;

  factory DatabaseService() {
    return _instance;
  }

  DatabaseService._internal();

  /// Get database instance
  Future<Database> get database async {
    // Check if running on web
    if (_isWebPlatform || _isRunningOnWeb()) {
      _isWebPlatform = true;
      throw Exception('SQLite is not available on web platform. Use Firestore instead.');
    }
    
    if (_database != null) return _database!;
    _database = await _initializeDatabase();
    return _database!;
  }

  /// Check if running on web
  bool _isRunningOnWeb() {
    try {
      Platform.isAndroid; // This will throw on web
      return false;
    } catch (e) {
      return true;
    }
  }

  /// Initialize the database
  Future<Database> _initializeDatabase() async {
    try {
      String path = join(await getDatabasesPath(), 'dairy_purity.db');
      return await openDatabase(
        path,
        version: 1,
        onCreate: _onCreate,
      );
    } catch (e) {
      print('SQLite initialization failed (web platform): $e');
      throw Exception('Database not available on this platform');
    }
  }

  /// Create tables
  Future<void> _onCreate(Database db, int version) async {
    // Shopping cart table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cart (
        productId TEXT PRIMARY KEY,
        productName TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER NOT NULL,
        addedAt TEXT NOT NULL
      )
    ''');

    // Purity test results table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purity_tests (
        id TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        productName TEXT NOT NULL,
        productType TEXT NOT NULL,
        ph REAL NOT NULL,
        density REAL NOT NULL,
        fat REAL NOT NULL,
        protein REAL NOT NULL,
        totalSolids REAL NOT NULL,
        snf REAL NOT NULL,
        acidity REAL NOT NULL,
        purity REAL NOT NULL,
        status TEXT NOT NULL,
        notes TEXT,
        testDate TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    // QR codes table (sealed products)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS qr_codes (
        qrId TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        manufacturerId TEXT NOT NULL,
        manufacturerName TEXT NOT NULL,
        purityTestId TEXT NOT NULL,
        generatedAt TEXT NOT NULL,
        qrString TEXT NOT NULL,
        FOREIGN KEY (purityTestId) REFERENCES purity_tests (id)
      )
    ''');

    // Sensor readings table (for IoT toolkit data)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sensor_readings (
        id TEXT PRIMARY KEY,
        purityTestId TEXT NOT NULL,
        sensorType TEXT NOT NULL,
        value REAL NOT NULL,
        unit TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        FOREIGN KEY (purityTestId) REFERENCES purity_tests (id)
      )
    ''');

    // Vendor orders table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS vendor_orders (
        orderId TEXT PRIMARY KEY,
        vendorId TEXT NOT NULL,
        customerId TEXT NOT NULL,
        customerName TEXT NOT NULL,
        customerPhone TEXT NOT NULL,
        items TEXT NOT NULL,
        totalPrice REAL NOT NULL,
        status TEXT NOT NULL,
        deliveryAddress TEXT NOT NULL,
        orderDate TEXT NOT NULL,
        deliveryDate TEXT,
        notes TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    // Vendor inventory table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS vendor_inventory (
        inventoryId TEXT PRIMARY KEY,
        vendorId TEXT NOT NULL,
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        minStockLevel INTEGER NOT NULL,
        buyingPrice REAL NOT NULL,
        sellingPrice REAL NOT NULL,
        location TEXT,
        lastUpdated TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    // Manufacturer requests table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS manufacturer_requests (
        requestId TEXT PRIMARY KEY,
        vendorId TEXT NOT NULL,
        vendorName TEXT NOT NULL,
        manufacturerId TEXT NOT NULL,
        manufacturerName TEXT NOT NULL,
        items TEXT NOT NULL,
        status TEXT NOT NULL,
        requestDate TEXT NOT NULL,
        approvalDate TEXT,
        notes TEXT,
        totalQuantity REAL NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    // Sales history table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales_history (
        saleId TEXT PRIMARY KEY,
        vendorId TEXT NOT NULL,
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        quantitySold INTEGER NOT NULL,
        totalRevenue REAL NOT NULL,
        profit REAL NOT NULL,
        saleDate TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    // Manufacturer products table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS manufacturer_products (
        productId TEXT PRIMARY KEY,
        manufacturerId TEXT NOT NULL,
        productName TEXT NOT NULL,
        description TEXT NOT NULL,
        price REAL NOT NULL,
        batch TEXT NOT NULL,
        manufacturingDate TEXT NOT NULL,
        expiryDate TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        category TEXT NOT NULL,
        isCertified INTEGER NOT NULL,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL
      )
    ''');

    // Secure QR codes table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS secure_qr_codes (
        qrId TEXT PRIMARY KEY,
        productId TEXT NOT NULL,
        manufacturerId TEXT NOT NULL,
        productName TEXT NOT NULL,
        batch TEXT NOT NULL,
        qrDataHash TEXT NOT NULL,
        qrString TEXT NOT NULL,
        hashVersion INTEGER NOT NULL,
        generatedAt TEXT NOT NULL,
        isVerified INTEGER NOT NULL,
        verificationNotes TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    // Vendor request responses table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS vendor_request_responses (
        responseId TEXT PRIMARY KEY,
        requestId TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        vendorName TEXT NOT NULL,
        manufacturerId TEXT NOT NULL,
        approvedItems TEXT NOT NULL,
        rejectedItems TEXT NOT NULL,
        status TEXT NOT NULL,
        notes TEXT,
        respondedAt TEXT NOT NULL,
        expectedShipmentDate TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    // Manufacturer orders table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS manufacturer_orders (
        orderId TEXT PRIMARY KEY,
        manufacturerId TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        vendorName TEXT NOT NULL,
        items TEXT NOT NULL,
        totalAmount REAL NOT NULL,
        status TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        shippedAt TEXT,
        deliveredAt TEXT
      )
    ''');

    // ============== ADMIN TABLES ==============

    // QR Limit Requests table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS qr_limit_requests (
        requestId TEXT PRIMARY KEY,
        manufacturerId TEXT NOT NULL,
        manufacturerName TEXT NOT NULL,
        currentLimit INTEGER NOT NULL,
        requestedLimit INTEGER NOT NULL,
        reason TEXT NOT NULL,
        status TEXT NOT NULL,
        requestedAt TEXT NOT NULL,
        respondedAt TEXT,
        adminNotes TEXT,
        approvedBy TEXT
      )
    ''');

    // App Users table (for user management)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_users (
        userId TEXT PRIMARY KEY,
        email TEXT NOT NULL UNIQUE,
        role TEXT NOT NULL,
        displayName TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        lastLogin TEXT,
        isActive INTEGER NOT NULL,
        isVerified INTEGER NOT NULL,
        phone TEXT
      )
    ''');

    // Admin Settings table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS admin_settings (
        settingId TEXT PRIMARY KEY,
        defaultQRLimit INTEGER NOT NULL,
        maxQRLimit INTEGER NOT NULL,
        maintenanceMode INTEGER NOT NULL,
        maintenanceMessage TEXT,
        suspendedUsers TEXT,
        lastUpdated TEXT NOT NULL,
        updatedBy TEXT NOT NULL
      )
    ''');

    // Audit Logs table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        logId TEXT PRIMARY KEY,
        adminId TEXT NOT NULL,
        action TEXT NOT NULL,
        targetId TEXT NOT NULL,
        targetType TEXT NOT NULL,
        details TEXT,
        timestamp TEXT NOT NULL
      )
    ''');

    // Platform Analytics table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS platform_analytics (
        analyticsId TEXT PRIMARY KEY,
        totalUsers INTEGER NOT NULL,
        totalManufacturers INTEGER NOT NULL,
        totalVendors INTEGER NOT NULL,
        totalCustomers INTEGER NOT NULL,
        totalProducts INTEGER NOT NULL,
        totalOrders INTEGER NOT NULL,
        totalRevenue REAL NOT NULL,
        totalQRCodesGenerated INTEGER NOT NULL,
        lastUpdated TEXT NOT NULL
      )
    ''');

    // ============== ORDER MANAGEMENT TABLES ==============

    // Customer Orders table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customer_orders (
        orderId TEXT PRIMARY KEY,
        customerId TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        vendorName TEXT NOT NULL,
        items TEXT NOT NULL,
        subtotal REAL NOT NULL,
        tax REAL NOT NULL,
        deliveryCharge REAL NOT NULL,
        totalAmount REAL NOT NULL,
        status TEXT NOT NULL,
        deliveryAddress TEXT NOT NULL,
        deliveryInstructions TEXT,
        orderDate TEXT NOT NULL,
        expectedDeliveryDate TEXT,
        deliveredDate TEXT,
        paymentMethod TEXT,
        isPaid INTEGER NOT NULL,
        notes TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    // Distributor Orders table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS distributor_orders (
        orderId TEXT PRIMARY KEY,
        distributorId TEXT NOT NULL,
        distributorName TEXT NOT NULL,
        manufacturerId TEXT NOT NULL,
        manufacturerName TEXT NOT NULL,
        items TEXT NOT NULL,
        totalAmount REAL NOT NULL,
        status TEXT NOT NULL,
        orderDate TEXT NOT NULL,
        expectedDeliveryDate TEXT,
        deliveredDate TEXT,
        invoiceNumber INTEGER,
        notes TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    // Order Tracking table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_tracking (
        trackingId TEXT PRIMARY KEY,
        orderId TEXT NOT NULL,
        status TEXT NOT NULL,
        location TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        notes TEXT,
        FOREIGN KEY (orderId) REFERENCES customer_orders (orderId)
      )
    ''');

    // Invoices table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS invoices (
        invoiceId TEXT PRIMARY KEY,
        orderId TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        customerId TEXT NOT NULL,
        items TEXT NOT NULL,
        subtotal REAL NOT NULL,
        tax REAL NOT NULL,
        discount REAL NOT NULL,
        totalAmount REAL NOT NULL,
        invoiceDate TEXT NOT NULL,
        dueDate TEXT,
        status TEXT NOT NULL,
        notes TEXT,
        createdAt TEXT NOT NULL,
        FOREIGN KEY (orderId) REFERENCES customer_orders (orderId)
      )
    ''');

    // ============== DISTRIBUTOR ASSIGNMENT & DELIVERY TABLES ==============

    // Distributor Assignment table (Manufacturer assigns distributor to vendor order)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS distributor_assignments (
        assignmentId TEXT PRIMARY KEY,
        vendorOrderId TEXT NOT NULL,
        manufacturerId TEXT NOT NULL,
        manufacturerName TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        vendorName TEXT NOT NULL,
        distributorId TEXT NOT NULL,
        distributorName TEXT NOT NULL,
        distributorPhone TEXT NOT NULL,
        distributorLocation TEXT NOT NULL,
        status TEXT NOT NULL,
        assignedDate TEXT NOT NULL,
        expectedDeliveryDate TEXT,
        deliveredDate TEXT,
        deliveryNotes TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    // Distributor Delivery Orders table (Tracks distributor delivery to vendor)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS distributor_delivery_orders (
        deliveryOrderId TEXT PRIMARY KEY,
        assignmentId TEXT NOT NULL,
        vendorOrderId TEXT NOT NULL,
        distributorId TEXT NOT NULL,
        distributorName TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        vendorName TEXT NOT NULL,
        items TEXT NOT NULL,
        totalAmount REAL NOT NULL,
        status TEXT NOT NULL,
        pickupLocation TEXT,
        deliveryLocation TEXT,
        createdDate TEXT NOT NULL,
        pickedUpDate TEXT,
        deliveredDate TEXT,
        latitude REAL,
        longitude REAL,
        driverNotes TEXT,
        createdAt TEXT NOT NULL,
        FOREIGN KEY (assignmentId) REFERENCES distributor_assignments (assignmentId)
      )
    ''');

    // Payments table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS payments (
        paymentId TEXT PRIMARY KEY,
        orderId TEXT NOT NULL,
        customerId TEXT NOT NULL,
        vendorId TEXT NOT NULL,
        amount REAL NOT NULL,
        paymentMethod TEXT NOT NULL,
        status TEXT NOT NULL,
        paymentQRCode TEXT,
        transactionId TEXT,
        paymentNotes TEXT,
        createdAt TEXT NOT NULL,
        completedAt TEXT,
        paymentDetails TEXT,
        UNIQUE(orderId)
      )
    ''');
  }

  // ============== Purity Test Operations ==============

  /// Insert purity test result
  Future<bool> insertPurityTest(PurityTestModel test) async {
    try {
      final db = await database;
      await db.insert('purity_tests', _purityTestToMap(test));
      return true;
    } catch (e) {
      print('Error inserting purity test (or web platform): $e');
      // Silently fail on web - data syncs via Firestore
      return false;
    }
  }

  /// Get all purity tests
  Future<List<PurityTestModel>> getAllPurityTests() async {
    try {
      final db = await database;
      final maps = await db.query('purity_tests');
      return List.generate(maps.length, (i) => _purityTestFromMap(maps[i]));
    } catch (e) {
      print('Error fetching purity tests (or web platform): $e');
      return [];
    }
  }

  /// Get purity tests by vendor ID
  Future<List<PurityTestModel>> getPurityTestsByVendor(String vendorId) async {
    try {
      final db = await database;
      final maps = await db.query(
        'purity_tests',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'testDate DESC',
      );
      return List.generate(maps.length, (i) => _purityTestFromMap(maps[i]));
    } catch (e) {
      print('Error fetching vendor purity tests (or web platform): $e');
      // Return empty list on web - data is synced from Firestore
      return [];
    }
  }

  /// Get purity test by ID
  Future<PurityTestModel?> getPurityTestById(String testId) async {
    try {
      final db = await database;
      final maps = await db.query(
        'purity_tests',
        where: 'id = ?',
        whereArgs: [testId],
      );
      if (maps.isNotEmpty) {
        return _purityTestFromMap(maps[0]);
      }
      return null;
    } catch (e) {
      print('Error fetching purity test by ID: $e');
      return null;
    }
  }

  /// Update purity test
  Future<bool> updatePurityTest(PurityTestModel test) async {
    try {
      final db = await database;
      await db.update(
        'purity_tests',
        _purityTestToMap(test),
        where: 'id = ?',
        whereArgs: [test.id],
      );
      return true;
    } catch (e) {
      print('Error updating purity test: $e');
      return false;
    }
  }

  /// Delete purity test
  Future<bool> deletePurityTest(String testId) async {
    try {
      final db = await database;
      await db.delete(
        'purity_tests',
        where: 'id = ?',
        whereArgs: [testId],
      );
      return true;
    } catch (e) {
      print('Error deleting purity test: $e');
      return false;
    }
  }

  // ============== QR Code Operations ==============

  /// Insert QR code record
  Future<bool> insertQRCode(QRCodeDataModel qrCode) async {
    try {
      final db = await database;
      await db.insert('qr_codes', _qrCodeToMap(qrCode));
      return true;
    } catch (e) {
      print('Error inserting QR code (or web platform): $e');
      return false;
    }
  }

  /// Get QR codes by manufacturer
  Future<List<QRCodeDataModel>> getQRCodesByManufacturer(String manufacturerId) async {
    try {
      final db = await database;
      final maps = await db.query(
        'qr_codes',
        where: 'manufacturerId = ?',
        whereArgs: [manufacturerId],
        orderBy: 'generatedAt DESC',
      );
      List<QRCodeDataModel> qrCodes = [];
      for (var map in maps) {
        qrCodes.add(await _qrCodeFromMap(map));
      }
      return qrCodes;
    } catch (e) {
      print('Error fetching QR codes (or web platform): $e');
      return [];
    }
  }

  /// Get QR code by ID
  Future<QRCodeDataModel?> getQRCodeById(String qrId) async {
    try {
      final db = await database;
      final maps = await db.query(
        'qr_codes',
        where: 'qrId = ?',
        whereArgs: [qrId],
      );
      if (maps.isNotEmpty) {
        return await _qrCodeFromMap(maps[0]);
      }
      return null;
    } catch (e) {
      print('Error fetching QR code by ID: $e');
      return null;
    }
  }

  // ============== Sensor Readings Operations ==============

  /// Insert sensor reading
  Future<bool> insertSensorReading({
    required String sensorReadingId,
    required String purityTestId,
    required String sensorType,
    required double value,
    required String unit,
  }) async {
    try {
      final db = await database;
      await db.insert('sensor_readings', {
        'id': sensorReadingId,
        'purityTestId': purityTestId,
        'sensorType': sensorType,
        'value': value,
        'unit': unit,
        'timestamp': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      print('Error inserting sensor reading (or web platform): $e');
      return false;
    }
  }

  /// Get sensor readings for a purity test
  Future<List<Map<String, dynamic>>> getSensorReadings(String purityTestId) async {
    try {
      final db = await database;
      return await db.query(
        'sensor_readings',
        where: 'purityTestId = ?',
        whereArgs: [purityTestId],
        orderBy: 'timestamp ASC',
      );
    } catch (e) {
      print('Error fetching sensor readings: $e');
      return [];
    }
  }

  // ============== Helper Methods ==============

  /// Convert PurityTestModel to map for database
  Map<String, dynamic> _purityTestToMap(PurityTestModel test) {
    return {
      'id': test.id,
      'productId': test.productId,
      'vendorId': test.vendorId,
      'productName': test.productName,
      'productType': test.productType.toString().split('.').last,
      'ph': test.ph,
      'density': test.density,
      'fat': test.fat,
      'protein': test.protein,
      'totalSolids': test.totalSolids,
      'snf': test.snf,
      'acidity': test.acidity,
      'purity': test.purity,
      'status': test.status.toString().split('.').last,
      'notes': test.notes,
      'testDate': test.testDate.toIso8601String(),
      'createdAt': test.createdAt.toIso8601String(),
    };
  }

  /// Convert map to PurityTestModel
  PurityTestModel _purityTestFromMap(Map<String, dynamic> map) {
    return PurityTestModel(
      id: map['id'],
      productId: map['productId'],
      vendorId: map['vendorId'],
      productName: map['productName'],
      productType: map['productType'] == 'sealed' ? ProductType.sealed : ProductType.unsealed,
      ph: map['ph'],
      density: map['density'],
      fat: map['fat'],
      protein: map['protein'],
      totalSolids: map['totalSolids'],
      snf: map['snf'],
      acidity: map['acidity'],
      purity: map['purity'],
      status: map['status'] == 'pure'
          ? PurityStatus.pure
          : map['status'] == 'fake'
              ? PurityStatus.fake
              : PurityStatus.mixed,
      notes: map['notes'],
      testDate: DateTime.parse(map['testDate']),
      createdAt: DateTime.parse(map['createdAt']),
    );
  }

  /// Convert QRCodeDataModel to map
  Map<String, dynamic> _qrCodeToMap(QRCodeDataModel qrCode) {
    return {
      'qrId': qrCode.qrId,
      'productId': qrCode.productId,
      'productName': qrCode.productName,
      'manufacturerId': qrCode.manufacturerId,
      'manufacturerName': qrCode.manufacturerName,
      'purityTestId': qrCode.purityTest.id,
      'generatedAt': qrCode.generatedAt.toIso8601String(),
      'qrString': qrCode.qrString,
    };
  }

  /// Convert map to QRCodeDataModel
  Future<QRCodeDataModel> _qrCodeFromMap(Map<String, dynamic> map) async {
    final purityTest = await getPurityTestById(map['purityTestId']);
    return QRCodeDataModel(
      qrId: map['qrId'],
      productId: map['productId'],
      productName: map['productName'],
      manufacturerId: map['manufacturerId'],
      manufacturerName: map['manufacturerName'],
      purityTest: purityTest ?? PurityTestModel(
        id: '',
        productId: '',
        vendorId: '',
        productName: '',
        productType: ProductType.sealed,
        ph: 0,
        density: 0,
        fat: 0,
        protein: 0,
        totalSolids: 0,
        snf: 0,
        acidity: 0,
        purity: 0,
        status: PurityStatus.fake,
        notes: '',
        testDate: DateTime.now(),
        createdAt: DateTime.now(),
      ),
      generatedAt: DateTime.parse(map['generatedAt']),
      qrString: map['qrString'],
    );
  }

  /// Clear all data (for testing)
  Future<void> clearAllData() async {
    try {
      final db = await database;
      await db.delete('sensor_readings');
      await db.delete('qr_codes');
      await db.delete('purity_tests');
      await db.delete('cart');
    } catch (e) {
      print('Error clearing database: $e');
    }
  }

  /// Add item to cart
  Future<void> addToCart(String productId, String productName, double price, int quantity) async {
    try {
      final db = await database;
      await db.insert(
        'cart',
        {
          'productId': productId,
          'productName': productName,
          'price': price,
          'quantity': quantity,
          'addedAt': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      print('Error adding to cart: $e');
    }
  }

  /// Get cart items
  Future<List<Map<String, dynamic>>> getCartItems() async {
    try {
      final db = await database;
      return await db.query('cart');
    } catch (e) {
      print('Error fetching cart: $e');
      return [];
    }
  }

  /// Remove item from cart
  Future<void> removeFromCart(String productId) async {
    try {
      final db = await database;
      await db.delete('cart', where: 'productId = ?', whereArgs: [productId]);
    } catch (e) {
      print('Error removing from cart: $e');
    }
  }

  /// Clear cart
  Future<void> clearCart() async {
    try {
      final db = await database;
      await db.delete('cart');
    } catch (e) {
      print('Error clearing cart: $e');
    }
  }

  /// Update cart item quantity
  Future<void> updateCartQuantity(String productId, int quantity) async {
    try {
      final db = await database;
      if (quantity <= 0) {
        await removeFromCart(productId);
      } else {
        await db.update(
          'cart',
          {'quantity': quantity},
          where: 'productId = ?',
          whereArgs: [productId],
        );
      }
    } catch (e) {
      print('Error updating cart quantity: $e');
    }
  }

  // ============== Vendor Order Operations ==============

  /// Add vendor order to local storage
  Future<void> addVendorOrder(Map<String, dynamic> order) async {
    try {
      final db = await database;
      await db.insert('vendor_orders', order);
    } catch (e) {
      print('Error adding vendor order: $e');
    }
  }

  /// Get all vendor orders
  Future<List<Map<String, dynamic>>> getVendorOrders(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'vendor_orders',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'orderDate DESC',
      );
    } catch (e) {
      print('Error fetching vendor orders: $e');
      return [];
    }
  }

  /// Update vendor order status
  Future<void> updateVendorOrderStatus(String orderId, String status) async {
    try {
      final db = await database;
      await db.update(
        'vendor_orders',
        {'status': status},
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
    } catch (e) {
      print('Error updating vendor order status: $e');
    }
  }

  // ============== Vendor Inventory Operations ==============

  /// Add inventory item
  Future<void> addInventoryItem(Map<String, dynamic> item) async {
    try {
      final db = await database;
      await db.insert('vendor_inventory', item);
    } catch (e) {
      print('Error adding inventory item: $e');
    }
  }

  /// Get all inventory items for vendor
  Future<List<Map<String, dynamic>>> getVendorInventory(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'vendor_inventory',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'productName ASC',
      );
    } catch (e) {
      print('Error fetching inventory: $e');
      return [];
    }
  }

  /// Update inventory quantity
  Future<void> updateInventoryQuantity(String inventoryId, int quantity) async {
    try {
      final db = await database;
      await db.update(
        'vendor_inventory',
        {'quantity': quantity, 'lastUpdated': DateTime.now().toIso8601String()},
        where: 'inventoryId = ?',
        whereArgs: [inventoryId],
      );
    } catch (e) {
      print('Error updating inventory: $e');
    }
  }

  // ============== Manufacturer Request Operations ==============

  /// Add manufacturer request
  Future<void> addManufacturerRequest(Map<String, dynamic> request) async {
    try {
      final db = await database;
      await db.insert('manufacturer_requests', request);
    } catch (e) {
      print('Error adding manufacturer request: $e');
    }
  }

  /// Get all manufacturer requests for vendor
  Future<List<Map<String, dynamic>>> getManufacturerRequests(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'manufacturer_requests',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'requestDate DESC',
      );
    } catch (e) {
      print('Error fetching manufacturer requests: $e');
      return [];
    }
  }

  /// Update request status
  Future<void> updateRequestStatus(String requestId, String status) async {
    try {
      final db = await database;
      await db.update(
        'manufacturer_requests',
        {'status': status},
        where: 'requestId = ?',
        whereArgs: [requestId],
      );
    } catch (e) {
      print('Error updating request status: $e');
    }
  }

  // ============== Sales History Operations ==============

  /// Add sale record
  Future<void> addSaleRecord(Map<String, dynamic> sale) async {
    try {
      final db = await database;
      await db.insert('sales_history', sale);
    } catch (e) {
      print('Error adding sale record: $e');
    }
  }

  /// Get sales history for vendor
  Future<List<Map<String, dynamic>>> getSalesHistory(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'sales_history',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'saleDate DESC',
      );
    } catch (e) {
      print('Error fetching sales history: $e');
      return [];
    }
  }

  /// Get sales statistics
  Future<Map<String, dynamic>> getSalesStatistics(String vendorId) async {
    try {
      final db = await database;
      final result = await db.rawQuery('''
        SELECT 
          COUNT(*) as totalSales,
          SUM(quantitySold) as totalQuantity,
          SUM(totalRevenue) as totalRevenue,
          SUM(profit) as totalProfit
        FROM sales_history
        WHERE vendorId = ?
      ''', [vendorId]);
      
      return result.isNotEmpty ? result.first : {};
    } catch (e) {
      print('Error fetching sales statistics: $e');
      return {};
    }
  }

  /// Close database
  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  // ============== Manufacturer Product Operations ==============

  /// Add manufacturer product
  Future<void> addManufacturerProduct(Map<String, dynamic> product) async {
    try {
      final db = await database;
      await db.insert('manufacturer_products', product);
    } catch (e) {
      print('Error adding manufacturer product: $e');
    }
  }

  /// Get all manufacturer products
  Future<List<Map<String, dynamic>>> getManufacturerProducts(String manufacturerId) async {
    try {
      final db = await database;
      return await db.query(
        'manufacturer_products',
        where: 'manufacturerId = ?',
        whereArgs: [manufacturerId],
        orderBy: 'createdAt DESC',
      );
    } catch (e) {
      print('Error fetching manufacturer products: $e');
      return [];
    }
  }

  /// Update manufacturer product
  Future<void> updateManufacturerProduct(String productId, Map<String, dynamic> data) async {
    try {
      final db = await database;
      await db.update(
        'manufacturer_products',
        data,
        where: 'productId = ?',
        whereArgs: [productId],
      );
    } catch (e) {
      print('Error updating manufacturer product: $e');
    }
  }

  // ============== Secure QR Code Operations ==============

  /// Add secure QR code
  Future<void> addSecureQRCode(Map<String, dynamic> qrCode) async {
    try {
      final db = await database;
      await db.insert('secure_qr_codes', qrCode);
    } catch (e) {
      print('Error adding secure QR code: $e');
    }
  }

  /// Get secure QR codes for product
  Future<List<Map<String, dynamic>>> getSecureQRCodes(String productId) async {
    try {
      final db = await database;
      return await db.query(
        'secure_qr_codes',
        where: 'productId = ?',
        whereArgs: [productId],
        orderBy: 'generatedAt DESC',
      );
    } catch (e) {
      print('Error fetching secure QR codes: $e');
      return [];
    }
  }

  /// Verify QR code integrity
  Future<Map<String, dynamic>?> getQRCodeByHash(String qrDataHash) async {
    try {
      final db = await database;
      final result = await db.query(
        'secure_qr_codes',
        where: 'qrDataHash = ?',
        whereArgs: [qrDataHash],
        limit: 1,
      );
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error fetching QR code by hash: $e');
      return null;
    }
  }

  // ============== Vendor Request Response Operations ==============

  /// Add vendor request response
  Future<void> addVendorRequestResponse(Map<String, dynamic> response) async {
    try {
      final db = await database;
      await db.insert('vendor_request_responses', response);
    } catch (e) {
      print('Error adding vendor request response: $e');
    }
  }

  /// Get vendor request responses for manufacturer
  Future<List<Map<String, dynamic>>> getVendorRequestResponses(String manufacturerId) async {
    try {
      final db = await database;
      return await db.query(
        'vendor_request_responses',
        where: 'manufacturerId = ?',
        whereArgs: [manufacturerId],
        orderBy: 'respondedAt DESC',
      );
    } catch (e) {
      print('Error fetching vendor request responses: $e');
      return [];
    }
  }

  // ============== Manufacturer Order Operations ==============

  /// Add manufacturer order
  Future<void> addManufacturerOrder(Map<String, dynamic> order) async {
    try {
      final db = await database;
      await db.insert('manufacturer_orders', order);
    } catch (e) {
      print('Error adding manufacturer order: $e');
    }
  }

  /// Get manufacturer orders
  Future<List<Map<String, dynamic>>> getManufacturerOrders(String manufacturerId) async {
    try {
      final db = await database;
      return await db.query(
        'manufacturer_orders',
        where: 'manufacturerId = ?',
        whereArgs: [manufacturerId],
        orderBy: 'createdAt DESC',
      );
    } catch (e) {
      print('Error fetching manufacturer orders: $e');
      return [];
    }
  }

  /// Update manufacturer order status
  Future<void> updateManufacturerOrderStatus(String orderId, String status) async {
    try {
      final db = await database;
      await db.update(
        'manufacturer_orders',
        {'status': status},
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
    } catch (e) {
      print('Error updating manufacturer order status: $e');
    }
  }

  // ============== ADMIN QR LIMIT REQUEST OPERATIONS ==============

  /// Add QR limit request
  Future<void> addQRLimitRequest(Map<String, dynamic> request) async {
    try {
      final db = await database;
      await db.insert('qr_limit_requests', request);
    } catch (e) {
      print('Error adding QR limit request: $e');
    }
  }

  /// Get all pending QR limit requests
  Future<List<Map<String, dynamic>>> getPendingQRLimitRequests() async {
    try {
      final db = await database;
      return await db.query(
        'qr_limit_requests',
        where: 'status = ?',
        whereArgs: ['pending'],
        orderBy: 'requestedAt DESC',
      );
    } catch (e) {
      print('Error fetching QR limit requests: $e');
      return [];
    }
  }

  /// Update QR limit request status
  Future<void> updateQRLimitRequest(String requestId, String status, String? adminNotes, String? approvedBy) async {
    try {
      final db = await database;
      await db.update(
        'qr_limit_requests',
        {
          'status': status,
          'adminNotes': adminNotes,
          'approvedBy': approvedBy,
          'respondedAt': DateTime.now().toIso8601String(),
        },
        where: 'requestId = ?',
        whereArgs: [requestId],
      );
    } catch (e) {
      print('Error updating QR limit request: $e');
    }
  }

  // ============== ADMIN USER MANAGEMENT OPERATIONS ==============

  /// Add or update user
  Future<void> addAppUser(Map<String, dynamic> user) async {
    try {
      final db = await database;
      await db.insert(
        'app_users',
        user,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      print('Error adding user: $e');
    }
  }

  /// Get all users
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    try {
      final db = await database;
      return await db.query('app_users', orderBy: 'createdAt DESC');
    } catch (e) {
      print('Error fetching users: $e');
      return [];
    }
  }

  /// Get users by role
  Future<List<Map<String, dynamic>>> getUsersByRole(String role) async {
    try {
      final db = await database;
      return await db.query(
        'app_users',
        where: 'role = ?',
        whereArgs: [role],
        orderBy: 'createdAt DESC',
      );
    } catch (e) {
      print('Error fetching users by role: $e');
      return [];
    }
  }

  /// Suspend/Activate user
  Future<void> updateUserStatus(String userId, bool isActive) async {
    try {
      final db = await database;
      await db.update(
        'app_users',
        {'isActive': isActive ? 1 : 0},
        where: 'userId = ?',
        whereArgs: [userId],
      );
    } catch (e) {
      print('Error updating user status: $e');
    }
  }

  // ============== ADMIN SETTINGS OPERATIONS ==============

  /// Get admin settings
  Future<Map<String, dynamic>?> getAdminSettings() async {
    try {
      final db = await database;
      final result = await db.query('admin_settings', limit: 1);
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error fetching admin settings: $e');
      return null;
    }
  }

  /// Update admin settings
  Future<void> updateAdminSettings(Map<String, dynamic> settings) async {
    try {
      final db = await database;
      await db.update(
        'admin_settings',
        settings,
        where: 'settingId = ?',
        whereArgs: ['default'],
      );
    } catch (e) {
      print('Error updating admin settings: $e');
    }
  }

  // ============== AUDIT LOG OPERATIONS ==============

  /// Add audit log
  Future<void> addAuditLog(Map<String, dynamic> log) async {
    try {
      final db = await database;
      await db.insert('audit_logs', log);
    } catch (e) {
      print('Error adding audit log: $e');
    }
  }

  /// Get audit logs
  Future<List<Map<String, dynamic>>> getAuditLogs({int limit = 100}) async {
    try {
      final db = await database;
      return await db.query(
        'audit_logs',
        orderBy: 'timestamp DESC',
        limit: limit,
      );
    } catch (e) {
      print('Error fetching audit logs: $e');
      return [];
    }
  }

  // ============== PLATFORM ANALYTICS OPERATIONS ==============

  /// Get platform analytics
  Future<Map<String, dynamic>?> getPlatformAnalytics() async {
    try {
      final db = await database;
      final result = await db.query('platform_analytics', limit: 1);
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error fetching platform analytics: $e');
      return null;
    }
  }

  /// Update platform analytics
  Future<void> updatePlatformAnalytics(Map<String, dynamic> analytics) async {
    try {
      final db = await database;
      await db.update(
        'platform_analytics',
        analytics,
        where: 'analyticsId = ?',
        whereArgs: ['main'],
      );
    } catch (e) {
      print('Error updating platform analytics: $e');
    }
  }

  // ============== CUSTOMER ORDER OPERATIONS ==============

  /// Add customer order
  Future<void> addCustomerOrder(Map<String, dynamic> order) async {
    try {
      final db = await database;
      await db.insert('customer_orders', order);
    } catch (e) {
      print('Error adding customer order: $e');
    }
  }

  /// Get customer orders
  Future<List<Map<String, dynamic>>> getCustomerOrders(String customerId) async {
    try {
      final db = await database;
      return await db.query(
        'customer_orders',
        where: 'customerId = ?',
        whereArgs: [customerId],
        orderBy: 'orderDate DESC',
      );
    } catch (e) {
      print('Error fetching customer orders: $e');
      return [];
    }
  }

  /// Get vendor orders (orders for a vendor from customers)
  Future<List<Map<String, dynamic>>> getVendorCustomerOrders(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'customer_orders',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'orderDate DESC',
      );
    } catch (e) {
      print('Error fetching vendor orders: $e');
      return [];
    }
  }

  /// Update customer order status
  Future<void> updateCustomerOrderStatus(String orderId, String status) async {
    try {
      final db = await database;
      await db.update(
        'customer_orders',
        {'status': status},
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
    } catch (e) {
      print('Error updating customer order status: $e');
    }
  }

  /// Mark customer order as delivered
  Future<void> markCustomerOrderDelivered(String orderId) async {
    try {
      final db = await database;
      await db.update(
        'customer_orders',
        {
          'status': 'delivered',
          'deliveredDate': DateTime.now().toIso8601String(),
        },
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
    } catch (e) {
      print('Error marking order as delivered: $e');
    }
  }

  // ============== DISTRIBUTOR ORDER OPERATIONS ==============

  /// Add distributor order
  Future<void> addDistributorOrder(Map<String, dynamic> order) async {
    try {
      final db = await database;
      await db.insert('distributor_orders', order);
    } catch (e) {
      print('Error adding distributor order: $e');
    }
  }

  /// Get distributor orders
  Future<List<Map<String, dynamic>>> getDistributorOrders(String distributorId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_orders',
        where: 'distributorId = ?',
        whereArgs: [distributorId],
        orderBy: 'orderDate DESC',
      );
    } catch (e) {
      print('Error fetching distributor orders: $e');
      return [];
    }
  }

  /// Get manufacturer distributor orders
  Future<List<Map<String, dynamic>>> getManufacturerDistributorOrders(String manufacturerId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_orders',
        where: 'manufacturerId = ?',
        whereArgs: [manufacturerId],
        orderBy: 'orderDate DESC',
      );
    } catch (e) {
      print('Error fetching manufacturer distributor orders: $e');
      return [];
    }
  }

  /// Update distributor order status
  Future<void> updateDistributorOrderStatus(String orderId, String status) async {
    try {
      final db = await database;
      await db.update(
        'distributor_orders',
        {'status': status},
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
    } catch (e) {
      print('Error updating distributor order status: $e');
    }
  }

  // ============== ORDER TRACKING OPERATIONS ==============

  /// Add order tracking
  Future<void> addOrderTracking(Map<String, dynamic> tracking) async {
    try {
      final db = await database;
      await db.insert('order_tracking', tracking);
    } catch (e) {
      print('Error adding order tracking: $e');
    }
  }

  /// Get order tracking history
  Future<List<Map<String, dynamic>>> getOrderTracking(String orderId) async {
    try {
      final db = await database;
      return await db.query(
        'order_tracking',
        where: 'orderId = ?',
        whereArgs: [orderId],
        orderBy: 'timestamp DESC',
      );
    } catch (e) {
      print('Error fetching order tracking: $e');
      return [];
    }
  }

  // ============== INVOICE OPERATIONS ==============

  /// Add invoice
  Future<void> addInvoice(Map<String, dynamic> invoice) async {
    try {
      final db = await database;
      await db.insert('invoices', invoice);
    } catch (e) {
      print('Error adding invoice: $e');
    }
  }

  /// Get invoices for customer
  Future<List<Map<String, dynamic>>> getCustomerInvoices(String customerId) async {
    try {
      final db = await database;
      return await db.query(
        'invoices',
        where: 'customerId = ?',
        whereArgs: [customerId],
        orderBy: 'invoiceDate DESC',
      );
    } catch (e) {
      print('Error fetching customer invoices: $e');
      return [];
    }
  }

  /// Get invoices for vendor
  Future<List<Map<String, dynamic>>> getVendorInvoices(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'invoices',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'invoiceDate DESC',
      );
    } catch (e) {
      print('Error fetching vendor invoices: $e');
      return [];
    }
  }

  /// Update invoice status
  Future<void> updateInvoiceStatus(String invoiceId, String status) async {
    try {
      final db = await database;
      await db.update(
        'invoices',
        {'status': status},
        where: 'invoiceId = ?',
        whereArgs: [invoiceId],
      );
    } catch (e) {
      print('Error updating invoice status: $e');
    }
  }

  // ============== DISTRIBUTOR ASSIGNMENT OPERATIONS ==============

  /// Add distributor assignment
  Future<void> addDistributorAssignment(Map<String, dynamic> assignment) async {
    try {
      final db = await database;
      await db.insert('distributor_assignments', assignment);
    } catch (e) {
      print('Error adding distributor assignment: $e');
    }
  }

  /// Get assignments for manufacturer
  Future<List<Map<String, dynamic>>> getManufacturerAssignments(String manufacturerId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_assignments',
        where: 'manufacturerId = ?',
        whereArgs: [manufacturerId],
        orderBy: 'assignedDate DESC',
      );
    } catch (e) {
      print('Error fetching manufacturer assignments: $e');
      return [];
    }
  }

  /// Get assignments for vendor (to see which distributor is delivering)
  Future<List<Map<String, dynamic>>> getVendorAssignments(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_assignments',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'assignedDate DESC',
      );
    } catch (e) {
      print('Error fetching vendor assignments: $e');
      return [];
    }
  }

  /// Get assignments for distributor
  Future<List<Map<String, dynamic>>> getDistributorAssignments(String distributorId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_assignments',
        where: 'distributorId = ?',
        whereArgs: [distributorId],
        orderBy: 'assignedDate DESC',
      );
    } catch (e) {
      print('Error fetching distributor assignments: $e');
      return [];
    }
  }

  /// Update distributor assignment status
  Future<void> updateAssignmentStatus(String assignmentId, String status) async {
    try {
      final db = await database;
      await db.update(
        'distributor_assignments',
        {'status': status},
        where: 'assignmentId = ?',
        whereArgs: [assignmentId],
      );
    } catch (e) {
      print('Error updating assignment status: $e');
    }
  }

  // ============== DISTRIBUTOR DELIVERY OPERATIONS ==============

  /// Add distributor delivery order
  Future<void> addDistributorDeliveryOrder(Map<String, dynamic> deliveryOrder) async {
    try {
      final db = await database;
      await db.insert('distributor_delivery_orders', deliveryOrder);
    } catch (e) {
      print('Error adding delivery order: $e');
    }
  }

  /// Get delivery orders for distributor
  Future<List<Map<String, dynamic>>> getDistributorDeliveries(String distributorId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_delivery_orders',
        where: 'distributorId = ?',
        whereArgs: [distributorId],
        orderBy: 'createdDate DESC',
      );
    } catch (e) {
      print('Error fetching distributor deliveries: $e');
      return [];
    }
  }

  /// Get delivery orders for vendor (to track distributor delivery)
  Future<List<Map<String, dynamic>>> getVendorDeliveries(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'distributor_delivery_orders',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'createdDate DESC',
      );
    } catch (e) {
      print('Error fetching vendor deliveries: $e');
      return [];
    }
  }

  /// Get delivery order by assignment ID
  Future<Map<String, dynamic>?> getDeliveryByAssignmentId(String assignmentId) async {
    try {
      final db = await database;
      final result = await db.query(
        'distributor_delivery_orders',
        where: 'assignmentId = ?',
        whereArgs: [assignmentId],
        limit: 1,
      );
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error fetching delivery order: $e');
      return null;
    }
  }

  /// Update delivery order status
  Future<void> updateDeliveryStatus(String deliveryOrderId, String status) async {
    try {
      final db = await database;
      await db.update(
        'distributor_delivery_orders',
        {'status': status},
        where: 'deliveryOrderId = ?',
        whereArgs: [deliveryOrderId],
      );
    } catch (e) {
      print('Error updating delivery status: $e');
    }
  }

  /// Update delivery order location (GPS tracking)
  Future<void> updateDeliveryLocation(String deliveryOrderId, double latitude, double longitude) async {
    try {
      final db = await database;
      await db.update(
        'distributor_delivery_orders',
        {
          'latitude': latitude,
          'longitude': longitude,
        },
        where: 'deliveryOrderId = ?',
        whereArgs: [deliveryOrderId],
      );
    } catch (e) {
      print('Error updating delivery location: $e');
    }
  }

  /// Mark delivery as picked up
  Future<void> markDeliveryPickedUp(String deliveryOrderId) async {
    try {
      final db = await database;
      await db.update(
        'distributor_delivery_orders',
        {
          'status': 'picked_up',
          'pickedUpDate': DateTime.now().toIso8601String(),
        },
        where: 'deliveryOrderId = ?',
        whereArgs: [deliveryOrderId],
      );
    } catch (e) {
      print('Error marking delivery as picked up: $e');
    }
  }

  /// Mark delivery as delivered
  Future<void> markDeliveryDelivered(String deliveryOrderId) async {
    try {
      final db = await database;
      await db.update(
        'distributor_delivery_orders',
        {
          'status': 'delivered',
          'deliveredDate': DateTime.now().toIso8601String(),
        },
        where: 'deliveryOrderId = ?',
        whereArgs: [deliveryOrderId],
      );
    } catch (e) {
      print('Error marking delivery as delivered: $e');
    }
  }

  // ============== PAYMENT OPERATIONS ==============

  /// Add payment record
  Future<void> addPayment(Map<String, dynamic> payment) async {
    try {
      final db = await database;
      await db.insert('payments', payment);
    } catch (e) {
      print('Error adding payment: $e');
    }
  }

  /// Get payment by ID
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    try {
      final db = await database;
      final result = await db.query(
        'payments',
        where: 'paymentId = ?',
        whereArgs: [paymentId],
      );
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error fetching payment: $e');
      return null;
    }
  }

  /// Get payment by order ID
  Future<Map<String, dynamic>?> getPaymentByOrderId(String orderId) async {
    try {
      final db = await database;
      final result = await db.query(
        'payments',
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error fetching payment by order ID: $e');
      return null;
    }
  }

  /// Get vendor payments
  Future<List<Map<String, dynamic>>> getVendorPayments(String vendorId) async {
    try {
      final db = await database;
      return await db.query(
        'payments',
        where: 'vendorId = ?',
        whereArgs: [vendorId],
        orderBy: 'createdAt DESC',
      );
    } catch (e) {
      print('Error fetching vendor payments: $e');
      return [];
    }
  }

  /// Update payment status
  Future<void> updatePaymentStatus(String paymentId, String status) async {
    try {
      final db = await database;
      await db.update(
        'payments',
        {
          'status': status,
          'completedAt': status == 'completed' 
              ? DateTime.now().toIso8601String()
              : null,
        },
        where: 'paymentId = ?',
        whereArgs: [paymentId],
      );
    } catch (e) {
      print('Error updating payment status: $e');
    }
  }

  /// Update payment transaction ID
  Future<void> updatePaymentTransaction(String paymentId, String transactionId) async {
    try {
      final db = await database;
      await db.update(
        'payments',
        {'transactionId': transactionId},
        where: 'paymentId = ?',
        whereArgs: [paymentId],
      );
    } catch (e) {
      print('Error updating payment transaction: $e');
    }
  }
}
