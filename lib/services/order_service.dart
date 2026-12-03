import 'package:uuid/uuid.dart';
import '../models/order_model.dart';
import '../models/payment_model.dart';
import 'database_service.dart';
import 'firestore_service.dart';

/// Service for managing orders across all user types
class OrderService {
  final DatabaseService _dbService = DatabaseService();
  final FirestoreService _firestoreService = FirestoreService();
  static const uuid = Uuid();

  // ============== CUSTOMER ORDER OPERATIONS ==============

  /// Create customer order
  Future<void> createCustomerOrder({
    required String customerId,
    required String vendorId,
    required String vendorName,
    required List<OrderItem> items,
    required double subtotal,
    required double tax,
    required double deliveryCharge,
    required String deliveryAddress,
    required String deliveryInstructions,
    required String paymentMethod,
  }) async {
    try {
      final orderId = uuid.v4();
      final totalAmount = subtotal + tax + deliveryCharge;

      final order = CustomerOrder(
        orderId: orderId,
        customerId: customerId,
        vendorId: vendorId,
        vendorName: vendorName,
        items: items,
        subtotal: subtotal,
        tax: tax,
        deliveryCharge: deliveryCharge,
        totalAmount: totalAmount,
        status: 'pending',
        deliveryAddress: deliveryAddress,
        deliveryInstructions: deliveryInstructions,
        paymentMethod: paymentMethod,
        isPaid: false,
        orderDate: DateTime.now(),
        expectedDeliveryDate: DateTime.now().add(Duration(days: 2)),
        deliveredDate: null,
      );

      // Save to local database
      await _dbService.addCustomerOrder(order.toJson());

      // Sync to Firestore
      await _firestoreService.addCustomerOrder(order.toJson());

      // Add tracking event
      await addOrderTracking(
        orderId: orderId,
        status: 'pending',
        location: 'Order placed',
        notes: 'Order created by customer',
      );
    } catch (e) {
      print('Error creating customer order: $e');
      rethrow;
    }
  }

  /// Get customer orders from local database
  Future<List<Map<String, dynamic>>> getCustomerOrders(String customerId) async {
    return await _dbService.getCustomerOrders(customerId);
  }

  /// Get vendor orders from local database
  Future<List<Map<String, dynamic>>> getVendorOrders(String vendorId) async {
    return await _dbService.getVendorCustomerOrders(vendorId);
  }

  /// Update customer order status
  Future<void> updateCustomerOrderStatus(String orderId, String status) async {
    try {
      // Update local database
      await _dbService.updateCustomerOrderStatus(orderId, status);

      // Update Firestore
      await _firestoreService.updateCustomerOrderStatus(orderId, status);

      // Add tracking event
      await addOrderTracking(
        orderId: orderId,
        status: status,
        location: 'Status updated',
        notes: 'Order status changed to $status',
      );
    } catch (e) {
      print('Error updating order status: $e');
      rethrow;
    }
  }

  /// Mark order as delivered
  Future<void> markOrderDelivered(String orderId) async {
    try {
      // Update local database
      await _dbService.markCustomerOrderDelivered(orderId);

      // Update Firestore
      await _firestoreService.markCustomerOrderDelivered(orderId);

      // Add tracking event
      await addOrderTracking(
        orderId: orderId,
        status: 'delivered',
        location: 'Delivery completed',
        notes: 'Order delivered to customer',
      );
    } catch (e) {
      print('Error marking order as delivered: $e');
      rethrow;
    }
  }

  /// Process payment for order
  Future<void> processOrderPayment(String orderId) async {
    try {
      // Update local database
      await _dbService.updateCustomerOrderStatus(orderId, 'confirmed');

      // Update Firestore with payment status
      await _firestoreService.updateCustomerOrderStatus(orderId, 'confirmed');

      // Add tracking event
      await addOrderTracking(
        orderId: orderId,
        status: 'confirmed',
        location: 'Payment processed',
        notes: 'Payment received from customer',
      );
    } catch (e) {
      print('Error processing payment: $e');
      rethrow;
    }
  }

  // ============== DISTRIBUTOR ORDER OPERATIONS ==============

