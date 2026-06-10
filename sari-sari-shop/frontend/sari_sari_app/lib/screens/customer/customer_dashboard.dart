import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/order_provider.dart';
import '../../theme/dark_theme.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'wishlist_screen.dart';
import 'notifications_screen.dart';
import 'messages_screen.dart';
import 'product_detail_screen.dart';
import 'shop_profile_screen.dart';
import 'checkout_screen.dart';
import '../auth/login_screen.dart';

class CustomerDashboard extends StatefulWidget {
  const CustomerDashboard({super.key});

  @override
  State<CustomerDashboard> createState() => _CustomerDashboardState();
}

class _CustomerDashboardState extends State<CustomerDashboard> {
  int _selectedIndex = 0;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _sortBy = 'newest';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _filteredProducts = [];
  bool _isLoading = true;
  String _userName = '';
  String _storeName = '';

  final List<String> _categories = [
    'All',
    'Beverages',
    'Snacks',
    'Noodles',
    'Household',
    'Canned Goods',
    'Personal Care'
  ];
  final NumberFormat currencyFormat =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
  final TextEditingController _searchController = TextEditingController();

  // Navigation indices
  static const int HOME_INDEX = 0;
  static const int WISHLIST_INDEX = 1;
  static const int CART_INDEX = 2;
  static const int ORDERS_INDEX = 3;
  static const int PROFILE_INDEX = 4;
  static const int NOTIFICATIONS_INDEX = 5;
  static const int MESSAGES_INDEX = 6;

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadUserData();
    _loadStoreInfo();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCart();
      _loadWishlist();
      _loadNotifications();
      _loadOrders();
    });
  }

  // ==================== UPDATED: FIXED _loadCart METHOD ====================
  Future<void> _loadCart() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    try {
      if (authProvider.isLoggedIn) {
        // Ensure provider uses the current user id
        cartProvider.setUserId(authProvider.userId);
        await cartProvider.loadUserCart(authProvider.userId);
        print('✅ Loaded user cart: ${cartProvider.cartItems.length} items');
      } else {
        // Avoid stale user_id affecting guest cart
        cartProvider.setUserId('');
        await cartProvider.loadCart();
        print('✅ Loaded guest cart: ${cartProvider.cartItems.length} items');
      }

      // Debug print cart contents
      for (var item in cartProvider.cartItems) {
        print('   - ${item['name']}: ${item['quantity']} x ${item['price']}');
      }
    } catch (e) {
      print('❌ Error loading cart: $e');
    }
  }

  Future<void> _loadWishlist() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final wishlistProvider =
        Provider.of<WishlistProvider>(context, listen: false);

    if (authProvider.isLoggedIn) {
      wishlistProvider.setUserId(authProvider.userId);
      await wishlistProvider.loadWishlist();
      print('✅ Loaded wishlist: ${wishlistProvider.count} items');
    } else {
      print('⚠️ Not logged in, wishlist not loaded');
    }
  }

  Future<void> _loadNotifications() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final notificationProvider =
        Provider.of<NotificationProvider>(context, listen: false);

    if (authProvider.isLoggedIn) {
      notificationProvider.setUserId(authProvider.userId);
      await notificationProvider.loadNotifications();
      print(
          '✅ Loaded notifications: ${notificationProvider.unreadCount} unread');
    }
  }

  Future<void> _loadOrders() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final orderProvider = Provider.of<OrderProvider>(context, listen: false);

    if (authProvider.isLoggedIn) {
      orderProvider.setUserId(authProvider.userId);
      await orderProvider.loadOrders(authProvider.userId);
      print('✅ Loaded orders: ${orderProvider.orderCount} orders');
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      _products = await DatabaseHelper.instance.getLiveProducts();
      _applyFilters();
      print('✅ Loaded ${_products.length} products');
    } catch (e) {
      print('❌ Error loading products: $e');
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadUserData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    setState(() => _userName = user?['full_name']?.split(' ')[0] ?? 'Customer');
  }

  Future<void> _loadStoreInfo() async {
    final profileData = await DatabaseHelper.instance.getAllProfile();
    setState(() => _storeName = profileData['shopName'] ?? 'SariSari Store');
  }

  void _applyFilters() {
    var filtered = _products.where((p) {
      final matchesSearch = _searchQuery.isEmpty ||
          (p['name'] ?? '').toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCategory = _selectedCategory == 'All' ||
          (p['category'] ?? '') == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();

    switch (_sortBy) {
      case 'price_low':
        filtered.sort(
            (a, b) => (a['price'] as double).compareTo(b['price'] as double));
        break;
      case 'price_high':
        filtered.sort(
            (a, b) => (b['price'] as double).compareTo(a['price'] as double));
        break;
      case 'newest':
        filtered.sort(
            (a, b) => (b['created_at'] ?? '').compareTo(a['created_at'] ?? ''));
        break;
    }
    setState(() => _filteredProducts = filtered);
  }

  Future<void> _addToCart(Map<String, dynamic> product) async {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    final cartItem = {
      'product_id': product['id'],
      'name': product['name'],
      'price': product['price'],
      'quantity': 1,
      'image_url': product['image_url'] ?? '',
      'variation_id': null,
      'variation_name': null,
    };

    await cartProvider.addToCart(cartItem);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product['name']} added to cart'),
          backgroundColor: DarkTheme.successColor,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          action: SnackBarAction(
            label: 'VIEW CART',
            textColor: Colors.black,
            onPressed: () {
              setState(() => _selectedIndex = CART_INDEX);
            },
          ),
        ),
      );
    }
  }

  Future<void> _buyNow(Map<String, dynamic> product) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isLoggedIn) {
      _showLoginDialog();
      return;
    }

    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    // Clear existing cart, then insert the selected product.
    await cartProvider.clearCart();

    final cartItem = {
      'product_id': product['id'],
      'name': product['name'],
      'price': product['price'],
      'quantity': 1,
      'image_url': product['image_url'] ?? '',
      'variation_id': null,
      'variation_name': null,
    };

    await cartProvider.addToCart(cartItem);

    if (!mounted) return;

    // Redirect directly to Checkout page.
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
    );
  }

  void _showLoginDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Login Required'),
        content: const Text('Please login to continue.'),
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

  Future<void> _toggleWishlist(Map<String, dynamic> product) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final wishlistProvider =
        Provider.of<WishlistProvider>(context, listen: false);
    final userId = authProvider.currentUser?['id'];

    if (userId == null) {
      _showLoginDialog();
      return;
    }

    final isInWishlist = wishlistProvider.isInWishlist(product['id']);

    if (isInWishlist) {
      await wishlistProvider.removeFromWishlist(product['id']);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Removed from wishlist'),
            backgroundColor: Colors.orange),
      );
    } else {
      await wishlistProvider.addToWishlist(product);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Added to wishlist'),
            backgroundColor: DarkTheme.primaryColor),
      );
    }
  }

  void _visitShop(String shopName, String ownerId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShopProfileScreen(
          shopId: ownerId,
          shopName: shopName,
        ),
      ),
    );
  }

  void _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout',
                style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await Provider.of<AuthProvider>(context, listen: false).logout();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final wishlistProvider = Provider.of<WishlistProvider>(context);
    final notificationProvider = Provider.of<NotificationProvider>(context);
    final orderProvider = Provider.of<OrderProvider>(context);

    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('SariSari Store'),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart),
                onPressed: () => setState(() => _selectedIndex = CART_INDEX),
              ),
              if (cartProvider.itemCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Colors.red, shape: BoxShape.circle),
                    constraints:
                        const BoxConstraints(minWidth: 14, minHeight: 14),
                    child: Text('${cartProvider.itemCount}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 9)),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () =>
                setState(() => _selectedIndex = NOTIFICATIONS_INDEX),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: DarkTheme.surfaceColor,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [DarkTheme.primaryColor, DarkTheme.successColor]),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.person,
                        size: 40, color: DarkTheme.primaryColor),
                  ),
                  const SizedBox(height: 12),
                  Text(_userName,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  const Text('Customer',
                      style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            _buildDrawerItem(Icons.home, 'Home', HOME_INDEX),
            _buildDrawerItem(Icons.favorite_border, 'Wishlist', WISHLIST_INDEX,
                badge: wishlistProvider.count),
            _buildDrawerItem(Icons.shopping_cart, 'Cart', CART_INDEX,
                badge: cartProvider.itemCount),
            _buildDrawerItem(Icons.receipt_long, 'Orders', ORDERS_INDEX,
                badge: orderProvider.orderCount),
            _buildDrawerItem(
                Icons.notifications, 'Notifications', NOTIFICATIONS_INDEX,
                badge: notificationProvider.unreadCount),
            _buildDrawerItem(Icons.message, 'Messages', MESSAGES_INDEX),
            _buildDrawerItem(Icons.person, 'Profile', PROFILE_INDEX),
            const Spacer(),
            const Divider(color: DarkTheme.cardBorder),
            _buildDrawerItem(Icons.logout, 'Logout', -1, isLogout: true),
            const SizedBox(height: 20),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _selectedIndex,
              children: [
                _buildHomeScreen(),
                const WishlistScreen(),
                const CartScreen(),
                const OrdersScreen(),
                const ProfileScreen(),
                const NotificationsScreen(),
                const MessagesScreen(),
              ],
            ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex:
            _selectedIndex >= 0 && _selectedIndex <= 4 ? _selectedIndex : 0,
        onTap: (index) {
          if (index <= PROFILE_INDEX) {
            setState(() => _selectedIndex = index);
          }
        },
        selectedItemColor: DarkTheme.primaryColor,
        unselectedItemColor: Colors.grey,
        backgroundColor: DarkTheme.surfaceColor,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(Icons.favorite_border), label: 'Wishlist'),
          BottomNavigationBarItem(
              icon: Icon(Icons.shopping_cart), label: 'Cart'),
          BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long), label: 'Orders'),
          BottomNavigationBarItem(
              icon: Icon(Icons.notifications), label: 'Notifications'),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String label, int index,
      {int? badge, bool isLogout = false}) {
    return ListTile(
      leading: Icon(icon,
          color: isLogout ? DarkTheme.errorColor : DarkTheme.textSecondary),
      title: Text(label,
          style: TextStyle(
              color:
                  isLogout ? DarkTheme.errorColor : DarkTheme.textSecondary)),
      trailing: badge != null && badge > 0
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                  color: Colors.red, borderRadius: BorderRadius.circular(12)),
              child: Text('$badge',
                  style: const TextStyle(color: Colors.white, fontSize: 11)),
            )
          : null,
      onTap: () {
        Navigator.pop(context);
        if (isLogout) {
          _logout();
        } else {
          setState(() => _selectedIndex = index);
        }
      },
    );
  }

  // ==================== HOME SCREEN ====================
  Widget _buildHomeScreen() {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              DarkTheme.primaryColor.withOpacity(0.2),
              DarkTheme.successColor.withOpacity(0.1)
            ]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Welcome back,',
                        style: TextStyle(color: DarkTheme.textSecondary)),
                    const SizedBox(height: 4),
                    Text('$_userName! 👋',
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 4),
                    const Text('Ready to shop?',
                        style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              _searchQuery = value;
              _applyFilters();
            },
            decoration: InputDecoration(
              hintText: 'Search products...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _searchQuery = '';
                        _applyFilters();
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: DarkTheme.surfaceColor,
            ),
          ),
        ),
        SizedBox(
          height: 45,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final category = _categories[index];
              final isSelected = _selectedCategory == category;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(category,
                      style: TextStyle(fontSize: isDesktop ? 13 : 12)),
                  selected: isSelected,
                  onSelected: (selected) => setState(() {
                    _selectedCategory = selected ? category : 'All';
                    _applyFilters();
                  }),
                  backgroundColor: DarkTheme.surfaceColor,
                  selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                  checkmarkColor: DarkTheme.primaryColor,
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text('Sort by:',
                  style:
                      TextStyle(color: DarkTheme.textSecondary, fontSize: 12)),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _sortBy,
                dropdownColor: DarkTheme.surfaceColor,
                underline: const SizedBox(),
                style: const TextStyle(fontSize: 12),
                items: const [
                  DropdownMenuItem(value: 'newest', child: Text('Newest')),
                  DropdownMenuItem(
                      value: 'price_low', child: Text('Price: Low to High')),
                  DropdownMenuItem(
                      value: 'price_high', child: Text('Price: High to Low')),
                ],
                onChanged: (value) => setState(() {
                  _sortBy = value!;
                  _applyFilters();
                }),
              ),
            ],
          ),
        ),
        Expanded(
          child: _filteredProducts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory,
                          size: 64, color: DarkTheme.textSecondary),
                      const SizedBox(height: 16),
                      Text('No products found',
                          style: TextStyle(color: DarkTheme.textSecondary)),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isDesktop
                        ? 4
                        : (MediaQuery.of(context).size.width < 600 ? 2 : 3),
                    childAspectRatio: 0.7,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _filteredProducts.length,
                  itemBuilder: (context, index) =>
                      _buildProductCard(_filteredProducts[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final wishlistProvider = Provider.of<WishlistProvider>(context);
    final stock = (product['stock'] as int?) ?? 0;
    final isOutOfStock = stock <= 0;
    final isLowStock = stock > 0 && stock < 10;
    final imageUrl = product['image_url'] ?? '';
    final shopName = product['shop_name'] ?? 'Store';
    final ownerId = product['owner_id'] ?? '';
    final isInWishlist = wishlistProvider.isInWishlist(product['id']);

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
                product: product, onCartUpdated: _loadData)),
      ),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(12)),
                  child: _buildProductImage(imageUrl,
                      height: isDesktop ? 140 : 120),
                ),
                if (isOutOfStock)
                  Container(
                    height: isDesktop ? 140 : 120,
                    width: double.infinity,
                    color: Colors.black54,
                    child: const Center(
                      child: Text('OUT OF STOCK',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 10)),
                    ),
                  ),
                if (isLowStock && !isOutOfStock)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.circular(12)),
                      child: const Text('Low Stock',
                          style: TextStyle(color: Colors.white, fontSize: 9)),
                    ),
                  ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: GestureDetector(
                    onTap: () => _toggleWishlist(product),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                          color: Colors.white, shape: BoxShape.circle),
                      child: Icon(
                        isInWishlist ? Icons.favorite : Icons.favorite_border,
                        size: isDesktop ? 16 : 14,
                        color: isInWishlist ? Colors.red : Colors.grey,
                      ),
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
                    product['name'] ?? 'Unnamed',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: isDesktop ? 14 : 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _visitShop(shopName, ownerId),
                    child: Row(
                      children: [
                        Icon(Icons.store,
                            size: 12, color: DarkTheme.primaryColor),
                        const SizedBox(width: 4),
                        Text(
                          shopName,
                          style: TextStyle(
                              fontSize: 10, color: DarkTheme.primaryColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    currencyFormat.format(product['price'] ?? 0),
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: isDesktop ? 16 : 14,
                        color: DarkTheme.primaryColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Stock: $stock',
                    style: TextStyle(
                        fontSize: 10,
                        color: isLowStock
                            ? Colors.orange
                            : DarkTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed:
                              isOutOfStock ? null : () => _addToCart(product),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isOutOfStock
                                ? Colors.grey
                                : DarkTheme.primaryColor,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            minimumSize: const Size(double.infinity, 32),
                          ),
                          child: Text(isOutOfStock ? 'Out' : 'Add to Cart',
                              style: TextStyle(fontSize: isDesktop ? 12 : 11)),
                        ),
                      ),
                    ],
                  ),
                  if (!isOutOfStock && !isDesktop)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: OutlinedButton(
                        onPressed: () => _buyNow(product),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          minimumSize: const Size(double.infinity, 32),
                        ),
                        child: const Text('Buy Now',
                            style: TextStyle(fontSize: 11)),
                      ),
                    ),
                ],
              ),
            ),
          ],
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
