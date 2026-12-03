import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/database_service.dart';
import '../core/theme.dart';
import 'checkout_screen.dart';

/// Shopping Cart Screen - View and manage items in cart
class CartScreen extends StatefulWidget {
  const CartScreen({Key? key}) : super(key: key);

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late DatabaseService _dbService;
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _loadCart();
  }

  /// Load cart items from database
  Future<void> _loadCart() async {
    try {
      setState(() => _isLoading = true);
      // Only load from database on native platforms - SQLite not available on web
      if (!kIsWeb) {
        final items = await _dbService.getCartItems();
        setState(() {
          _cartItems = items;
          _isLoading = false;
        });
      } else {
        // On web, cart is empty (would use Firestore in production)
        setState(() {
          _cartItems = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading cart: $e');
      setState(() => _isLoading = false);
    }
  }

  /// Remove item from cart
  Future<void> _removeItem(String productId) async {
    if (!kIsWeb) {
      await _dbService.removeFromCart(productId);
    }
    await _loadCart();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Item removed from cart')),
    );
  }

  /// Update quantity
  Future<void> _updateQuantity(String productId, int newQuantity) async {
    if (newQuantity <= 0) {
      await _removeItem(productId);
    } else {
      if (!kIsWeb) {
        await _dbService.updateCartQuantity(productId, newQuantity);
      }
      await _loadCart();
    }
  }

  /// Calculate total price
  double _calculateTotal() {
    double total = 0;
    for (var item in _cartItems) {
      total += (item['price'] as double) * (item['quantity'] as int);
    }
    return total;
  }

  /// Proceed to checkout
  void _proceedToCheckout() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CheckoutScreen(
          cartItems: _cartItems,
          totalPrice: _calculateTotal(),
        ),
      ),
    ).then((_) => _loadCart()); // Reload cart after checkout
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Shopping Cart',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: AppTheme.white,
          ),
        ),
        elevation: 0,
        backgroundColor: AppTheme.primaryColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _cartItems.isEmpty
              ? _buildEmptyCart()
              : Column(
                  children: [
                    // Cart items list
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _cartItems.length,
                        itemBuilder: (context, index) {
                          final item = _cartItems[index];
                          return _buildCartItem(item);
                        },
                      ),
                    ),

                    // Price summary and checkout
                    _buildCheckoutSection(),
                  ],
                ),
    );
  }

  /// Build empty cart widget
  Widget _buildEmptyCart() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 80,
            color: AppTheme.greyDark,
          ),
          const SizedBox(height: 16),
          Text(
            'Your cart is empty',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.black,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add products to get started',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.greyDark,
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.shopping_bag),
            label: Text(
              'Continue Shopping',
              style: GoogleFonts.poppins(),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              padding: const EdgeInsets.symmetric(
                horizontal: 32,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build cart item widget
  Widget _buildCartItem(Map<String, dynamic> item) {
    final productId = item['productId'] as String;
    final productName = item['productName'] as String;
    final price = item['price'] as double;
    final quantity = item['quantity'] as int;
    final itemTotal = price * quantity;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product name and remove button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    productName,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.black,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => _removeItem(productId),
                  constraints: const BoxConstraints(),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Price and quantity controls
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Price
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '₹${price.toStringAsFixed(2)} each',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppTheme.greyDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Total: ₹${itemTotal.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),

                // Quantity controls
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.greyLight),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => _updateQuantity(productId, quantity - 1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Icon(
                            Icons.remove,
                            size: 18,
                            color: AppTheme.greyDark,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          quantity.toString(),
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _updateQuantity(productId, quantity + 1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Icon(
                            Icons.add,
                            size: 18,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Build checkout section
  Widget _buildCheckoutSection() {
    final total = _calculateTotal();

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.greyLight,
        border: Border(
          top: BorderSide(color: AppTheme.greyDark.withOpacity(0.2)),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Price summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Subtotal (${_cartItems.length} items):',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppTheme.greyDark,
                ),
              ),
              Text(
                '₹${total.toStringAsFixed(2)}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppTheme.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Delivery Charges:',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppTheme.greyDark,
                ),
              ),
              Text(
                'Free',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.freshColor,
                ),
              ),
            ],
          ),
          const Divider(height: 24),

          // Total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total:',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.black,
                ),
              ),
              Text(
                '₹${total.toStringAsFixed(2)}',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Checkout button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _proceedToCheckout,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
              ),
              child: Text(
                'Proceed to Checkout',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