  /// Create distributor order
  Future<void> createDistributorOrder({
    required String distributorId,
    required String distributorName,
    required String manufacturerId,
    required String manufacturerName,
    required List<OrderItem> items,
    required double totalAmount,
  }) async {
    try {
      final orderId = uuid.v4();

      final order = DistributorOrder(
        orderId: orderId,
        distributorId: distributorId,
        distributorName: distributorName,
        manufacturerId: manufacturerId,
        manufacturerName: manufacturerName,
        items: items,
        totalAmount: totalAmount,
        status: 'pending',
        orderDate: DateTime.now(),
        expectedDeliveryDate: DateTime.now().add(Duration(days: 5)),
        deliveredDate: null,
        invoiceNumber: null,
      );

      // Save to local database
      await _dbService.addDistributorOrder(order.toJson());

      // Sync to Firestore
      await _firestoreService.addDistributorOrder(order.toJson());

      // Add tracking event
      await addOrderTracking(
        orderId: orderId,
        status: 'pending',
        location: 'Order placed',
        notes: 'Distributor order created',
      );
    } catch (e) {
      print('Error creating distributor order: $e');
      rethrow;
    }
  }

  /// Get distributor orders
  Future<List<Map<String, dynamic>>> getDistributorOrders(String distributorId) async {
    return await _dbService.getDistributorOrders(distributorId);
  }

  /// Get manufacturer distributor orders
  Future<List<Map<String, dynamic>>> getManufacturerDistributorOrders(String manufacturerId) async {
    return await _dbService.getManufacturerDistributorOrders(manufacturerId);
  }

  /// Update distributor order status
  Future<void> updateDistributorOrderStatus(String orderId, String status) async {
    try {
      // Update local database
      await _dbService.updateDistributorOrderStatus(orderId, status);

      // Update Firestore
      await _firestoreService.updateDistributorOrderStatus(orderId, status);

      // Add tracking event
      await addOrderTracking(
        orderId: orderId,
        status: status,
        location: 'Status updated',
        notes: 'Distributor order status changed to $status',
      );
    } catch (e) {
      print('Error updating distributor order: $e');
      rethrow;
    }
  }

  // ============== ORDER TRACKING OPERATIONS ==============

  /// Add order tracking event
  Future<void> addOrderTracking({
    required String orderId,
    required String status,
    required String location,
    required String notes,
  }) async {
    try {
      final tracking = OrderTracking(
        trackingId: uuid.v4(),
        orderId: orderId,
        status: status,
        location: location,
        timestamp: DateTime.now(),
        notes: notes,
      );

      // Save to local database
      await _dbService.addOrderTracking(tracking.toJson());

      // Sync to Firestore
      await _firestoreService.addOrderTracking(tracking.toJson());
    } catch (e) {
      print('Error adding order tracking: $e');
    }
  }

  /// Get order tracking history
  Future<List<Map<String, dynamic>>> getOrderTracking(String orderId) async {
    return await _dbService.getOrderTracking(orderId);
  }

  // ============== INVOICE OPERATIONS ==============

  /// Create invoice for order
  Future<void> createInvoice({
    required String orderId,
    required String vendorId,
    required String customerId,
    required List<OrderItem> items,
    required double subtotal,
    required double tax,
    required double discount,
    required double totalAmount,
    required DateTime dueDate,
  }) async {
    try {
      final invoice = Invoice(
        invoiceId: uuid.v4(),
        orderId: orderId,
        vendorId: vendorId,
        customerId: customerId,
        items: items,
        subtotal: subtotal,
        tax: tax,
        discount: discount,
        totalAmount: totalAmount,
        invoiceDate: DateTime.now(),
        dueDate: dueDate,
        status: 'draft',
      );

      // Save to local database
      await _dbService.addInvoice(invoice.toJson());

      // Sync to Firestore
      await _firestoreService.addInvoice(invoice.toJson());
    } catch (e) {
      print('Error creating invoice: $e');
      rethrow;
    }
  }

  /// Get customer invoices
  Future<List<Map<String, dynamic>>> getCustomerInvoices(String customerId) async {
    return await _dbService.getCustomerInvoices(customerId);
  }

