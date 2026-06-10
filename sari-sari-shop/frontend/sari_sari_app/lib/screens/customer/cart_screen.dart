// lib/screens/customer/cart_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';
import '../auth/login_screen.dart';
import 'orders_screen.dart';
import 'customer_dashboard.dart';

class CartScreen extends StatefulWidget {
  final bool openCheckout;

  const CartScreen({super.key, this.openCheckout = false});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _isProcessing = false;
  final NumberFormat currencyFormat = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _refreshCart();
      if (widget.openCheckout && mounted) {
        final cartProvider = Provider.of<CartProvider>(context, listen: false);
        _proceedToCheckout(cartProvider);
      }
    });
  }

  Future<void> _refreshCart() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    print('🔄 Refreshing cart...');

    try {
      if (authProvider.isLoggedIn) {
        await cartProvider.loadUserCart(authProvider.userId);
        print('📦 User cart loaded: ${cartProvider.cartItems.length} items');
      } else {
        await cartProvider.loadCart();
        print('📦 Guest cart loaded: ${cartProvider.cartItems.length} items');
      }

      // Debug print cart contents
      for (var item in cartProvider.cartItems) {
        print('  - ${item['name']}: ${item['quantity']} x ${item['price']}');
      }

      if (mounted) setState(() {});
    } catch (e) {
      print('❌ Error refreshing cart: $e');
    }
  }

  void _showSnackbar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? DarkTheme.errorColor : DarkTheme.successColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showLoginDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Login Required'),
        content: const Text('Please login to continue with checkout.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
            child: const Text('Login'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('My Cart'),
        backgroundColor: DarkTheme.surfaceColor,
        foregroundColor: Colors.white,
        actions: [
          Consumer<CartProvider>(
            builder: (context, cartProvider, child) {
              if (cartProvider.cartItems.isNotEmpty) {
                return TextButton(
                  onPressed: () => _clearCart(cartProvider),
                  child: const Text('Clear All',
                      style: TextStyle(color: DarkTheme.textSecondary)),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: Consumer<CartProvider>(
        builder: (context, cartProvider, child) {
          if (cartProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (cartProvider.cartItems.isEmpty) {
            return _buildEmptyCart();
          }

          final subtotal = cartProvider.totalAmount;
          final deliveryFee = cartProvider.deliveryFee;
          final grandTotal = cartProvider.grandTotal;

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshCart,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: cartProvider.cartItems.length,
                    itemBuilder: (context, index) {
                      final item = cartProvider.cartItems[index];
                      return _buildCartItem(item, cartProvider);
                    },
                  ),
                ),
              ),
              _buildOrderSummary(
                  subtotal, deliveryFee, grandTotal, cartProvider),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyCart() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_cart_outlined,
              size: 80, color: DarkTheme.textSecondary),
          const SizedBox(height: 16),
          const Text(
            'Your cart is empty',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text('Add items to get started',
              style: TextStyle(color: DarkTheme.textSecondary)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.storefront),
            label: const Text('Start Shopping'),
            style: ElevatedButton.styleFrom(
              backgroundColor: DarkTheme.primaryColor,
              foregroundColor: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItem(Map<String, dynamic> item, CartProvider cartProvider) {
    final itemTotal =
        (item['price'] as num).toDouble() * (item['quantity'] as int);
    final imageUrl = item['image_url'] ?? '';
    final variationName = item['variation_name'];
    final displayName = variationName != null && variationName.isNotEmpty
        ? '${item['name']} (${variationName})'
        : item['name'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Product Image
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: DarkTheme.surfaceColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: _buildProductImage(imageUrl),
            ),
            const SizedBox(width: 12),

            // Product Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.white),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    currencyFormat.format(item['price']),
                    style: TextStyle(
                        color: DarkTheme.primaryColor,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),

                  // Quantity Controls
                  Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: DarkTheme.cardBorder),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, size: 16),
                              onPressed: () async {
                                final newQuantity =
                                    (item['quantity'] as int) - 1;
                                if (newQuantity > 0) {
                                  await cartProvider.updateQuantity(
                                      item['id'], newQuantity);
                                  _refreshCart();
                                } else {
                                  await _removeItem(item, cartProvider);
                                }
                              },
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32),
                            ),
                            SizedBox(
                              width: 30,
                              child: Text(
                                '${item['quantity']}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add, size: 16),
                              onPressed: () async {
                                await cartProvider.updateQuantity(
                                    item['id'], (item['quantity'] as int) + 1);
                                _refreshCart();
                              },
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        currencyFormat.format(itemTotal),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: DarkTheme.errorColor),
                        onPressed: () => _removeItem(item, cartProvider),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage(String imageUrl) {
    if (imageUrl.isEmpty) {
      return Container(
        color: DarkTheme.surfaceColor,
        child: const Icon(Icons.shopping_bag, size: 35, color: Colors.grey),
      );
    }

    // Flutter Web cannot use local filesystem paths.
    if (imageUrl.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          width: 70,
          height: 70,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              width: 70,
              height: 70,
              color: DarkTheme.surfaceColor,
              child: const Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          },
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.broken_image, color: Colors.grey),
        ),
      );
    }

    // For non-http paths, try to load as a local file (mobile).
    // On Web/desktop, local filesystem paths may not be available.
    // If loading fails, show placeholder.
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.file(
        // ignore: avoid_redundant_argument_values
        File(imageUrl),
        width: 70,
        height: 70,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.broken_image, color: Colors.grey),
      ),
    );
  }

  Widget _buildOrderSummary(double subtotal, double deliveryFee,
      double grandTotal, CartProvider cartProvider) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DarkTheme.surfaceColor,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: SafeArea(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal',
                    style: TextStyle(color: DarkTheme.textSecondary)),
                Text(currencyFormat.format(subtotal),
                    style: const TextStyle(color: Colors.white)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Delivery Fee',
                    style: TextStyle(color: DarkTheme.textSecondary)),
                Text(
                  deliveryFee == 0
                      ? 'Free'
                      : currencyFormat.format(deliveryFee),
                  style: TextStyle(
                      color: deliveryFee == 0
                          ? DarkTheme.successColor
                          : Colors.white),
                ),
              ],
            ),
            const Divider(color: DarkTheme.cardBorder),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
                Text(
                  currencyFormat.format(grandTotal),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: DarkTheme.primaryColor),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      // Deterministic navigation back to customer dashboard/home
                      // while keeping cart items (CartProvider is shared app state).
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CustomerDashboard(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Continue Shopping'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isProcessing
                        ? null
                        : () => _proceedToCheckout(cartProvider),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DarkTheme.primaryColor,
                      foregroundColor: Colors.black,
                    ),
                    child: _isProcessing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Proceed to Checkout'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeItem(
      Map<String, dynamic> item, CartProvider cartProvider) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Item'),
        content: Text('Remove "${item['name']}" from cart?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove',
                style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (mounted) setState(() => _isProcessing = true);

      await cartProvider.removeFromCart(item['id']);

      if (mounted) {
        await _refreshCart();
        _showSnackbar('Item removed');
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _clearCart(CartProvider cartProvider) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Cart'),
        content: const Text('Remove all items from your cart?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All',
                style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await cartProvider.clearCart();
      _refreshCart();
      _showSnackbar('Cart cleared');
    }
  }

  Future<void> _proceedToCheckout(CartProvider cartProvider) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isLoggedIn) {
      _showLoginDialog();
      return;
    }

    final userId = authProvider.userId;
    final savedAddress =
        await DatabaseHelper.instance.getDefaultDeliveryAddress(userId);

    if (savedAddress == null) {
      _showAddressForm(cartProvider);
    } else {
      _showPaymentMethod(cartProvider, savedAddress);
    }
  }

  void _showAddressForm(CartProvider cartProvider) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final streetController = TextEditingController();
    final barangayController = TextEditingController();
    final cityController = TextEditingController();
    final provinceController = TextEditingController();
    final zipController = TextEditingController();
    final notesController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 20,
              right: 20,
              top: 20,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Delivery Address',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 8),
                    Text('Please provide your delivery details',
                        style: TextStyle(color: DarkTheme.textSecondary)),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person)),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'Mobile Number',
                          prefixIcon: Icon(Icons.phone)),
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: streetController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'House Number/Street',
                          prefixIcon: Icon(Icons.home)),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: barangayController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'Barangay',
                          prefixIcon: Icon(Icons.location_city)),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: cityController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'Municipality/City',
                          prefixIcon: Icon(Icons.location_on)),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: provinceController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'Province', prefixIcon: Icon(Icons.map)),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: zipController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'ZIP Code', prefixIcon: Icon(Icons.code)),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: 'Delivery Notes (Optional)',
                          prefixIcon: Icon(Icons.note)),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (formKey.currentState!.validate()) {
                            final authProvider = Provider.of<AuthProvider>(
                                context,
                                listen: false);
                            final userId = authProvider.userId;

                            final address = {
                              'id': DateTime.now()
                                  .millisecondsSinceEpoch
                                  .toString(),
                              'user_id': userId,
                              'recipient_name': nameController.text,
                              'phone_number': phoneController.text,
                              'address_line1': streetController.text,
                              'address_line2': barangayController.text,
                              'city': cityController.text,
                              'province': provinceController.text,
                              'postal_code': zipController.text,
                              'is_default': 1,
                              'created_at': DateTime.now().toIso8601String(),
                            };

                            await DatabaseHelper.instance
                                .addDeliveryAddress(address);
                            if (mounted) {
                              Navigator.pop(context);
                              _showPaymentMethod(cartProvider, address);
                            }
                          }
                        },
                        child: const Text('Save & Continue'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showPaymentMethod(
      CartProvider cartProvider, Map<String, dynamic> address) {
    String selectedPayment = 'COD';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Select Payment Method',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
                const SizedBox(height: 16),
                RadioListTile<String>(
                  title: const Text('Cash on Delivery',
                      style: TextStyle(color: Colors.white)),
                  value: 'COD',
                  groupValue: selectedPayment,
                  onChanged: (value) =>
                      setState(() => selectedPayment = value!),
                  activeColor: DarkTheme.primaryColor,
                ),
                RadioListTile<String>(
                  title: const Text('GCash',
                      style: TextStyle(color: Colors.white)),
                  value: 'GCASH',
                  groupValue: selectedPayment,
                  onChanged: (value) =>
                      setState(() => selectedPayment = value!),
                  activeColor: DarkTheme.primaryColor,
                ),
                RadioListTile<String>(
                  title: const Text('Bank Transfer',
                      style: TextStyle(color: Colors.white)),
                  value: 'BANK',
                  groupValue: selectedPayment,
                  onChanged: (value) =>
                      setState(() => selectedPayment = value!),
                  activeColor: DarkTheme.primaryColor,
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: DarkTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Subtotal'),
                          Text(currencyFormat.format(cartProvider.totalAmount)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Delivery Fee'),
                          Text(cartProvider.deliveryFee == 0
                              ? 'Free'
                              : currencyFormat
                                  .format(cartProvider.deliveryFee)),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            currencyFormat.format(cartProvider.grandTotal),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () =>
                            _placeOrder(cartProvider, address, selectedPayment),
                        child: const Text('Place Order'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _placeOrder(CartProvider cartProvider,
      Map<String, dynamic> address, String paymentMethod) async {
    setState(() => _isProcessing = true);
    if (mounted) Navigator.pop(context);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.userId;

    final orderId = DateTime.now().millisecondsSinceEpoch.toString();
    final orderNumber = 'ORD-${DateTime.now().millisecondsSinceEpoch}';
    final totalAmount = cartProvider.grandTotal;
    final shippingAddress =
        '${address['address_line1']}, ${address['address_line2'] ?? ''}, ${address['city']}, ${address['province']}';

    final order = {
      'id': orderId,
      'order_number': orderNumber,
      'user_id': userId,
      'total_price': totalAmount,
      'status': 'pending',
      'shipping_address': shippingAddress,
      'payment_method': paymentMethod,
      'created_at': DateTime.now().toIso8601String(),
    };

    try {
      final orderResult = await DatabaseHelper.instance.insertOrder(order);

      if (orderResult > 0) {
        for (var item in cartProvider.cartItems) {
          await DatabaseHelper.instance.insertOrderItem({
            'id': DateTime.now().millisecondsSinceEpoch.toString(),
            'order_id': orderId,
            'product_id': item['product_id'],
            'product_name': item['name'],
            'quantity': item['quantity'],
            'price': item['price'],
            'image_url': item['image_url'],
            'created_at': DateTime.now().toIso8601String(),
          });

          final product =
              await DatabaseHelper.instance.getProduct(item['product_id']);
          if (product != null) {
            final newStock =
                (product['stock'] as int) - (item['quantity'] as int);
            await DatabaseHelper.instance
                .updateProduct(item['product_id'], {'stock': newStock});
          }
        }

        await DatabaseHelper.instance.addOrderStatusHistory({
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'order_id': orderId,
          'status': 'pending',
          'note': 'Order placed successfully',
          'created_at': DateTime.now().toIso8601String(),
        });

        await DatabaseHelper.instance.addNotification({
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'user_id': userId,
          'title': 'Purchase Successful',
          'message':
              'Your order #$orderNumber has been placed successfully. Total paid: ₱${totalAmount.toStringAsFixed(2)}.',
          'type': 'order',
          'order_number': orderNumber,
          'purchase_date': DateTime.now().toIso8601String(),
          'total_amount': totalAmount,
          'is_read': 0,
          'created_at': DateTime.now().toIso8601String(),
        });

        await cartProvider.clearCart();

        if (mounted) {
          setState(() => _isProcessing = false);

          final purchaseDateTime = DateTime.now();
          final formattedDateTime =
              DateFormat('MMM dd, hh:mm a').format(purchaseDateTime);

          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              backgroundColor: DarkTheme.surfaceColor,
              title: Row(
                children: [
                  Icon(Icons.check_circle, color: DarkTheme.successColor),
                  const SizedBox(width: 10),
                  const Text('Purchase Successful!',
                      style: TextStyle(color: Colors.white)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order Number: $orderNumber',
                      style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 6),
                  Text('Purchase Date: $formattedDateTime',
                      style: TextStyle(color: DarkTheme.textSecondary)),
                  const SizedBox(height: 6),
                  Text('Total Amount Paid: ₱${totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  Text(
                      'Your order has been placed successfully and is now being processed by the shop owner.',
                      style: TextStyle(color: DarkTheme.textSecondary)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const OrdersScreen()),
                    );
                  },
                  child: const Text('View Order'),
                ),
                TextButton(
                  onPressed: () {
                    // Close the success dialog, then go back to the customer home (Home tab)
                    Navigator.pop(context);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CustomerDashboard()),
                    );
                  },
                  child: const Text('Continue Shopping'),
                ),
              ],
            ),
          );
        }
      } else {
        throw Exception('Failed to create order');
      }
    } catch (e) {
      print('Checkout error: $e');
      if (mounted) {
        setState(() => _isProcessing = false);
        _showSnackbar('Error placing order: ${e.toString()}', isError: true);
      }
    }
  }
}
