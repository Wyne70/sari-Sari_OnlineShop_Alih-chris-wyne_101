import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = true;

  final NumberFormat currencyFormat =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final orders = await DatabaseHelper.instance.getAllOrders();

      for (int i = 0; i < orders.length; i++) {
        final orderId = orders[i]['id']?.toString();
        if (orderId == null || orderId.isEmpty) continue;

        orders[i]['items'] =
            await DatabaseHelper.instance.getOrderItems(orderId);
        orders[i]['history'] =
            await DatabaseHelper.instance.getOrderStatusHistory(orderId);

        // These columns don't exist in current SQLite schema.
        orders[i]['customer_name'] ??= 'Customer';
        orders[i]['shipping_address'] ??= 'Store Pickup';
        orders[i]['payment_method'] ??= 'COD';
      }

      if (!mounted) return;
      _orders = orders;
    } catch (_) {
      if (!mounted) return;
      _orders = [];
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Order Status'),
        content: Text('Change order status to "${_getStatusText(newStatus)}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.updateOrderStatus(orderId, newStatus);
      await DatabaseHelper.instance.addOrderStatusHistory({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'order_id': orderId,
        'status': newStatus,
        'note': 'Order status updated by owner',
        'created_at': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;
      await _loadOrders();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order status updated to ${_getStatusText(newStatus)}'),
          backgroundColor: DarkTheme.successColor,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update order status')),
      );
    }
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

  String _formatOrderNumber(Map<String, dynamic> order) {
    final raw = (order['order_number'] ?? order['id'])?.toString() ?? '';
    if (raw.isEmpty) return '—';
    return raw.length <= 8 ? raw : raw.substring(0, 8);
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Orders'),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadOrders,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_bag,
                          size: 64, color: DarkTheme.textSecondary),
                      const SizedBox(height: 16),
                      Text('No orders yet',
                          style: TextStyle(color: DarkTheme.textSecondary)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadOrders,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _orders.length,
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      final orderItems =
                          (order['items'] as List<dynamic>? ?? []).cast<Map>();
                      final status = order['status']?.toString() ?? 'pending';

                      final nextStatuses = <String, List<String>>{
                        'pending': ['accepted'],
                        'accepted': ['preparing'],
                        'preparing': ['packed'],
                        'packed': ['out_for_delivery'],
                        'out_for_delivery': ['delivered'],
                        'delivered': ['completed'],
                      };

                      final availableStatuses = nextStatuses[status] ?? [];
                      final canUpdate =
                          status != 'completed' && status != 'cancelled';

                      final history = order['history'];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: ExpansionTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                _getStatusColor(status).withOpacity(0.1),
                            child: Icon(Icons.receipt,
                                color: _getStatusColor(status)),
                          ),
                          title: Text(
                            'Order #${_formatOrderNumber(order)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currencyFormat
                                    .format(_toDouble(order['total_price'])),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color:
                                      _getStatusColor(status).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _getStatusText(status),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _getStatusColor(status),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          trailing: canUpdate && availableStatuses.isNotEmpty
                              ? PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert),
                                  onSelected: (value) => _updateOrderStatus(
                                      order['id'].toString(), value),
                                  itemBuilder: (context) => [
                                    for (final next in availableStatuses)
                                      PopupMenuItem(
                                        value: next,
                                        child: Text(
                                          'Mark as ${_getStatusText(next)}',
                                        ),
                                      ),
                                  ],
                                )
                              : null,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: DarkTheme.surfaceColor,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('Customer Details',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text(
                                            'Name: ${order['customer_name'] ?? 'Customer'}'),
                                        Text(
                                            'Address: ${order['shipping_address'] ?? 'Store Pickup'}'),
                                        Text(
                                            'Payment: ${order['payment_method'] ?? 'COD'}'),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text('Order Items',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 8),
                                  ...orderItems.map((item) {
                                    final qty = item['quantity'] ?? 0;
                                    final price = _toDouble(item['price']);
                                    final quantity = qty is num
                                        ? qty.toInt()
                                        : int.tryParse(qty.toString()) ?? 0;

                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '${quantity}x ${item['product_name'] ?? item['product_id'] ?? ''}',
                                          ),
                                          Text(
                                            currencyFormat
                                                .format(price * quantity),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                  const Divider(),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Total',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      Text(
                                        currencyFormat.format(
                                            _toDouble(order['total_price'])),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),

                                  // Status history
                                  if (history is List &&
                                      history.isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    const Text('Status History',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 8),
                                    ...history.map((h) {
                                      final s = h is Map
                                          ? (h['status']?.toString() ??
                                              'pending')
                                          : 'pending';
                                      final createdAt = h is Map
                                          ? h['created_at']?.toString()
                                          : null;
                                      final dt = createdAt == null
                                          ? null
                                          : DateTime.tryParse(createdAt);
                                      final formatted = dt == null
                                          ? ''
                                          : DateFormat('MMM dd, hh:mm a')
                                              .format(dt);

                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 2),
                                        child: Row(
                                          children: [
                                            Icon(Icons.check_circle,
                                                size: 12,
                                                color: _getStatusColor(s)),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                '${_getStatusText(s)}${formatted.isEmpty ? '' : ' - $formatted'}',
                                                style: const TextStyle(
                                                    fontSize: 11),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