  /// Get vendor invoices
  Future<List<Map<String, dynamic>>> getVendorInvoices(String vendorId) async {
    return await _dbService.getVendorInvoices(vendorId);
  }

  /// Update invoice status
  Future<void> updateInvoiceStatus(String invoiceId, String status) async {
    try {
      // Update local database
      await _dbService.updateInvoiceStatus(invoiceId, status);

      // Update Firestore
      await _firestoreService.updateInvoiceStatus(invoiceId, status);
    } catch (e) {
      print('Error updating invoice status: $e');
      rethrow;
    }
  }

  /// Mark invoice as paid
  Future<void> markInvoiceAsPaid(String invoiceId) async {
    try {
      await updateInvoiceStatus(invoiceId, 'paid');
    } catch (e) {
      print('Error marking invoice as paid: $e');
      rethrow;
    }
  }

  /// Get order summary
  Future<Map<String, dynamic>> getOrderSummary(String customerId) async {
    try {
      final orders = await getCustomerOrders(customerId);
      
      int totalOrders = orders.length;
      int deliveredOrders = orders.where((o) => o['status'] == 'delivered').length;
      int pendingOrders = orders.where((o) => o['status'] == 'pending').length;
      double totalSpent = 0;

      for (var order in orders) {
        totalSpent += (order['totalAmount'] as num).toDouble();
      }

      return {
        'totalOrders': totalOrders,
        'deliveredOrders': deliveredOrders,
        'pendingOrders': pendingOrders,
        'totalSpent': totalSpent,
        'lastOrderDate': orders.isNotEmpty ? orders.first['orderDate'] : null,
      };
    } catch (e) {
      print('Error getting order summary: $e');
      return {
        'totalOrders': 0,
        'deliveredOrders': 0,
        'pendingOrders': 0,
        'totalSpent': 0.0,
      };
    }
  }

  // ============== DISTRIBUTOR ASSIGNMENT OPERATIONS ==============

  /// Manufacturer assigns distributor to vendor order
  Future<void> assignDistributorToVendorOrder({
    required String vendorOrderId,
    required String manufacturerId,
    required String manufacturerName,
    required String vendorId,
    required String vendorName,
    required String distributorId,
    required String distributorName,
    required String distributorPhone,
    required String distributorLocation,
    required DateTime expectedDeliveryDate,
  }) async {
    try {
      final assignmentId = uuid.v4();

      final assignment = DistributorAssignment(
        assignmentId: assignmentId,
        vendorOrderId: vendorOrderId,
        manufacturerId: manufacturerId,
        manufacturerName: manufacturerName,
        vendorId: vendorId,
        vendorName: vendorName,
        distributorId: distributorId,
        distributorName: distributorName,
        distributorPhone: distributorPhone,
        distributorLocation: distributorLocation,
        status: 'pending',
        assignedDate: DateTime.now(),
        expectedDeliveryDate: expectedDeliveryDate,
        deliveredDate: null,
        deliveryNotes: null,
      );

      // Save to local database
      await _dbService.addDistributorAssignment(assignment.toJson());

      // Sync to Firestore
      await _firestoreService.addDistributorAssignment(assignment.toJson());

      // Create delivery order
      await createDistributorDeliveryOrder(
        assignmentId: assignmentId,
        vendorOrderId: vendorOrderId,
        distributorId: distributorId,
        distributorName: distributorName,
        vendorId: vendorId,
        vendorName: vendorName,
      );

      // Add tracking
      await addOrderTracking(
        orderId: vendorOrderId,
        status: 'distributor_assigned',
        location: 'Distributor assigned',
        notes: 'Distributor $distributorName assigned to deliver order',
      );
    } catch (e) {
      print('Error assigning distributor: $e');
      rethrow;
    }
  }

  /// Get assignments for manufacturer
  Future<List<Map<String, dynamic>>> getManufacturerAssignments(String manufacturerId) async {
    return await _dbService.getManufacturerAssignments(manufacturerId);
  }

  /// Get assignments for vendor (to see distributor info)
  Future<List<Map<String, dynamic>>> getVendorAssignments(String vendorId) async {
    return await _dbService.getVendorAssignments(vendorId);
  }

