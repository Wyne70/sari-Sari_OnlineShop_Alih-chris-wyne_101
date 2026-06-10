// lib/screens/owner/owner_dashboard.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/chat_provider.dart';
import '../../theme/dark_theme.dart';
import '../auth/login_screen.dart';
import 'shop_setup_screen.dart';
import 'add_product_screen.dart';
import 'edit_product_screen.dart';
import 'products_screen.dart';
import 'customers/customers_screen.dart';
import 'orders_screen.dart';
import 'analytics_screen.dart';
import 'chat_screen.dart';

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({super.key});

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  int _selectedIndex = 0;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _deletedProducts = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _customers = [];
  bool _isLoading = true;
  String _ownerName = '';
  String _shopName = '';
  bool _hasShop = false;

  // Stats
  double _totalRevenue = 0;
  int _totalOrders = 0;
  int _pendingOrders = 0;
  int _deliveredOrders = 0;
  int _totalProducts = 0;
  int _totalCustomers = 0;
  int _unreadMessages = 0;

  final NumberFormat currencyFormat =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);

  // Navigation indices
  static const int DASHBOARD_INDEX = 0;
  static const int PRODUCTS_INDEX = 1;
  static const int TRASH_INDEX = 2;
  static const int ORDERS_INDEX = 3;
  static const int CUSTOMERS_INDEX = 4;
  static const int ANALYTICS_INDEX = 5;
  static const int MESSAGES_INDEX = 6;
  static const int SETTINGS_INDEX = 7;

  @override
  void initState() {
    super.initState();
    _loadAllData();
    _loadProfile();
    _checkShopStatus();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUnreadMessages();
    });
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadProducts(),
      _loadOrders(),
      _loadCustomers(),
      _calculateStats(),
    ]);
    setState(() => _isLoading = false);
  }

  Future<void> _loadProducts() async {
    _products = await DatabaseHelper.instance.getProducts();
    _totalProducts = _products.length;
    _deletedProducts = await DatabaseHelper.instance.getDeletedProducts();

    // Update product provider
    final productProvider =
        Provider.of<ProductProvider>(context, listen: false);
    await productProvider.loadProducts();
  }

  Future<void> _loadOrders() async {
    try {
      _orders = await DatabaseHelper.instance.getAllOrders();
      _totalOrders = _orders.length;

      for (int i = 0; i < _orders.length; i++) {
        final orderId = _orders[i]['id'];
        final items = await DatabaseHelper.instance.getOrderItems(orderId);
        final history =
            await DatabaseHelper.instance.getOrderStatusHistory(orderId);
        _orders[i]['items'] = items;
        _orders[i]['history'] = history;
      }

      // Update order provider
      final orderProvider = Provider.of<OrderProvider>(context, listen: false);
      await orderProvider.loadAllOrders();
    } catch (e) {
      // Prevent a hard crash when SQLite becomes read-only
      // (e.g., file permissions/mount mode issues).
      debugPrint('⚠️ OwnerDashboard: load orders failed: $e');
      _orders = [];
      _totalOrders = 0;
    }
  }

  Future<void> _loadCustomers() async {
    final users = await DatabaseHelper.instance.getAllUsers();
    _customers = users.where((u) => u['role'] == 'customer').toList();
    _totalCustomers = _customers.length;
  }

  Future<void> _calculateStats() async {
    double revenue = 0;
    int pending = 0;
    int delivered = 0;

    for (var order in _orders) {
      final status = order['status'];
      final price = (order['total_price'] as num?)?.toDouble() ?? 0;

      if (status == 'delivered' || status == 'completed') {
        revenue += price;
        delivered++;
      } else if (status == 'pending') {
        pending++;
      }
    }

    setState(() {
      _totalRevenue = revenue;
      _pendingOrders = pending;
      _deliveredOrders = delivered;
    });
  }

  Future<void> _loadProfile() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    final shopProfile = await DatabaseHelper.instance.getShopProfile();

    setState(() {
      _ownerName = user?['full_name']?.split(' ')[0] ?? 'Owner';
      _shopName = shopProfile['shop_name'] ?? 'My Store';
      _hasShop = shopProfile['shop_name'] != null &&
          shopProfile['shop_name']!.isNotEmpty;
    });
  }

  Future<void> _checkShopStatus() async {
    final shopProfile = await DatabaseHelper.instance.getShopProfile();
    setState(() {
      _hasShop = shopProfile['shop_name'] != null &&
          shopProfile['shop_name']!.isNotEmpty;
    });
  }

  Future<void> _loadUnreadMessages() async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    await chatProvider.loadUnreadCount();
    setState(() => _unreadMessages = chatProvider.unreadCount);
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
                  style: TextStyle(color: DarkTheme.errorColor))),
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

  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Password'),
        backgroundColor: DarkTheme.surfaceColor,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Current Password',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'New Password',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Confirm New Password',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newPasswordController.text !=
                  confirmPasswordController.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Passwords do not match'),
                      backgroundColor: DarkTheme.errorColor),
                );
                return;
              }

              if (newPasswordController.text.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Password must be at least 6 characters'),
                      backgroundColor: DarkTheme.errorColor),
                );
                return;
              }

              final authProvider =
                  Provider.of<AuthProvider>(context, listen: false);
              final success = await authProvider.changePassword(
                currentPasswordController.text,
                newPasswordController.text,
              );

              if (success) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Password changed successfully'),
                      backgroundColor: DarkTheme.successColor),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Current password is incorrect'),
                      backgroundColor: DarkTheme.errorColor),
                );
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  void _showStoreInfoDialog() {
    final nameController = TextEditingController(text: _shopName);
    final descController = TextEditingController();
    final addressController = TextEditingController();
    final phoneController = TextEditingController();
    File? _logoImage;
    File? _bannerImage;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Store Information'),
            backgroundColor: DarkTheme.surfaceColor,
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo Upload
                  GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final picked =
                          await picker.pickImage(source: ImageSource.gallery);
                      if (picked != null) {
                        setDialogState(() => _logoImage = File(picked.path));
                      }
                    },
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: DarkTheme.cardColor,
                      backgroundImage:
                          _logoImage != null ? FileImage(_logoImage!) : null,
                      child: _logoImage == null
                          ? Icon(Icons.add_a_photo,
                              size: 30, color: DarkTheme.textSecondary)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Store Name *',
                      labelStyle: TextStyle(color: DarkTheme.textSecondary),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Store Description',
                      labelStyle: TextStyle(color: DarkTheme.textSecondary),
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Store Address',
                      labelStyle: TextStyle(color: DarkTheme.textSecondary),
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Contact Number',
                      labelStyle: TextStyle(color: DarkTheme.textSecondary),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final picked =
                          await picker.pickImage(source: ImageSource.gallery);
                      if (picked != null) {
                        setDialogState(() => _bannerImage = File(picked.path));
                      }
                    },
                    child: Container(
                      height: 100,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: DarkTheme.cardColor,
                        borderRadius: BorderRadius.circular(12),
                        image: _bannerImage != null
                            ? DecorationImage(
                                image: FileImage(_bannerImage!),
                                fit: BoxFit.cover)
                            : null,
                      ),
                      child: _bannerImage == null
                          ? Center(
                              child: Text('Tap to add banner',
                                  style: TextStyle(
                                      color: DarkTheme.textSecondary)))
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (nameController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Please enter store name'),
                          backgroundColor: DarkTheme.errorColor),
                    );
                    return;
                  }

                  final shopProfile =
                      await DatabaseHelper.instance.getShopProfile();
                  await DatabaseHelper.instance.insertOrUpdateShopProfile({
                    'id': shopProfile['id'] ??
                        DateTime.now().millisecondsSinceEpoch.toString(),
                    'shop_name': nameController.text,
                    'description': descController.text,
                    'address': addressController.text,
                    'phone': phoneController.text,
                    'email': shopProfile['email'],
                    'is_open': 1,
                    'logo_url': _logoImage?.path,
                    'banner_url': _bannerImage?.path,
                    'updated_at': DateTime.now().toIso8601String(),
                  });

                  await _loadProfile();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Store information updated!'),
                        backgroundColor: DarkTheme.successColor),
                  );
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showProfileDialog() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    final nameController = TextEditingController(text: user?['full_name']);
    final phoneController = TextEditingController(text: user?['phone_number']);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Profile Information'),
        backgroundColor: DarkTheme.surfaceColor,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Full Name',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await DatabaseHelper.instance.updateUser(user!['id'], {
                'full_name': nameController.text,
                'phone_number': phoneController.text,
              });
              _loadProfile();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Profile updated'),
                    backgroundColor: DarkTheme.successColor),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateOrderStatus(
      String orderId, String newStatus, String note) async {
    await DatabaseHelper.instance.updateOrderStatus(orderId, newStatus);
    await DatabaseHelper.instance.addOrderStatusHistory({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'order_id': orderId,
      'status': newStatus,
      'note': note,
      'created_at': DateTime.now().toIso8601String(),
    });

    // Send notification to customer
    final order = await DatabaseHelper.instance.getOrder(orderId);
    if (order != null) {
      await DatabaseHelper.instance.addNotification({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'user_id': order['user_id'],
        'title': 'Order Status Update',
        'message':
            'Your order #${order['order_number']} has been ${_getStatusText(newStatus).toLowerCase()}.',
        'type': 'order_update',
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    await _loadOrders();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Order ${_getStatusText(newStatus).toLowerCase()}'),
          backgroundColor: DarkTheme.successColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    // Show shop setup if no shop exists
    if (!_hasShop && _selectedIndex == DASHBOARD_INDEX && !_isLoading) {
      return const ShopSetupScreen();
    }

    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(_shopName),
              backgroundColor: DarkTheme.surfaceColor,
              actions: [
                Stack(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.message),
                      onPressed: () =>
                          setState(() => _selectedIndex = MESSAGES_INDEX),
                    ),
                    if (_unreadMessages > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                              color: Colors.red, shape: BoxShape.circle),
                          child: Text('$_unreadMessages',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 10)),
                        ),
                      ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _loadAllData,
                ),
              ],
            ),
      drawer: isDesktop ? null : _buildDrawer(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Row(
              children: [
                if (isDesktop) _buildSidebar(),
                Expanded(
                  child: _buildMainContent(),
                ),
              ],
            ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: DarkTheme.surfaceColor,
        border: Border(right: BorderSide(color: DarkTheme.cardBorder)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: DarkTheme.primaryColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.store, size: 35, color: Colors.black),
          ),
          const SizedBox(height: 16),
          Text(
            _shopName,
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text('Owner Dashboard',
                style: TextStyle(color: Colors.white, fontSize: 11)),
          ),
          const SizedBox(height: 40),
          Expanded(
            child: Column(
              children: [
                _buildNavItem(Icons.dashboard, 'Dashboard', DASHBOARD_INDEX),
                _buildNavItem(Icons.inventory, 'Products', PRODUCTS_INDEX,
                    badge: _totalProducts),
                _buildNavItem(Icons.delete, 'Trash', TRASH_INDEX,
                    badge: _deletedProducts.length),
                _buildNavItem(Icons.shopping_bag, 'Orders', ORDERS_INDEX,
                    badge: _pendingOrders),
                _buildNavItem(Icons.people, 'Customers', CUSTOMERS_INDEX,
                    badge: _totalCustomers),
                _buildNavItem(Icons.analytics, 'Analytics', ANALYTICS_INDEX),
                _buildNavItem(Icons.message, 'Messages', MESSAGES_INDEX,
                    badge: _unreadMessages),
                _buildNavItem(Icons.settings, 'Settings', SETTINGS_INDEX),
              ],
            ),
          ),
          const Divider(color: DarkTheme.cardBorder),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildNavItem(Icons.logout, 'Logout', -1, isLogout: true),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String title, int index,
      {int? badge, bool isLogout = false}) {
    final isSelected = _selectedIndex == index;
    return InkWell(
      onTap: () {
        if (isLogout) {
          _logout();
        } else {
          setState(() => _selectedIndex = index);
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isSelected
              ? DarkTheme.primaryColor.withOpacity(0.1)
              : Colors.transparent,
          border: isSelected
              ? Border.all(color: DarkTheme.primaryColor.withOpacity(0.3))
              : null,
        ),
        child: Row(
          children: [
            Icon(icon,
                color: isLogout
                    ? DarkTheme.errorColor
                    : (isSelected
                        ? DarkTheme.primaryColor
                        : DarkTheme.textSecondary),
                size: 20),
            const SizedBox(width: 12),
            Text(title,
                style: TextStyle(
                    color: isLogout
                        ? DarkTheme.errorColor
                        : (isSelected
                            ? DarkTheme.primaryColor
                            : DarkTheme.textSecondary))),
            const Spacer(),
            if (badge != null && badge > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.red, borderRadius: BorderRadius.circular(12)),
                child: Text('$badge',
                    style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
            if (isSelected)
              Icon(Icons.check_circle, color: DarkTheme.primaryColor, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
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
                  child: Icon(Icons.store,
                      size: 40, color: DarkTheme.primaryColor),
                ),
                const SizedBox(height: 12),
                Text(_ownerName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                Text(_shopName,
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          _buildDrawerItem(Icons.dashboard, 'Dashboard', DASHBOARD_INDEX),
          _buildDrawerItem(Icons.inventory, 'Products', PRODUCTS_INDEX,
              badge: _totalProducts),
          _buildDrawerItem(Icons.delete, 'Trash', TRASH_INDEX,
              badge: _deletedProducts.length),
          _buildDrawerItem(Icons.shopping_bag, 'Orders', ORDERS_INDEX,
              badge: _pendingOrders),
          _buildDrawerItem(Icons.people, 'Customers', CUSTOMERS_INDEX,
              badge: _totalCustomers),
          _buildDrawerItem(Icons.analytics, 'Analytics', ANALYTICS_INDEX),
          _buildDrawerItem(Icons.message, 'Messages', MESSAGES_INDEX,
              badge: _unreadMessages),
          _buildDrawerItem(Icons.settings, 'Settings', SETTINGS_INDEX),
          const Spacer(),
          const Divider(color: DarkTheme.cardBorder),
          _buildDrawerItem(Icons.logout, 'Logout', -1, isLogout: true),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String title, int index,
      {int? badge, bool isLogout = false}) {
    return ListTile(
      leading: Icon(icon,
          color: isLogout ? DarkTheme.errorColor : DarkTheme.textSecondary),
      title: Text(title,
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

  Widget _buildMainContent() {
    switch (_selectedIndex) {
      case DASHBOARD_INDEX:
        return _buildDashboard();
      case PRODUCTS_INDEX:
        return const ProductsScreen();
      case TRASH_INDEX:
        return _buildTrashManagement();
      case ORDERS_INDEX:
        return _buildOrdersManagement();
      case CUSTOMERS_INDEX:
        return const CustomersScreen();
      case ANALYTICS_INDEX:
        return AnalyticsScreen();
      case MESSAGES_INDEX:
        return ChatScreen(isOwner: true);
      case SETTINGS_INDEX:
        return _buildSettingsScreen();
      default:
        return _buildDashboard();
    }
  }

  Widget _buildSettingsScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Settings',
            style: TextStyle(
                fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 24),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.of(context).size.width >= 900 ? 3 : 2,
            mainAxisSpacing: 20,
            crossAxisSpacing: 20,
            childAspectRatio: 1.2,
            children: [
              _buildSettingsCard(
                icon: Icons.store,
                title: 'Store Information',
                subtitle: 'Update your store details',
                color: Colors.blue,
                onTap: _showStoreInfoDialog,
              ),
              _buildSettingsCard(
                icon: Icons.person,
                title: 'Profile',
                subtitle: 'Update your personal information',
                color: Colors.green,
                onTap: _showProfileDialog,
              ),
              _buildSettingsCard(
                icon: Icons.security,
                title: 'Security',
                subtitle: 'Change password and security settings',
                color: Colors.purple,
                onTap: _showChangePasswordDialog,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Card(
            color: DarkTheme.errorColor.withOpacity(0.1),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Icons.logout, color: DarkTheme.errorColor),
              title: const Text('Logout',
                  style: TextStyle(color: DarkTheme.errorColor)),
              subtitle: const Text('Sign out of your account'),
              trailing:
                  const Icon(Icons.arrow_forward, color: DarkTheme.errorColor),
              onTap: _logout,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: DarkTheme.cardColor,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                    fontSize: 12, color: DarkTheme.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboard() {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  DarkTheme.primaryColor.withOpacity(0.2),
                  DarkTheme.successColor.withOpacity(0.1)
                ],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back, $_ownerName! 👋',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now()),
                  style:
                      TextStyle(color: DarkTheme.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 16),
                if (!_hasShop)
                  ElevatedButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ShopSetupScreen())),
                    icon: const Icon(Icons.store),
                    label: const Text('Set Up Your Shop'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DarkTheme.primaryColor,
                      foregroundColor: Colors.black,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isDesktop ? 4 : 2,
            childAspectRatio: 1.5,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _buildStatCard('Total Products', _totalProducts.toString(),
                  Icons.inventory, Colors.blue),
              _buildStatCard('Total Orders', _totalOrders.toString(),
                  Icons.shopping_bag, Colors.green),
              _buildStatCard('Revenue', currencyFormat.format(_totalRevenue),
                  Icons.attach_money, Colors.orange),
              _buildStatCard('Pending Orders', _pendingOrders.toString(),
                  Icons.pending, Colors.red),
              _buildStatCard('Delivered Orders', _deliveredOrders.toString(),
                  Icons.check_circle, DarkTheme.successColor),
              _buildStatCard('Total Customers', _totalCustomers.toString(),
                  Icons.people, Colors.purple),
            ],
          ),
          const SizedBox(height: 20),

          // Quick Actions
          const Text(
            'Quick Actions',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isDesktop ? 4 : 2,
            childAspectRatio: 1.2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _buildActionCard(
                  Icons.add_shopping_cart, 'Add Product', Colors.green, () {
                Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const AddProductScreen()))
                    .then((_) => _loadAllData());
              }),
              _buildActionCard(Icons.shopping_bag, 'View Orders', Colors.blue,
                  () {
                setState(() => _selectedIndex = ORDERS_INDEX);
              }),
              _buildActionCard(Icons.message, 'Messages', Colors.orange, () {
                setState(() => _selectedIndex = MESSAGES_INDEX);
              }),
              _buildActionCard(Icons.store, 'Shop Setup', Colors.purple, () {
                _showStoreInfoDialog();
              }),
            ],
          ),
          const SizedBox(height: 20),

          const Text(
            'Recent Orders',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _orders.isEmpty
                  ? const Center(child: Text('No orders yet'))
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _orders.length > 5 ? 5 : _orders.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (context, index) {
                        final order = _orders[index];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: _getStatusColor(order['status'])
                                .withOpacity(0.1),
                            child: Icon(Icons.receipt,
                                color: _getStatusColor(order['status']),
                                size: 16),
                          ),
                          title: Text(
                            'Order #${order['order_number']?.substring(0, 8) ?? order['id'].substring(0, 8)}',
                            style: const TextStyle(
                                fontSize: 13, color: Colors.white),
                          ),
                          subtitle: Text(
                            currencyFormat.format(order['total_price']),
                            style: TextStyle(
                                fontSize: 11, color: DarkTheme.textSecondary),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _getStatusColor(order['status'])
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _getStatusText(order['status']),
                              style: TextStyle(
                                  fontSize: 10,
                                  color: _getStatusColor(order['status'])),
                            ),
                          ),
                          onTap: () {
                            setState(() => _selectedIndex = ORDERS_INDEX);
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
      IconData icon, String label, Color color, VoidCallback onTap) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 12),
              Text(label,
                  style: const TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DarkTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DarkTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style:
                      TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(value,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildTrashManagement() {
    if (_deletedProducts.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline, size: 48, color: Colors.grey),
            SizedBox(height: 16),
            Text('Trash is empty'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _deletedProducts.length,
      itemBuilder: (context, index) {
        final product = _deletedProducts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.delete, color: Colors.red),
            title: Text(product['name'],
                style: const TextStyle(fontSize: 14, color: Colors.white)),
            subtitle: Text(
                'Deleted: ${product['deleted_at']?.toString().split('T')[0] ?? 'Unknown'}',
                style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon:
                      const Icon(Icons.restore, color: DarkTheme.successColor),
                  onPressed: () async {
                    final restoredProduct = {
                      'id': product['product_id'],
                      'name': product['name'],
                      'description': product['description'],
                      'price': product['price'],
                      'stock': product['stock'],
                      'category': product['category'],
                      'image_url': product['image_url'],
                      'status': product['status'],
                      'created_at': DateTime.now().toIso8601String(),
                    };
                    await DatabaseHelper.instance
                        .insertProduct(restoredProduct);
                    await DatabaseHelper.instance
                        .deleteDeletedProduct(product['product_id']);
                    await _loadProducts();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Product restored'),
                          backgroundColor: DarkTheme.successColor),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_forever,
                      color: DarkTheme.errorColor),
                  onPressed: () async {
                    await DatabaseHelper.instance
                        .deleteDeletedProduct(product['product_id']);
                    await _loadProducts();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Product permanently deleted'),
                          backgroundColor: DarkTheme.errorColor),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrdersManagement() {
    if (_orders.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_bag, size: 48, color: Colors.grey),
            SizedBox(height: 16),
            Text('No orders yet'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        final order = _orders[index];
        final orderItems = order['items'] as List<dynamic>? ?? [];
        final customer = _customers.firstWhere(
          (c) => c['id'] == order['user_id'],
          orElse: () => {'full_name': 'Unknown Customer'},
        );
        final currentStatus = order['status'];

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: _getStatusColor(currentStatus).withOpacity(0.1),
              child: Icon(Icons.receipt,
                  color: _getStatusColor(currentStatus), size: 20),
            ),
            title: Text('Order #${order['order_number']?.substring(0, 8)}',
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
            subtitle: Text(currencyFormat.format(order['total_price']),
                style: TextStyle(fontSize: 12, color: DarkTheme.primaryColor)),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: _getStatusColor(currentStatus).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12)),
              child: Text(_getStatusText(currentStatus),
                  style: TextStyle(
                      fontSize: 10, color: _getStatusColor(currentStatus))),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DarkTheme.surfaceColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Customer',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(customer['full_name'],
                              style: const TextStyle(fontSize: 12)),
                          Text(order['shipping_address'] ?? 'Store Pickup',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: DarkTheme.textSecondary)),
                          Text(order['payment_method'] ?? 'COD',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: DarkTheme.textSecondary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Items',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    const SizedBox(height: 4),
                    ...orderItems.map((item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                  '${item['quantity']}x ${item['product_name']}',
                                  style: const TextStyle(fontSize: 11)),
                              Text(
                                  currencyFormat.format(
                                      (item['price'] as num).toDouble() *
                                          (item['quantity'] as int)),
                                  style: const TextStyle(fontSize: 11)),
                            ],
                          ),
                        )),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(currencyFormat.format(order['total_price']),
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Order Status Management Buttons
                    const Text('Update Status',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (currentStatus == 'pending')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(order['id'],
                                'accepted', 'Order accepted by owner'),
                            icon: const Icon(Icons.check_circle, size: 16),
                            label: const Text('Accept'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green),
                          ),
                        if (currentStatus == 'accepted')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(order['id'],
                                'preparing', 'Order is being prepared'),
                            icon: const Icon(Icons.kitchen, size: 16),
                            label: const Text('Prepare'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange),
                          ),
                        if (currentStatus == 'preparing')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(
                                order['id'], 'packed', 'Order has been packed'),
                            icon: const Icon(Icons.inventory, size: 16),
                            label: const Text('Pack'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue),
                          ),
                        if (currentStatus == 'packed')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(
                                order['id'],
                                'out_for_delivery',
                                'Order is out for delivery'),
                            icon: const Icon(Icons.local_shipping, size: 16),
                            label: const Text('Out for Delivery'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.purple),
                          ),
                        if (currentStatus == 'out_for_delivery')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(order['id'],
                                'delivered', 'Order has been delivered'),
                            icon: const Icon(Icons.home, size: 16),
                            label: const Text('Mark Delivered'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green),
                          ),
                        if (currentStatus == 'delivered')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(
                                order['id'], 'completed', 'Order completed'),
                            icon: const Icon(Icons.done_all, size: 16),
                            label: const Text('Complete'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: DarkTheme.successColor),
                          ),
                        if (currentStatus == 'pending' ||
                            currentStatus == 'accepted')
                          ElevatedButton.icon(
                            onPressed: () => _updateOrderStatus(
                                order['id'], 'cancelled', 'Order cancelled'),
                            icon: const Icon(Icons.cancel, size: 16),
                            label: const Text('Cancel'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: DarkTheme.errorColor),
                          ),
                      ],
                    ),

                    if (order['history'] != null &&
                        (order['history'] as List).isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text('Status History',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 8),
                      ...(order['history'] as List).map((history) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle,
                                    size: 12,
                                    color: _getStatusColor(history['status'])),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${_getStatusText(history['status'])} - ${DateFormat('MMM dd, hh:mm a').format(DateTime.parse(history['created_at']))}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          )),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'completed':
        return DarkTheme.successColor;
      case 'delivered':
        return Colors.green;
      case 'out_for_delivery':
        return Colors.blue;
      case 'packed':
        return Colors.cyan;
      case 'preparing':
        return Colors.purple;
      case 'accepted':
        return DarkTheme.primaryColor;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
        return DarkTheme.errorColor;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String? status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'accepted':
        return 'Accepted';
      case 'preparing':
        return 'Preparing';
      case 'packed':
        return 'Packed';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'delivered':
        return 'Delivered';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status ?? 'Unknown';
    }
  }
}
