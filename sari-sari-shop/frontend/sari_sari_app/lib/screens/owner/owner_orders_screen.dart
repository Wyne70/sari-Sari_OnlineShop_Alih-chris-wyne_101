// lib/screens/owner/owner_orders_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/real_time_order_provider.dart';
import '../../services/notification_service.dart';

import '../../theme/dark_theme.dart';

class OwnerOrdersScreen extends StatefulWidget {
  const OwnerOrdersScreen({super.key});

  @override
  State<OwnerOrdersScreen> createState() => _OwnerOrdersScreenState();
}

class _OwnerOrdersScreenState extends State<OwnerOrdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _filteredOrders = [];
  bool _isLoading = true;
  bool _hasRealTimeStarted = false;
  String _selectedStatus = 'all';

  final List<String> _statuses = [
    'all',
    'pending',
    'accepted',
    'preparing',
    'packed',
    'out_for_delivery',
    'delivered',
    'completed',
    'cancelled'
  ];
  final NotificationService _notificationService = NotificationService();

  final NumberFormat currencyFormat =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadOrders();

    // Start real-time updates (guard against null owner id)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final orderProvider =
          Provider.of<RealTimeOrderProvider>(context, listen: false);
      if (!_hasRealTimeStarted && authProvider.userId != null) {
        _hasRealTimeStarted = true;
        orderProvider.startRealTimeUpdates(authProvider.userId!);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final orders = await DatabaseHelper.instance.getAllOrders();

    // Hydrate order items + history so UI fields are always available.
    for (int i = 0; i < orders.length; i++) {
      final orderId = orders[i]['id'];
      orders[i]['items'] = await DatabaseHelper.instance.getOrderItems(orderId);
      orders[i]['history'] =
          await DatabaseHelper.instance.getOrderStatusHistory(orderId);

      // These fields aren't present in the SQLite schema; keep UI stable.
      orders[i]['customer_name'] ??= 'Customer';
      orders[i]['customer_phone'] ??= 'N/A';
      orders[i]['shipping_address'] ??= 'Store Pickup';
      orders[i]['payment_method'] ??= 'COD';
    }

    _orders = orders;
    _applyFilter();
    setState(() => _isLoading = false);
  }

  void _applyFilter() {
    if (_selectedStatus == 'all') {
      _filteredOrders = _orders;
    } else {
      _filteredOrders =
          _orders.where((o) => o['status'] == _selectedStatus).toList();
    }
  }

  Future<void> _updateOrderStatus(
      Map<String, dynamic> order, String newStatus) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Update Order Status'),
        content: Text('Change order status to "${_getStatusText(newStatus)}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm')),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    // Update in database
    await DatabaseHelper.instance.updateOrderStatus(order['id'], newStatus);
    await DatabaseHelper.instance.addOrderStatusHistory({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'order_id': order['id'],
      'status': newStatus,
      'note': 'Order status updated by owner',
      'created_at': DateTime.now().toIso8601String(),
    });

    // Send notification to customer
    await _notificationService.sendOrderStatusUpdate(
      orderId: order['id'],
      customerId: order['user_id'],
      ownerId: order['owner_id'] ?? '',
      oldStatus: order['status'],
      newStatus: newStatus,
    );

    await _loadOrders();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Order status updated to ${_getStatusText(newStatus)}'),
        backgroundColor: DarkTheme.successColor,
      ),
    );
  }

  String _getStatusText(String status) {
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
        return status;
    }
  }

  Color _getStatusColor(String status) {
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

  List<Map<String, dynamic>> get _pendingOrders =>
      _orders.where((o) => o['status'] == 'pending').toList();
  List<Map<String, dynamic>> get _activeOrders => _orders
      .where((o) =>
          o['status'] == 'accepted' ||
          o['status'] == 'preparing' ||
          o['status'] == 'packed' ||
          o['status'] == 'out_for_delivery')
      .toList();
  List<Map<String, dynamic>> get _completedOrders => _orders
      .where((o) => o['status'] == 'delivered' || o['status'] == 'completed')
      .toList();
  List<Map<String, dynamic>> get _cancelledOrders =>
      _orders.where((o) => o['status'] == 'cancelled').toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Orders'),
        backgroundColor: DarkTheme.surfaceColor,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Pending'),
            Tab(text: 'Active'),
            Tab(text: 'Completed'),
            Tab(text: 'Cancelled'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOrderList(_pendingOrders),
                _buildOrderList(_activeOrders),
                _buildOrderList(_completedOrders),
                _buildOrderList(_cancelledOrders),
              ],
            ),
    );
  }

  Widget _buildOrderList(List<Map<String, dynamic>> orders) {
    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_bag, size: 64, color: DarkTheme.textSecondary),
            const SizedBox(height: 16),
            Text('No orders', style: TextStyle(color: DarkTheme.textSecondary)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        itemBuilder: (context, index) => _buildOrderCard(orders[index]),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final status = order['status'];
    final canUpdate =
        status != 'completed' && status != 'cancelled' && status != 'delivered';

    // Available next statuses
    final nextStatuses = {
      'pending': ['accepted', 'cancelled'],
      'accepted': ['preparing'],
      'preparing': ['packed'],
      'packed': ['out_for_delivery'],
      'out_for_delivery': ['delivered'],
      'delivered': ['completed'],
    };

    final availableStatuses = nextStatuses[status] ?? [];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: _getStatusColor(status).withOpacity(0.1),
          child: Icon(Icons.receipt, color: _getStatusColor(status)),
        ),
        title: Text(
          'Order #${(order['order_number'] ?? order['id']).toString().substring(0, (order['order_number'] ?? order['id']).toString().length >= 8 ? 8 : (order['order_number'] ?? order['id']).toString().length)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(currencyFormat.format(order['total_price'])),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _getStatusColor(status).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _getStatusText(status),
                style: TextStyle(fontSize: 11, color: _getStatusColor(status)),
              ),
            ),
          ],
        ),
        trailing: canUpdate && availableStatuses.isNotEmpty
            ? PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) => _updateOrderStatus(order, value),
                itemBuilder: (context) => [
                  for (var status in availableStatuses)
                    PopupMenuItem(
                        value: status,
                        child: Text('Mark as ${_getStatusText(status)}')),
                ],
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Customer Info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DarkTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Customer Details',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('Name: ${order['customer_name'] ?? 'Customer'}'),
                      Text('Phone: ${order['customer_phone'] ?? 'N/A'}'),
                      Text(
                          'Address: ${order['shipping_address'] ?? 'Store Pickup'}'),
                      Text('Payment: ${order['payment_method'] ?? 'COD'}'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Order Items
                const Text('Order Items',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...(order['items'] as List<dynamic>? ?? []).map((item) =>
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${item['quantity']}x ${item['product_name']}'),
                          Text(currencyFormat
                              .format(item['price'] * item['quantity'])),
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
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),

                // Status History
                if (order['history'] != null &&
                    (order['history'] as List).isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Status History',
                      style: TextStyle(fontWeight: FontWeight.bold)),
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
  }
}