  /// Get assignments for distributor (from Firestore)
  Future<List<Map<String, dynamic>>> getDistributorAssignments(String distributorId) async {
    try {
      return await _firestoreService.getDistributorAssignments(distributorId);
    } catch (e) {
      print('Error fetching distributor assignments: $e');
      return [];
    }
  }

  /// Update assignment status
  Future<void> updateAssignmentStatus(String assignmentId, String status) async {
    try {
      // Update local database
      await _dbService.updateAssignmentStatus(assignmentId, status);

      // Update Firestore
      await _firestoreService.updateAssignmentStatus(assignmentId, status);
    } catch (e) {
      print('Error updating assignment status: $e');
      rethrow;
    }
  }

  // ============== DISTRIBUTOR DELIVERY OPERATIONS ==============

  /// Create distributor delivery order
  Future<void> createDistributorDeliveryOrder({
    required String assignmentId,
    required String vendorOrderId,
    required String distributorId,
    required String distributorName,
    required String vendorId,
    required String vendorName,
  }) async {
    try {
      // Get vendor order details to get items
      final vendorOrders = await _dbService.getVendorCustomerOrders(vendorId);
      final vendorOrder = vendorOrders.firstWhere(
        (order) => order['orderId'] == vendorOrderId,
        orElse: () => {},
      );

      final deliveryOrder = DistributorDeliveryOrder(
        deliveryOrderId: uuid.v4(),
        assignmentId: assignmentId,
        vendorOrderId: vendorOrderId,
        distributorId: distributorId,
        distributorName: distributorName,
        vendorId: vendorId,
        vendorName: vendorName,
        items: [], // Will be populated from vendor order
        totalAmount: (vendorOrder['totalAmount'] as num?)?.toDouble() ?? 0.0,
        status: 'pending',
        pickupLocation: null,
        deliveryLocation: null,
        createdDate: DateTime.now(),
        pickedUpDate: null,
        deliveredDate: null,
        latitude: null,
        longitude: null,
        driverNotes: null,
      );

      // Save to local database
      await _dbService.addDistributorDeliveryOrder(deliveryOrder.toJson());

      // Sync to Firestore
      await _firestoreService.addDistributorDeliveryOrder(deliveryOrder.toJson());
    } catch (e) {
      print('Error creating delivery order: $e');
      rethrow;
    }
  }

  /// Get deliveries for distributor (active assignments with pending status)
  Future<List<Map<String, dynamic>>> getDistributorDeliveries(String distributorId) async {
    try {
      final assignments = await _firestoreService.getDistributorAssignments(distributorId);
      // Filter for active/in-transit assignments (not completed)
      return assignments.where((a) => a['status'] == 'ACTIVE' || a['status'] == 'IN_TRANSIT' || a['status'] == 'in_transit').toList();
    } catch (e) {
      print('Error fetching distributor deliveries: $e');
      return [];
    }
  }

  /// Get deliveries for vendor (to track distributor delivery)
  Future<List<Map<String, dynamic>>> getVendorDeliveries(String vendorId) async {
    return await _dbService.getVendorDeliveries(vendorId);
  }

  /// Update delivery status
  Future<void> updateDeliveryStatus(String deliveryOrderId, String status) async {
    try {
      // Update local database
      await _dbService.updateDeliveryStatus(deliveryOrderId, status);

      // Update Firestore
      await _firestoreService.updateDeliveryStatus(deliveryOrderId, status);
    } catch (e) {
      print('Error updating delivery status: $e');
      rethrow;
    }
  }

  /// Update delivery location (GPS tracking)
  Future<void> updateDeliveryLocation(String deliveryOrderId, double latitude, double longitude) async {
    try {
      // Update local database
      await _dbService.updateDeliveryLocation(deliveryOrderId, latitude, longitude);

      // Update Firestore
      await _firestoreService.updateDeliveryLocation(deliveryOrderId, latitude, longitude);
    } catch (e) {
      print('Error updating delivery location: $e');
      rethrow;
    }
  }

