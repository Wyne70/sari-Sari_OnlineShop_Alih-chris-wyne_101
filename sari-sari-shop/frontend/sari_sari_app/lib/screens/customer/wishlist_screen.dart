// lib/screens/customer/wishlist_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';
import 'product_detail_screen.dart';
import 'cart_screen.dart';
import '../auth/login_screen.dart';
import 'customer_dashboard.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  final NumberFormat currencyFormat =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshWishlist();
    });
  }

  Future<void> _refreshWishlist() async {
    final wishlistProvider =
        Provider.of<WishlistProvider>(context, listen: false);
    await wishlistProvider.loadWishlist();
    if (mounted) setState(() {});
  }

  void _showLoginDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Login Required'),
        content: const Text('Please login to manage your wishlist.'),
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

  Future<void> _removeFromWishlist(String productId, String productName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove from Wishlist'),
        content: Text('Remove "$productName" from your wishlist?'),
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
      final wishlistProvider =
          Provider.of<WishlistProvider>(context, listen: false);
      await wishlistProvider.removeFromWishlist(productId);
      if (mounted) {
        await _refreshWishlist();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Removed from wishlist'),
            backgroundColor: DarkTheme.successColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _moveToCart(Map<String, dynamic> item) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isLoggedIn) {
      _showLoginDialog();
      return;
    }

    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    final wishlistProvider =
        Provider.of<WishlistProvider>(context, listen: false);

    final cartItem = {
      'product_id': item['product_id'],
      'name': item['name'],
      'price': item['price'],
      'quantity': 1,
      'image_url': item['image_url'] ?? '',
      'variation_id': item['variation_id'],
      'variation_name': item['variation_name'],
    };

    await cartProvider.addToCart(cartItem);
    await wishlistProvider.removeFromWishlist(item['product_id']);
    await _refreshWishlist();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${item['name']} moved to cart'),
          backgroundColor: DarkTheme.successColor,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'VIEW CART',
            textColor: Colors.black,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CartScreen()),
              );
            },
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final wishlistProvider = Provider.of<WishlistProvider>(context);

    if (!authProvider.isLoggedIn) {
      return Scaffold(
        backgroundColor: DarkTheme.backgroundColor,
        appBar: AppBar(
          title: const Text('My Wishlist'),
          backgroundColor: DarkTheme.surfaceColor,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.favorite_border,
                  size: 80, color: DarkTheme.textSecondary),
              const SizedBox(height: 16),
              const Text(
                'Login to view your wishlist',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'Save your favorite products here',
                style: TextStyle(color: DarkTheme.textSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                icon: const Icon(Icons.login),
                label: const Text('Login'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: DarkTheme.primaryColor,
                  foregroundColor: Colors.black,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('My Wishlist'),
        backgroundColor: DarkTheme.surfaceColor,
        foregroundColor: Colors.white,
        actions: [
          if (wishlistProvider.items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: () => wishlistProvider.clearWishlist(),
              tooltip: 'Clear all',
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshWishlist,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: wishlistProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : wishlistProvider.items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.favorite_border,
                          size: 80, color: DarkTheme.textSecondary),
                      const SizedBox(height: 16),
                      const Text(
                        'Your wishlist is empty',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Save your favorite products here',
                        style: TextStyle(color: DarkTheme.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CustomerDashboard(),
                              // redirect back to the products/customer dashboard
                            ),
                          );
                        },
                        icon: const Icon(Icons.storefront),
                        label: const Text('Continue Shopping'),
                        // Redirects back to the customer dashboard/products
                        style: ElevatedButton.styleFrom(
                          backgroundColor: DarkTheme.primaryColor,
                          foregroundColor: Colors.black,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refreshWishlist,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.7,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: wishlistProvider.items.length,
                    itemBuilder: (context, index) {
                      final item = wishlistProvider.items[index];
                      final stock = (item['stock'] ?? 0) as int;
                      final quantity = (item['quantity'] ?? 1) as int;
                      final isOutOfStock = stock <= 0;
                      final isLowStock = stock > 0 && stock < 10;

                      return GestureDetector(
                        onTap: () async {
                          final product = await DatabaseHelper.instance
                              .getProduct(item['product_id']);
                          if (product != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProductDetailScreen(
                                  product: product,
                                  onCartUpdated: _refreshWishlist,
                                ),
                              ),
                            );
                          }
                        },
                        child: Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(12)),
                                    child: _buildProductImage(item['image_url'],
                                        height: 120),
                                  ),
                                  if (isOutOfStock)
                                    Container(
                                      height: 120,
                                      width: double.infinity,
                                      color: Colors.black54,
                                      child: const Center(
                                        child: Text(
                                          'OUT OF STOCK',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (isLowStock && !isOutOfStock)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.orange,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'Low Stock',
                                          style: TextStyle(
                                              color: Colors.white, fontSize: 9),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['name'] ?? 'Unnamed',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Colors.white,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item['category'] ?? 'Uncategorized',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: DarkTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      currencyFormat.format(item['price'] ?? 0),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: DarkTheme.primaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Quantity: $quantity\nStock: $stock',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isLowStock
                                            ? Colors.orange
                                            : DarkTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: isOutOfStock
                                                ? null
                                                : () => _moveToCart(item),
                                            icon: const Icon(
                                                Icons.shopping_cart,
                                                size: 14),
                                            label: const Text('Move to Cart',
                                                style: TextStyle(fontSize: 11)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: isOutOfStock
                                                  ? Colors.grey
                                                  : DarkTheme.primaryColor,
                                              foregroundColor: Colors.black,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 8),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: DarkTheme.errorColor
                                                .withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline,
                                                size: 18),
                                            color: DarkTheme.errorColor,
                                            onPressed: () =>
                                                _removeFromWishlist(
                                                    item['product_id'],
                                                    item['name']),
                                          ),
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
                    },
                  ),
                ),
    );
  }

  Widget _buildProductImage(String? imageUrl, {double height = 120}) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      if (imageUrl.startsWith('http')) {
        return Image.network(
          imageUrl,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            height: height,
            color: DarkTheme.surfaceColor,
            child: const Icon(Icons.image, size: 40, color: Colors.grey),
          ),
        );
      } else {
        final file = File(imageUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              height: height,
              color: DarkTheme.surfaceColor,
              child: const Icon(Icons.image, size: 40, color: Colors.grey),
            ),
          );
        }
      }
    }
    return Container(
      height: height,
      color: DarkTheme.surfaceColor,
      child: const Icon(Icons.image, size: 40, color: Colors.grey),
    );
  }
}
