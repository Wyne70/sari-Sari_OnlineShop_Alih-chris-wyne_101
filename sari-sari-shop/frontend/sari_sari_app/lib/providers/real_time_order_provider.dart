// lib/providers/real_time_order_provider.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../database/database_helper.dart';

class RealTimeOrderProvider extends ChangeNotifier {
  final NotificationService _notificationService = NotificationService();
  Timer? _pollingTimer;
  List<Map<String, dynamic>> _orders = [];
  Map<String, bool> _processedOrders = {};
  
  List<Map<String, dynamic>> get orders => _orders;
  
  void startRealTimeUpdates(String userId) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _checkForUpdates(userId);
    });
  }
  
  void stopRealTimeUpdates() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }
  
  Future<void> _checkForUpdates(String userId) async {
    final latestOrders = await DatabaseHelper.instance.getOrders(userId);
    
    for (var order in latestOrders) {
      final orderId = order['id'];
      final status = order['status'];
      
      // Check if this is a new status update
      final existingOrder = _orders.firstWhere(
        (o) => o['id'] == orderId,
        orElse: () => {},
      );
      
      if (existingOrder.isNotEmpty && existingOrder['status'] != status) {
        // Status changed - send notification
        await _notificationService.sendOrderStatusUpdate(
          orderId: orderId,
          customerId: userId,
          ownerId: order['owner_id'] ?? '',
          oldStatus: existingOrder['status'],
          newStatus: status,
        );
      }
    }
    
    _orders = latestOrders;
    notifyListeners();
  }
  
  @override
  void dispose() {
    stopRealTimeUpdates();
    super.dispose();
  }
}