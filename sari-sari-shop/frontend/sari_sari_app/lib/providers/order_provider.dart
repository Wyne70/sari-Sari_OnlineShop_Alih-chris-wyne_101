// lib/providers/order_provider.dart
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/sync_service.dart';

class OrderProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _currentUserId;
  
  List<Map<String, dynamic>> get orders => _orders;
  bool get isLoading => _isLoading;
  int get orderCount => _orders.length;
  
  // ==================== SET USER ID METHOD ====================
  void setUserId(String userId) {
    if (_disposed) return;
    if (_currentUserId != userId) {
      _currentUserId = userId;
      // Use addPostFrameCallback to avoid calling during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && _currentUserId != null) {
          loadOrders(_currentUserId!);
        }
      });
    }
  }
  
  Future<void> loadOrders(String userId) async {
    if (_disposed) return;
    
    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }
    
    try {
      final orders = await DatabaseHelper.instance.getOrders(userId);
      if (!_disposed) {
        _orders = orders;
        print('✅ Loaded ${_orders.length} orders for user $userId');
      }
    } catch (e) {
      print('❌ Load orders error: $e');
      if (!_disposed) {
        _orders = [];
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }
  
  Future<void> loadAllOrders() async {
    if (_disposed) return;
    
    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }
    
    try {
      final orders = await DatabaseHelper.instance.getAllOrders();
      if (!_disposed) {
        _orders = orders;
        print('✅ Loaded ${_orders.length} total orders');
      }
    } catch (e) {
      print('❌ Load all orders error: $e');
      if (!_disposed) {
        _orders = [];
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }
  
  Future<bool> updateOrderStatus(String orderId, String status) async {
    if (_disposed) return false;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      final result = await DatabaseHelper.instance.updateOrderStatus(orderId, status);
      
      // Add to status history
      if (result > 0) {
        await DatabaseHelper.instance.addOrderStatusHistory({
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'order_id': orderId,
          'status': status,
          'note': 'Order status updated to ${OrderStatus.getDisplayName(status)}',
          'created_at': DateTime.now().toIso8601String(),
        });
        
        // Sync to MongoDB
        if (_currentUserId != null) {
          SyncService().syncOrderItem('update', {
            'order_id': orderId,
            'status': status,
            'user_id': _currentUserId,
            'updated_at': DateTime.now().toIso8601String(),
          });
        }
      }
      
      if (result > 0) {
        if (!_disposed) {
          final index = _orders.indexWhere((o) => o['id'] == orderId);
          if (index != -1) {
            _orders[index]['status'] = status;
          }
        }
        _isLoading = false;
        _safeNotify();
        return true;
      }
      
      _isLoading = false;
      _safeNotify();
      return false;
    } catch (e) {
      print('❌ Update order status error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }
  
  // ==================== CREATE ORDER ====================
  
  Future<bool> createOrder(Map<String, dynamic> orderData) async {
    if (_disposed || _currentUserId == null) return false;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      final orderId = DateTime.now().millisecondsSinceEpoch.toString();
      final orderNumber = 'ORD-${DateTime.now().millisecondsSinceEpoch}';
      
      final order = {
        'id': orderId,
        'order_number': orderNumber,
        'user_id': _currentUserId,
        'total_price': orderData['total_price'],
        'status': OrderStatus.pending,
        'shipping_address': orderData['shipping_address'],
        'payment_method': orderData['payment_method'],
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'is_synced': 0,
      };
      
      // Save to SQLite first (offline-first)
      await DatabaseHelper.instance.insertOrder(order);
      
      // Save order items
      for (var item in orderData['items']) {
        await DatabaseHelper.instance.insertOrderItem({
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'order_id': orderId,
          'product_id': item['product_id'],
          'product_name': item['name'],
          'quantity': item['quantity'],
          'price': item['price'],
          'created_at': DateTime.now().toIso8601String(),
        });
      }
      
      // Add status history
      await DatabaseHelper.instance.addOrderStatusHistory({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'order_id': orderId,
        'status': OrderStatus.pending,
        'note': 'Order created',
        'created_at': DateTime.now().toIso8601String(),
      });
      
      // Queue for sync to MongoDB
      SyncService().syncOrderItem('add', order);
      
      // Reload orders
      await loadOrders(_currentUserId!);
      
      _isLoading = false;
      _safeNotify();
      return true;
    } catch (e) {
      print('❌ Create order error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }
  
  // ==================== ORDER STATUS HELPER METHODS ====================
  
  Future<bool> acceptOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.accepted);
  }
  
  Future<bool> prepareOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.preparing);
  }
  
  Future<bool> packOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.packed);
  }
  
  Future<bool> markOutForDelivery(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.outForDelivery);
  }
  
  Future<bool> markDelivered(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.delivered);
  }
  
  Future<bool> completeOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.completed);
  }
  
  Future<bool> cancelOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.cancelled);
  }
  
  Future<bool> returnOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.returned);
  }
  
  Future<bool> refundOrder(String orderId) async {
    return await updateOrderStatus(orderId, OrderStatus.refunded);
  }
  
  // Get order by ID
  Future<Map<String, dynamic>?> getOrder(String orderId) async {
    try {
      return await DatabaseHelper.instance.getOrder(orderId);
    } catch (e) {
      print('❌ Get order error: $e');
      return null;
    }
  }
  
  // Get order items
  Future<List<Map<String, dynamic>>> getOrderItems(String orderId) async {
    try {
      return await DatabaseHelper.instance.getOrderItems(orderId);
    } catch (e) {
      print('❌ Get order items error: $e');
      return [];
    }
  }
  
  // Get order status history
  Future<List<Map<String, dynamic>>> getOrderStatusHistory(String orderId) async {
    try {
      return await DatabaseHelper.instance.getOrderStatusHistory(orderId);
    } catch (e) {
      print('❌ Get order status history error: $e');
      return [];
    }
  }
  
  // Get orders by status
  List<Map<String, dynamic>> getOrdersByStatus(String status) {
    if (_disposed) return [];
    return _orders.where((order) => order['status'] == status).toList();
  }
  
  // Get pending orders
  List<Map<String, dynamic>> get pendingOrders {
    if (_disposed) return [];
    return _orders.where((order) => order['status'] == OrderStatus.pending).toList();
  }
  
  // Get active orders (not completed or cancelled)
  List<Map<String, dynamic>> get activeOrders {
    if (_disposed) return [];
    return _orders.where((order) => 
      order['status'] != OrderStatus.completed && 
      order['status'] != OrderStatus.cancelled &&
      order['status'] != OrderStatus.returned &&
      order['status'] != OrderStatus.refunded
    ).toList();
  }
  
  // Get completed orders
  List<Map<String, dynamic>> get completedOrders {
    if (_disposed) return [];
    return _orders.where((order) => 
      order['status'] == OrderStatus.delivered || 
      order['status'] == OrderStatus.completed
    ).toList();
  }
  
  // Get cancelled orders
  List<Map<String, dynamic>> get cancelledOrders {
    if (_disposed) return [];
    return _orders.where((order) => 
      order['status'] == OrderStatus.cancelled || 
      order['status'] == OrderStatus.returned ||
      order['status'] == OrderStatus.refunded
    ).toList();
  }

  // ==================== CLEAR ORDERS METHOD ====================
  void clearOrders() {
    if (_disposed) return;
    _orders.clear();
    _safeNotify();
    print('🗑️ Orders cleared');
  }
  
  // Check if order can be cancelled
  bool canCancelOrder(String status) {
    return status == OrderStatus.pending || status == OrderStatus.accepted;
  }
  
  // Check if order can be rated
  bool canRateOrder(String status) {
    return status == OrderStatus.delivered && status != OrderStatus.completed;
  }
  
  // Get next available status
  String? getNextStatus(String currentStatus) {
    final statuses = OrderStatus.allStatuses;
    final currentIndex = statuses.indexOf(currentStatus);
    if (currentIndex >= 0 && currentIndex < statuses.length - 1) {
      return statuses[currentIndex + 1];
    }
    return null;
  }
  
  // Get previous status
  String? getPreviousStatus(String currentStatus) {
    final statuses = OrderStatus.allStatuses;
    final currentIndex = statuses.indexOf(currentStatus);
    if (currentIndex > 0) {
      return statuses[currentIndex - 1];
    }
    return null;
  }
  
  // Get available owner actions based on current status
  List<Map<String, dynamic>> getOwnerActions(String currentStatus) {
    switch (currentStatus) {
      case OrderStatus.pending:
        return [
          {'action': 'acceptOrder', 'label': 'Accept Order', 'status': OrderStatus.accepted, 'icon': Icons.check_circle, 'color': Colors.green},
          {'action': 'cancelOrder', 'label': 'Cancel Order', 'status': OrderStatus.cancelled, 'isDestructive': true, 'icon': Icons.cancel, 'color': Colors.red},
        ];
      case OrderStatus.accepted:
        return [
          {'action': 'prepareOrder', 'label': 'Start Preparing', 'status': OrderStatus.preparing, 'icon': Icons.kitchen, 'color': Colors.orange},
          {'action': 'cancelOrder', 'label': 'Cancel Order', 'status': OrderStatus.cancelled, 'isDestructive': true, 'icon': Icons.cancel, 'color': Colors.red},
        ];
      case OrderStatus.preparing:
        return [
          {'action': 'packOrder', 'label': 'Mark as Packed', 'status': OrderStatus.packed, 'icon': Icons.inventory, 'color': Colors.blue},
        ];
      case OrderStatus.packed:
        return [
          {'action': 'markOutForDelivery', 'label': 'Out for Delivery', 'status': OrderStatus.outForDelivery, 'icon': Icons.local_shipping, 'color': Colors.purple},
        ];
      case OrderStatus.outForDelivery:
        return [
          {'action': 'markDelivered', 'label': 'Mark as Delivered', 'status': OrderStatus.delivered, 'icon': Icons.check_circle, 'color': Colors.green},
        ];
      case OrderStatus.delivered:
        return [
          {'action': 'completeOrder', 'label': 'Complete Order', 'status': OrderStatus.completed, 'icon': Icons.done_all, 'color': Colors.green},
          {'action': 'returnOrder', 'label': 'Return Order', 'status': OrderStatus.returned, 'isDestructive': true, 'icon': Icons.assignment_return, 'color': Colors.orange},
        ];
      default:
        return [];
    }
  }
  
  // Get available customer actions
  List<Map<String, dynamic>> getCustomerActions(String currentStatus) {
    switch (currentStatus) {
      case OrderStatus.pending:
        return [
          {'action': 'cancelOrder', 'label': 'Cancel Order', 'status': OrderStatus.cancelled, 'isDestructive': true, 'icon': Icons.cancel, 'color': Colors.red},
        ];
      case OrderStatus.delivered:
        return [
          {'action': 'completeOrder', 'label': 'Confirm Receipt', 'status': OrderStatus.completed, 'icon': Icons.check_circle, 'color': Colors.green},
          {'action': 'rateOrder', 'label': 'Rate & Review', 'status': null, 'isNavigation': true, 'icon': Icons.star, 'color': Colors.amber},
        ];
      default:
        return [];
    }
  }
  
  // Get order status color
  Color getStatusColor(String status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.accepted:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.cyan;
      case OrderStatus.packed:
        return Colors.indigo;
      case OrderStatus.outForDelivery:
        return Colors.purple;
      case OrderStatus.delivered:
        return Colors.green;
      case OrderStatus.completed:
        return Colors.teal;
      case OrderStatus.cancelled:
        return Colors.red;
      case OrderStatus.returned:
        return Colors.deepOrange;
      case OrderStatus.refunded:
        return Colors.brown;
      default:
        return Colors.grey;
    }
  }
  
  // Get order status icon
  IconData getStatusIcon(String status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.pending;
      case OrderStatus.accepted:
        return Icons.check_circle_outline;
      case OrderStatus.preparing:
        return Icons.kitchen;
      case OrderStatus.packed:
        return Icons.inventory;
      case OrderStatus.outForDelivery:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.check_circle;
      case OrderStatus.completed:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
      case OrderStatus.returned:
        return Icons.assignment_return;
      case OrderStatus.refunded:
        return Icons.money_off;
      default:
        return Icons.shopping_bag;
    }
  }
  
  // Format date
  String formatOrderDate(String dateTimeString) {
    try {
      final dateTime = DateTime.parse(dateTimeString);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inDays > 7) {
        return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
      } else if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return dateTimeString;
    }
  }
  
  void _safeNotify() {
    if (!_disposed && hasListeners) {
      try { 
        notifyListeners(); 
      } catch (e) {
        print('Error notifying listeners: $e');
      }
    }
  }
  
  @override
  void dispose() {
    _disposed = true;
    _orders.clear();
    _currentUserId = null;
    super.dispose();
  }
}