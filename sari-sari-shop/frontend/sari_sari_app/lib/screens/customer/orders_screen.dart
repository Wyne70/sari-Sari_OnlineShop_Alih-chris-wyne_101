// lib/screens/customer/orders_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../theme/dark_theme.dart';
import 'order_tracking_screen.dart';
import 'rate_review_screen.dart';
import 'cart_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = true;
  
  final List<String> _statusSteps = const ['Pending', 'Accepted', 'Preparing', 'Packed', 'Out for Delivery', 'Delivered', 'Completed'];
  final NumberFormat currencyFormat = NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadOrders();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  Future<void> _loadOrders() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.currentUser?['id'];
      
      if (userId != null) {
        _orders = await DatabaseHelper.instance.getOrders(userId);
        
        for (int i = 0; i < _orders.length; i++) {
          final items = await DatabaseHelper.instance.getOrderItems(_orders[i]['id']);
          final history = await DatabaseHelper.instance.getOrderStatusHistory(_orders[i]['id']);
          
          if (mounted) {
            _orders[i]['items'] = items;
            _orders[i]['history'] = history;
            _orders[i]['current_step'] = _getCurrentStep(_orders[i]['status']);
          }
        }
      }
    } catch (e) {
      print('Error loading orders: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading orders: $e'),
            backgroundColor: DarkTheme.errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
    
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
  
  int _getCurrentStep(String status) {
    switch (status) {
      case 'pending': return 0;
      case 'accepted': return 1;
      case 'preparing': return 2;
      case 'packed': return 3;
      case 'out_for_delivery': return 4;
      case 'delivered': return 5;
      case 'completed': return 6;
      default: return 0;
    }
  }
  
  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed': return DarkTheme.successColor;
      case 'delivered': return Colors.green;
      case 'out_for_delivery': return Colors.blue;
      case 'packed': return Colors.cyan;
      case 'preparing': return Colors.purple;
      case 'accepted': return DarkTheme.primaryColor;
      case 'pending': return Colors.orange;
      case 'cancelled': return DarkTheme.errorColor;
      default: return Colors.grey;
    }
  }
  
  String _getStatusText(String status) {
    switch (status) {
      case 'pending': return 'Pending';
      case 'accepted': return 'Accepted';
      case 'preparing': return 'Preparing';
      case 'packed': return 'Packed';
      case 'out_for_delivery': return 'Out for Delivery';
      case 'delivered': return 'Delivered';
      case 'completed': return 'Completed';
      case 'cancelled': return 'Cancelled';
      default: return status;
    }
  }
  
  Future<void> _cancelOrder(String orderId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Order'),
        content: const Text('Are you sure you want to cancel this order?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes', style: TextStyle(color: DarkTheme.errorColor))),
        ],
      ),
    );
    
    if (confirm == true) {
      await DatabaseHelper.instance.updateOrderStatus(orderId, 'cancelled');
      await DatabaseHelper.instance.addOrderStatusHistory({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'order_id': orderId,
        'status': 'cancelled',
        'note': 'Order cancelled by customer',
        'created_at': DateTime.now().toIso8601String(),
      });
      await _loadOrders();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order cancelled'), backgroundColor: Colors.orange, behavior: SnackBarBehavior.floating),
      );
    }
  }
  
  Future<void> _reorder(List<dynamic> items) async {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    
    for (var item in items) {
      final cartItem = {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'product_id': item['product_id'],
        'name': item['product_name'],
        'price': item['price'],
        'quantity': item['quantity'],
        'image_url': item['image_url'] ?? '',
        'variation_id': item['variation_id'],
        'variation_name': item['variation_name'],
      };
      await cartProvider.addToCart(cartItem);
    }
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Items added to cart'),
          backgroundColor: DarkTheme.successColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CartScreen()),
      );
    }
  }
  
  void _viewOrderTracking(Map<String, dynamic> order) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderTrackingScreen(
          orderId: order['id'],
          orderNumber: order['order_number'],
        ),
      ),
    );
  }
  
  void _rateOrder(Map<String, dynamic> order) {
    final orderItems = order['items'] as List<dynamic>? ?? [];
    
    if (orderItems.isEmpty) return;
    
    final firstItem = orderItems.first;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RateReviewScreen(
          orderId: order['id'],
          productId: firstItem['product_id'],
          productName: firstItem['product_name'],
        ),
      ),
    ).then((_) => _loadOrders());
  }
  
  Widget _buildTimeline(Map<String, dynamic> order) {
    final currentStep = order['current_step'] ?? 0;
    
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: List.generate(_statusSteps.length, (i) {
          final isCompleted = i <= currentStep;
          final isCurrent = i == currentStep;
          return Expanded(
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isCompleted ? DarkTheme.primaryColor : DarkTheme.surfaceColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: isCompleted ? DarkTheme.primaryColor : DarkTheme.cardBorder),
                  ),
                  child: Icon(
                    i < currentStep ? Icons.check : (isCurrent ? Icons.hourglass_empty : Icons.circle_outlined),
                    color: isCompleted ? Colors.black : DarkTheme.textSecondary,
                    size: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _statusSteps[i],
                  style: TextStyle(
                    fontSize: 9,
                    color: isCompleted ? DarkTheme.primaryColor : DarkTheme.textSecondary,
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final activeOrders = _orders.where((o) => 
      o['status'] != 'delivered' && 
      o['status'] != 'completed' && 
      o['status'] != 'cancelled' && 
      o['status'] != 'returned'
    ).toList();
    final completedOrders = _orders.where((o) => 
      o['status'] == 'delivered' || o['status'] == 'completed'
    ).toList();
    final cancelledOrders = _orders.where((o) => 
      o['status'] == 'cancelled' || o['status'] == 'returned'
    ).toList();
    
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('My Orders'),
        backgroundColor: DarkTheme.surfaceColor,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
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
                _buildOrderList(activeOrders),
                _buildOrderList(completedOrders),
                _buildOrderList(cancelledOrders),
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
            Icon(Icons.receipt_long, size: 64, color: DarkTheme.textSecondary),
            const SizedBox(height: 16),
            Text('No orders found', style: TextStyle(color: DarkTheme.textSecondary)),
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
    final status = order['status'] ?? 'pending';
    final orderItems = order['items'] as List<dynamic>? ?? [];
    final orderDate = DateTime.parse(order['created_at'] ?? DateTime.now().toIso8601String());
    final isCancelled = status == 'cancelled';
    final isDeliveredOrCompleted = status == 'delivered' || status == 'completed';
    final isPending = status == 'pending';
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: _getStatusColor(status).withOpacity(0.1),
          child: Icon(Icons.receipt, color: _getStatusColor(status)),
        ),
        title: Text(
          'Order #${order['order_number']?.substring(0, 8)}',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(currencyFormat.format(order['total_price']), style: TextStyle(color: DarkTheme.primaryColor)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: _getStatusColor(status).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
              child: Text(_getStatusText(status), style: TextStyle(fontSize: 11, color: _getStatusColor(status))),
            ),
          ],
        ),
        trailing: Text(DateFormat('MMM dd, yyyy').format(orderDate), style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTimeline(order),
                const SizedBox(height: 16),
                const Text('Order Items', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...orderItems.map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text('${item['quantity']}x ${item['product_name']}', style: const TextStyle(fontSize: 13))),
                      Text(currencyFormat.format(item['price'] * item['quantity']), style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                )),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(currencyFormat.format(order['total_price']), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                if (order['shipping_address'] != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DarkTheme.surfaceColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Delivery Address', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(order['shipping_address'], style: const TextStyle(fontSize: 12)),
                        Text('Payment: ${order['payment_method'] ?? 'COD'}', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (!isCancelled && !isDeliveredOrCompleted)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _viewOrderTracking(order),
                          icon: const Icon(Icons.track_changes, size: 18),
                          label: const Text('Track Order'),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: DarkTheme.primaryColor),
                          ),
                        ),
                      ),
                    if (!isCancelled && !isDeliveredOrCompleted)
                      const SizedBox(width: 12),
                    if (isPending)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _cancelOrder(order['id']),
                          icon: const Icon(Icons.cancel),
                          label: const Text('Cancel'),
                          style: OutlinedButton.styleFrom(foregroundColor: DarkTheme.errorColor),
                        ),
                      ),
                    if (isDeliveredOrCompleted)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _reorder(orderItems),
                          icon: const Icon(Icons.repeat),
                          label: const Text('Reorder'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DarkTheme.primaryColor,
                          ),
                        ),
                      ),
                    if (status == 'delivered')
                      const SizedBox(width: 12),
                    if (status == 'delivered')
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _rateOrder(order),
                          icon: const Icon(Icons.star, size: 18),
                          label: const Text('Rate & Review'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DarkTheme.primaryColor,
                          ),
                        ),
                      ),
                  ],
                ),
                if (order['history'] != null && (order['history'] as List).isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Status History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 8),
                  ...(order['history'] as List).map((history) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, size: 12, color: _getStatusColor(history['status'])),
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