  /// Mark delivery as picked up
  Future<void> markDeliveryPickedUp(String deliveryOrderId) async {
    try {
      // Update local database
      await _dbService.markDeliveryPickedUp(deliveryOrderId);

      // Update Firestore
      await _firestoreService.markDeliveryPickedUp(deliveryOrderId);

      // Add tracking
      await addOrderTracking(
        orderId: deliveryOrderId,
        status: 'picked_up',
        location: 'Order picked up from manufacturer',
        notes: 'Distributor has picked up the order for delivery',
      );
    } catch (e) {
      print('Error marking delivery as picked up: $e');
      rethrow;
    }
  }

  /// Mark delivery as delivered
  Future<void> markDeliveryDelivered(String deliveryOrderId) async {
    try {
      // Update local database
      await _dbService.markDeliveryDelivered(deliveryOrderId);

      // Update Firestore
      await _firestoreService.markDeliveryDelivered(deliveryOrderId);

      // Add tracking
      await addOrderTracking(
        orderId: deliveryOrderId,
        status: 'delivered',
        location: 'Order delivered to vendor',
        notes: 'Distributor has delivered the order to the local vendor',
      );
    } catch (e) {
      print('Error marking delivery as delivered: $e');
      rethrow;
    }
  }

  // ============== PAYMENT OPERATIONS ==============

  /// Create payment with QR code
  Future<Payment?> createPaymentWithQR({
    required String orderId,
    required String customerId,
    required String vendorId,
    required double amount,
    required String paymentMethod, // 'upi_qr', 'bank_transfer'
  }) async {
    try {
      final paymentId = uuid.v4();
      
      // Generate QR code for payment
      final paymentQRCode = PaymentGatewayConfig.generateOrderPaymentQR(
        vendorId: vendorId,
        amount: amount,
        orderId: orderId,
      );

      final payment = Payment(
        paymentId: paymentId,
        orderId: orderId,
        customerId: customerId,
        vendorId: vendorId,
        amount: amount,
        paymentMethod: paymentMethod,
        status: 'pending',
        paymentQRCode: paymentQRCode,
        createdAt: DateTime.now(),
      );

      // Save to local database
      await _dbService.addPayment(payment.toJson());

      // Sync to Firestore
      await _firestoreService.addPayment(payment.toJson());

      return payment;
    } catch (e) {
      print('Error creating payment: $e');
      return null;
    }
  }

  /// Mark payment as completed
  Future<void> completePayment({
    required String paymentId,
    required String transactionId,
    String? paymentNotes,
  }) async {
    try {
      // Update local database
      await _dbService.updatePaymentStatus(paymentId, 'completed');
      await _dbService.updatePaymentTransaction(paymentId, transactionId);

      // Update Firestore
      await _firestoreService.updatePaymentStatus(paymentId, 'completed');
      await _firestoreService.updatePaymentTransaction(paymentId, transactionId);

      // Get payment to get orderId
      final payment = await _dbService.getPaymentById(paymentId);
      if (payment != null) {
        // Update order status to confirmed
        await updateCustomerOrderStatus(payment['orderId'], 'confirmed');

        // Create invoice
        await createInvoice(
          orderId: payment['orderId'],
          vendorId: payment['vendorId'],
          customerId: payment['customerId'],
          items: [],
          subtotal: payment['amount'],
          tax: 0,
          discount: 0,
          totalAmount: payment['amount'],
          dueDate: DateTime.now(),
        );
      }
    } catch (e) {
      print('Error completing payment: $e');
      rethrow;
    }
  }

  /// Get payment for order
  Future<Payment?> getOrderPayment(String orderId) async {
    try {
      final paymentData = await _dbService.getPaymentByOrderId(orderId);
      if (paymentData != null) {
        return Payment.fromJson(paymentData);
      }
      return null;
    } catch (e) {
      print('Error getting payment: $e');
      return null;
    }
  }

  /// Verify payment status
  Future<bool> verifyPaymentStatus(String paymentId) async {
    try {
      final payment = await _dbService.getPaymentById(paymentId);
      return payment != null && payment['status'] == 'completed';
    } catch (e) {
      print('Error verifying payment: $e');
      return false;
    }
  }
}
