// lib/screens/customer/order_tracking_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';

class OrderTrackingScreen extends StatefulWidget {
  final String orderId;
  final String orderNumber;
  
  const OrderTrackingScreen({
    super.key,
    required this.orderId,
    required this.orderNumber,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  Map<String, dynamic>? _order;
  List<Map<String, dynamic>> _statusHistory = [];
  bool _isLoading = true;
  String _currentStatus = 'pending';
  
  final List<String> _statusFlow = [
    'pending',
    'accepted', 
    'preparing',
    'packed',
    'out_for_delivery',
    'delivered',
    'completed',
  ];
  
  final Map<String, String> _statusIcons = {
    'pending': '🕐',
    'accepted': '✅',
    'preparing': '🔧',
    'packed': '📦',
    'out_for_delivery': '🚚',
    'delivered': '🏠',
    'completed': '⭐',
  };
  
  final Map<String, String> _statusMessages = {
    'pending': 'Order has been placed and waiting for owner confirmation',
    'accepted': 'Owner has accepted your order and will start preparing',
    'preparing': 'Your order is being prepared',
    'packed': 'Your order has been packed and ready for delivery',
    'out_for_delivery': 'Your order is on the way!',
    'delivered': 'Order has been delivered to your address',
    'completed': 'Thank you for shopping with us!',
  };

  @override
  void initState() {
    super.initState();
    _loadOrderData();
  }

  Future<void> _loadOrderData() async {
    setState(() => _isLoading = true);
    
    try {
      _order = await DatabaseHelper.instance.getOrder(widget.orderId);
      _statusHistory = await DatabaseHelper.instance.getOrderStatusHistory(widget.orderId);
      _currentStatus = _order?['status'] ?? 'pending';
    } catch (e) {
      print('Error loading order: $e');
    }
    
    setState(() => _isLoading = false);
  }

  int _getCurrentStep() {
    return _statusFlow.indexOf(_currentStatus);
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
      case 'completed': return 'Completed';
      case 'delivered': return 'Delivered';
      case 'out_for_delivery': return 'Out for Delivery';
      case 'packed': return 'Packed';
      case 'preparing': return 'Preparing';
      case 'accepted': return 'Accepted';
      case 'pending': return 'Pending';
      case 'cancelled': return 'Cancelled';
      default: return status;
    }
  }

  Future<void> _confirmReceipt() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Receipt'),
        content: const Text('Have you received your order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not Yet'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: DarkTheme.successColor,
            ),
            child: const Text('Yes, Received'),
          ),
        ],
      ),
    );
    
    if (confirm == true) {
      await DatabaseHelper.instance.updateOrderStatus(widget.orderId, 'completed');
      await DatabaseHelper.instance.addOrderStatusHistory({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'order_id': widget.orderId,
        'status': 'completed',
        'note': 'Customer confirmed receipt',
        'created_at': DateTime.now().toIso8601String(),
      });
      
      _loadOrderData();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Thank you for confirming receipt!'),
          backgroundColor: DarkTheme.successColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
    
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: Text('Order #${widget.orderNumber.length > 8 ? widget.orderNumber.substring(0, 8) : widget.orderNumber}'),
        backgroundColor: DarkTheme.surfaceColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Status Timeline
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Order Status',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 120,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _statusFlow.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final status = _statusFlow[index];
                                final isCompleted = index <= _getCurrentStep();
                                final isCurrent = index == _getCurrentStep();
                                
                                return Column(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isCompleted
                                            ? DarkTheme.primaryColor
                                            : DarkTheme.surfaceColor,
                                        border: Border.all(
                                          color: isCompleted
                                              ? DarkTheme.primaryColor
                                              : DarkTheme.cardBorder,
                                          width: 2,
                                        ),
                                      ),
                                      child: Center(
                                        child: isCompleted
                                            ? Icon(
                                                index < _getCurrentStep()
                                                    ? Icons.check
                                                    : Icons.hourglass_empty,
                                                color: Colors.black,
                                                size: 24,
                                              )
                                            : Text(
                                                _statusIcons[status] ?? '📦',
                                                style: const TextStyle(fontSize: 20),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _getStatusText(status),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                                        color: isCurrent
                                            ? DarkTheme.primaryColor
                                            : DarkTheme.textSecondary,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: DarkTheme.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: DarkTheme.primaryColor,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _statusMessages[_currentStatus] ?? 'Order is being processed',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Order Details
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Order Details',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          
                          // Items
                          const Text(
                            'Items',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          ...(_order?['items'] as List<dynamic>? ?? []).map((item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${item['quantity']}x ${item['product_name']}'),
                                Text(currencyFormat.format(item['price'] * item['quantity'])),
                              ],
                            ),
                          )),
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                currencyFormat.format(_order?['total_price'] ?? 0),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: DarkTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Delivery Info
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: DarkTheme.surfaceColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Delivery Information',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                Text('Address: ${_order?['shipping_address'] ?? 'N/A'}'),
                                Text('Payment: ${_order?['payment_method'] ?? 'COD'}'),
                                Text(
                                  'Placed on: ${DateFormat('MMM dd, yyyy hh:mm a').format(DateTime.parse(_order?['created_at'] ?? DateTime.now().toIso8601String()))}',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Status History
                  if (_statusHistory.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Status History',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ..._statusHistory.map((history) => ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 12,
                                backgroundColor: _getStatusColor(history['status']).withOpacity(0.2),
                                child: Icon(
                                  Icons.check_circle,
                                  size: 14,
                                  color: _getStatusColor(history['status']),
                                ),
                              ),
                              title: Text(
                                _getStatusText(history['status']),
                                style: const TextStyle(fontSize: 13),
                              ),
                              subtitle: Text(
                                DateFormat('MMM dd, hh:mm a').format(
                                  DateTime.parse(history['created_at'])
                                ),
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: history['note'] != null
                                  ? Icon(Icons.note, size: 16, color: DarkTheme.textSecondary)
                                  : null,
                            )),
                          ],
                        ),
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 16),
                  
                  // Action Button
                  if (_currentStatus == 'delivered')
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _confirmReceipt,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Confirm Receipt'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: DarkTheme.successColor,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}