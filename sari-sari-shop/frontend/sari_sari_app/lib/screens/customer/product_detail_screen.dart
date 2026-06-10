// lib/screens/customer/product_detail_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';
import '../customer/chat_screen.dart';
import '../customer/shop_profile_screen.dart';
import '../customer/cart_screen.dart';
import 'checkout_screen.dart';
import '../auth/login_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  final VoidCallback? onCartUpdated;

  const ProductDetailScreen(
      {super.key, required this.product, this.onCartUpdated});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  bool _isLoading = false;
  bool _isInWishlist = false;
  String? _selectedVariationId;
  Map<String, dynamic>? _selectedVariation;
  List<Map<String, dynamic>> _variations = [];

  final NumberFormat currencyFormat =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);

  @override
  void initState() {
    super.initState();
    _checkWishlist();
    _loadVariations();
  }

  Future<void> _loadVariations() async {
    final variations = await DatabaseHelper.instance
        .getProductVariations(widget.product['id']);
    setState(() {
      _variations = variations;
      if (_variations.isNotEmpty) {
        _selectedVariationId = _variations.first['id'];
        _selectedVariation = _variations.first;
      }
    });
  }

  Future<void> _checkWishlist() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.currentUser?['id'];
    if (userId != null) {
      final wishlist = await DatabaseHelper.instance.getWishlist(userId);
      if (mounted) {
        setState(() {
          _isInWishlist =
              wishlist.any((w) => w['product_id'] == widget.product['id']);
        });
      }
    }
  }

  Future<void> _toggleWishlist() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.currentUser?['id'];

    if (userId != null) {
      if (_isInWishlist) {
        await DatabaseHelper.instance
            .removeFromWishlist(userId, widget.product['id']);
        setState(() => _isInWishlist = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Removed from wishlist'),
              backgroundColor: Colors.orange),
        );
      } else {
        await DatabaseHelper.instance.addToWishlist({
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'user_id': userId,
          'product_id': widget.product['id'],
          'name': widget.product['name'],
          'price': widget.product['price'],
          'image_url': widget.product['image_url'],
          'variation_id': _selectedVariationId,
          'variation_name': _selectedVariation?['name'],
          'created_at': DateTime.now().toIso8601String(),
        });
        setState(() => _isInWishlist = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Added to wishlist'),
              backgroundColor: DarkTheme.successColor),
        );
      }
    } else {
      _showLoginDialog();
    }
  }

  void _showLoginDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Login Required'),
        content: const Text('Please login to add items to wishlist.'),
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

  double get _currentPrice {
    if (_selectedVariation != null) {
      return _selectedVariation!['price'] as double;
    }
    return widget.product['price'] as double;
  }

  int get _currentStock {
    if (_selectedVariation != null) {
      return _selectedVariation!['stock'] as int;
    }
    return widget.product['stock'] as int;
  }

  String get _currentImage {
    if (_selectedVariation != null &&
        _selectedVariation!['image_url'] != null &&
        _selectedVariation!['image_url'].toString().isNotEmpty) {
      return _selectedVariation!['image_url'];
    }
    return widget.product['image_url'] ?? '';
  }

  Future<void> _addToCart() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isLoggedIn) {
      _showLoginDialog();
      return;
    }

    setState(() => _isLoading = true);
    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    final cartItem = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'product_id': widget.product['id'],
      'name': _selectedVariation != null
          ? '${widget.product['name']} (${_selectedVariation!['name']})'
          : widget.product['name'],
      'price': _currentPrice,
      'quantity': _quantity,
      'image_url': _currentImage,
      'variation_id': _selectedVariationId,
      'variation_name': _selectedVariation?['name'],
    };

    await cartProvider.addToCart(cartItem);

    setState(() => _isLoading = false);
    if (widget.onCartUpdated != null) {
      widget.onCartUpdated!();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Added ${_quantity}x ${_selectedVariation != null ? '${widget.product['name']} (${_selectedVariation!['name']})' : widget.product['name']} to cart'),
          backgroundColor: DarkTheme.successColor,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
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

  void _buyNow() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isLoggedIn) {
      _showLoginDialog();
      return;
    }

    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    // Clear cart and add this product
    await cartProvider.clearCart();

    final cartItem = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'product_id': widget.product['id'],
      'name': _selectedVariation != null
          ? '${widget.product['name']} (${_selectedVariation!['name']})'
          : widget.product['name'],
      'price': _currentPrice,
      'quantity': _quantity,
      'image_url': _currentImage,
      'variation_id': _selectedVariationId,
      'variation_name': _selectedVariation?['name'],
    };

    await cartProvider.addToCart(cartItem);

    if (widget.onCartUpdated != null) {
      widget.onCartUpdated!();
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CheckoutScreen()),
      );
    }
  }

  // ==================== FIXED: Message Seller Method ====================
  void _messageSeller() {
    final shopName = widget.product['shop_name'] ?? 'Store Owner';
    final shopId = widget.product['owner_id'] ?? 'owner';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          shopId: shopId,
          shopName: shopName,
        ),
      ),
    );
  }

  // ==================== Shop Visit Method ====================
  void _visitShop() {
    final shopId = widget.product['owner_id'] ?? 'owner';
    final shopName = widget.product['shop_name'] ?? 'Store';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShopProfileScreen(
          shopId: shopId,
          shopName: shopName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = _currentStock <= 0;

    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: Text(widget.product['name']),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          IconButton(
            icon: Icon(_isInWishlist ? Icons.favorite : Icons.favorite_border,
                color: DarkTheme.primaryColor),
            onPressed: _toggleWishlist,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image
            Container(
              height: 300,
              width: double.infinity,
              color: DarkTheme.surfaceColor,
              child: _buildProductImage(_currentImage),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Name
                  Text(widget.product['name'],
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 8),

                  // Category
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: DarkTheme.surfaceColor,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(widget.product['category'] ?? 'Uncategorized',
                        style: TextStyle(
                            fontSize: 12, color: DarkTheme.textSecondary)),
                  ),
                  const SizedBox(height: 16),

                  // Price and Availability
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Price',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: DarkTheme.textSecondary)),
                          const SizedBox(height: 4),
                          Text(
                            currencyFormat.format(_currentPrice),
                            style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: DarkTheme.primaryColor),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Availability',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: DarkTheme.textSecondary)),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isOutOfStock
                                  ? DarkTheme.errorColor.withOpacity(0.1)
                                  : DarkTheme.successColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isOutOfStock
                                  ? 'Out of Stock'
                                  : 'In Stock ($_currentStock left)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isOutOfStock
                                    ? DarkTheme.errorColor
                                    : DarkTheme.successColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ==================== SHOP INFO ROW (ADDED) ====================
                  InkWell(
                    onTap: _visitShop,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 12),
                      decoration: BoxDecoration(
                        color: DarkTheme.surfaceColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.store,
                              size: 16, color: DarkTheme.primaryColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.product['shop_name'] ?? 'View Shop',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 14),
                            ),
                          ),
                          const Icon(Icons.chevron_right,
                              size: 16, color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Variations Section
                  if (_variations.isNotEmpty) ...[
                    const Text('Select Variation',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _variations.map((variation) {
                        final isSelected =
                            _selectedVariationId == variation['id'];
                        return FilterChip(
                          label: Text(variation['name']),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedVariationId = variation['id'];
                              _selectedVariation = variation;
                              _quantity = 1;
                            });
                          },
                          backgroundColor: DarkTheme.surfaceColor,
                          selectedColor: DarkTheme.primaryColor,
                          labelStyle: TextStyle(
                              color: isSelected ? Colors.black : Colors.white),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Description
                  if ((widget.product['description']?.isNotEmpty ?? false) ||
                      (_selectedVariation?['description']?.isNotEmpty ??
                          false)) ...[
                    const Text('Description',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(
                      _selectedVariation?['description'] ??
                          widget.product['description'] ??
                          '',
                      style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: DarkTheme.textSecondary),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Quantity Selector
                  if (!isOutOfStock) ...[
                    const Text('Quantity',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                              border: Border.all(color: DarkTheme.cardBorder),
                              borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, size: 18),
                                onPressed: _quantity > 1
                                    ? () => setState(() => _quantity--)
                                    : null,
                              ),
                              Container(
                                width: 50,
                                alignment: Alignment.center,
                                child: Text(_quantity.toString(),
                                    style:
                                        const TextStyle(color: Colors.white)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add, size: 18),
                                onPressed: _quantity < _currentStock
                                    ? () => setState(() => _quantity++)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          currencyFormat.format(_quantity * _currentPrice),
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: DarkTheme.primaryColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],

                  // Action Buttons Row
                  Row(
                    children: [
                      // Message Seller Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _messageSeller,
                          icon: const Icon(Icons.message),
                          label: const Text('Message'),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: DarkTheme.primaryColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Wishlist Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isOutOfStock ? null : _toggleWishlist,
                          icon: Icon(_isInWishlist
                              ? Icons.favorite
                              : Icons.favorite_border),
                          label: Text(_isInWishlist ? 'Saved' : 'Wishlist'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Add to Cart and Buy Now Row
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed:
                              isOutOfStock || _isLoading ? null : _addToCart,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.add_shopping_cart),
                          label: Text(_isLoading ? 'Adding...' : 'Add to Cart'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isOutOfStock
                                ? Colors.grey
                                : DarkTheme.primaryColor,
                            foregroundColor: Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: isOutOfStock ? null : _buyNow,
                          icon: const Icon(Icons.flash_on),
                          label: const Text('Buy Now'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DarkTheme.primaryColor,
                            foregroundColor: Colors.black,
                          ),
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
  }

  Widget _buildProductImage(String? imageUrl) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      if (imageUrl.startsWith('http')) {
        return Image.network(
          imageUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          height: 300,
          errorBuilder: (context, error, stackTrace) => Container(
            height: 300,
            color: DarkTheme.surfaceColor,
            child: const Icon(Icons.image, size: 80, color: Colors.grey),
          ),
        );
      } else {
        final file = File(imageUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            height: 300,
            errorBuilder: (context, error, stackTrace) => Container(
              height: 300,
              color: DarkTheme.surfaceColor,
              child: const Icon(Icons.image, size: 80, color: Colors.grey),
            ),
          );
        }
      }
    }
    return Container(
      height: 300,
      color: DarkTheme.surfaceColor,
      child: const Icon(Icons.image, size: 80, color: Colors.grey),
    );
  }
}
