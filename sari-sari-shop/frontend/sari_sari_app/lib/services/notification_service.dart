// lib/services/notification_service.dart
import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  // Send order notification
  Future<void> sendOrderNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    required String orderId,
  }) async {
    await DatabaseHelper.instance.addNotification({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'user_id': userId,
      'title': title,
      'message': message,
      'type': type,
      'order_id': orderId,
      'is_read': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // Send order status update
  Future<void> sendOrderStatusUpdate({
    required String orderId,
    required String customerId,
    required String ownerId,
    required String oldStatus,
    required String newStatus,
  }) async {
    // Required customer notifications mapping
    final statusMessages = <String, String>{
      'pending': 'Your order is confirmed and being processed.',
      'accepted': 'Your order has been accepted!',
      'preparing': 'Your order is now being prepared.',
      'packed': 'Your order has been packed.',
      'out_for_delivery': 'Your order is out for delivery.',
      'delivered': 'Your order has been delivered.',
      'completed': 'Your order has been completed. Thank you for shopping!',
      'cancelled': 'Your order has been cancelled.',
      'confirmed': 'Your order has been confirmed.',
    };

    final message = statusMessages[newStatus];
    if (message == null) return;

    await sendOrderNotification(
      userId: customerId,
      title: 'Order Status Update',
      message: message,
      type: 'order_update',
      orderId: orderId,
    );

    // NOTE:
    // Chat-based order updates will be wired once we confirm the chat-room
    // model (customer ↔ owner thread) and implement the correct insertion
    // into chat_messages.

    // Keep parameters referenced to avoid unused warnings.
    // ignore: unused_local_variable
    final _ = ownerId;
    // ignore: unused_local_variable
    final __ = oldStatus;
  }
}
