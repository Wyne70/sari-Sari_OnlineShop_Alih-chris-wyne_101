// lib/screens/customer/checkout_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../theme/dark_theme.dart';
import 'orders_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  bool _bootstrapping = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _initAndProceed();
    });
  }

  Future<void> _initAndProceed() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final cart = Provider.of<CartProvider>(context, listen: false);

    // Refresh cart from DB so the selected product (from Buy Now) is ready.
    if (auth.isLoggedIn) {
      await cart.loadUserCart(auth.userId);
    } else {
      await cart.loadCart();
    }

    if (!mounted) return;

    if (!auth.isLoggedIn) {
      // Checkout requires login. Let user go back.
      Navigator.pop(context);
      return;
    }

    setState(() => _bootstrapping = false);

    // Re-use CartScreen’s checkout logic by opening the same bottom-sheet flows.
    // We keep it simple here: if there is no default address -> open address form.
    // Otherwise -> open payment method picker + place order.
    final userId = auth.userId;
    final savedAddress =
        await DatabaseHelper.instance.getDefaultDeliveryAddress(userId);

    if (!mounted) return;

    if (savedAddress == null) {
      _showAddressForm();
    } else {
      _showPaymentMethod(savedAddress);
    }
  }

  void _showAddressForm() {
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
          final auth = Provider.of<AuthProvider>(context, listen: false);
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
                    const Text(
                      'Delivery Address',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Please provide your delivery details',
                      style: TextStyle(color: DarkTheme.textSecondary),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Mobile Number',
                        prefixIcon: Icon(Icons.phone),
                      ),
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
                        prefixIcon: Icon(Icons.home),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: barangayController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Barangay',
                        prefixIcon: Icon(Icons.location_city),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: cityController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Municipality/City',
                        prefixIcon: Icon(Icons.location_on),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: provinceController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Province',
                        prefixIcon: Icon(Icons.map),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: zipController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'ZIP Code',
                        prefixIcon: Icon(Icons.code),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Delivery Notes (Optional)',
                        prefixIcon: Icon(Icons.note),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;

                          final address = {
                            'id': DateTime.now()
                                .millisecondsSinceEpoch
                                .toString(),
                            'user_id': auth.userId,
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

                          if (!mounted) return;
                          Navigator.pop(context);
                          final savedAddress = address;
                          _showPaymentMethod(savedAddress);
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

  void _showPaymentMethod(Map<String, dynamic> address) {
    String selectedPayment = 'COD';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final cart = Provider.of<CartProvider>(context, listen: false);
          return Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Select Payment Method',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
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
                        children: const [
                          Text('Subtotal',
                              style: TextStyle(color: Colors.white)),
                          // CartScreen already formats totals; keep minimal here.
                          SizedBox.shrink(),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Subtotal',
                              style: TextStyle(color: DarkTheme.textSecondary)),
                          Text(cart.formattedTotalAmount,
                              style: const TextStyle(color: Colors.white)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Delivery Fee',
                              style: TextStyle(color: DarkTheme.textSecondary)),
                          Text(cart.formattedDeliveryFee,
                              style: const TextStyle(color: Colors.white)),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(cart.formattedGrandTotal,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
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
                        onPressed: () => _placeOrder(address, selectedPayment),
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

  Future<void> _placeOrder(
      Map<String, dynamic> address, String paymentMethod) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final cart = Provider.of<CartProvider>(context, listen: false);

    if (!auth.isLoggedIn) return;

    final userId = auth.userId;
    final orderId = DateTime.now().millisecondsSinceEpoch.toString();
    final orderNumber = 'ORD-$orderId';
    final totalAmount = cart.grandTotal;
    final shippingAddress =
        '${address['address_line1']}, ${address['address_line2'] ?? ''}, ${address['city']}, ${address['province']}';

    // Enrich order with customer/delivery fields so all order screens can render
    // the required information consistently.
    final customerName =
        address['recipient_name']?.toString().trim().isNotEmpty == true
            ? address['recipient_name'].toString().trim()
            : auth.userId.toString();
    final customerPhone =
        address['phone_number']?.toString().trim().isNotEmpty == true
            ? address['phone_number'].toString().trim()
            : '';

    final order = {
      'id': orderId,
      'order_number': orderNumber,
      'user_id': userId,
      'total_price': totalAmount,
      'status': 'pending',
      // Existing schema column
      'shipping_address': shippingAddress,
      // Extra fields (some screens read them; SQLite will still accept them as unknown
      // only if your schema was extended. If not present, DB insertion will ignore unknown
      // keys via sqflite insert map; i.e., it will only use known columns.)
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'payment_method': paymentMethod,
      // Use created_at as order date
      'created_at': DateTime.now().toIso8601String(),
    };

    try {
      Navigator.pop(context);

      final orderResult = await DatabaseHelper.instance.insertOrder(order);
      if (orderResult <= 0) {
        if (!mounted) return;
        _showError('Failed to create order');
        return;
      }

      for (var item in cart.cartItems) {
        await DatabaseHelper.instance.insertOrderItem({
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'order_id': orderId,
          'product_id': item['product_id'] ?? item['id'],
          'product_name': item['name'],
          'quantity': item['quantity'],
          'price': item['price'],
          // Ensure the list/detail screens always have an image field.
          'image_url': (item['image_url'] ?? item['image'] ?? '').toString(),
          'created_at': DateTime.now().toIso8601String(),
        });

        final product =
            await DatabaseHelper.instance.getProduct(item['product_id']);
        if (product != null) {
          final newStock =
              (product['stock'] as int) - (item['quantity'] as int);
          await DatabaseHelper.instance.updateProduct(item['product_id'], {
            'stock': newStock,
          });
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

      await cart.clearCart();

      if (!mounted) return;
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
          content: Text(
            'Order Number: $orderNumber',
            style: TextStyle(color: DarkTheme.textSecondary),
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
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError('Error placing order: ${e.toString()}');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: DarkTheme.errorColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Checkout'),
        backgroundColor: DarkTheme.surfaceColor,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: _bootstrapping
            ? const CircularProgressIndicator()
            : const Text(
                'Redirecting to checkout...',
                style: TextStyle(color: DarkTheme.textSecondary),
              ),
      ),
    );
  }
}
