// lib/providers/notification_provider.dart
import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class NotificationProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _userId;
  
  List<Map<String, dynamic>> get notifications => _notifications;
  bool get isLoading => _isLoading;
  int get unreadCount => _notifications.where((n) => n['is_read'] == 0).length;
  
  void setUserId(String userId) {
    if (_disposed) return;
    if (_userId != userId) {
      _userId = userId;
      // Use addPostFrameCallback to avoid calling during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && _userId != null) {
          loadNotifications();
        }
      });
    }
  }
  
  Future<void> loadNotifications() async {
    if (_disposed || _userId == null) return;
    
    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }
    
    try {
      final notifications = await DatabaseHelper.instance.getNotifications(_userId!);
      if (!_disposed) {
        _notifications = notifications;
        print('✅ Loaded ${_notifications.length} notifications');
      }
    } catch (e) {
      print('❌ Error loading notifications: $e');
      if (!_disposed) {
        _loadSampleNotifications();
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }
  
  void _loadSampleNotifications() {
    _notifications = [
      {
        'id': '1',
        'title': 'Welcome to SariSari Shop!',
        'message': 'Start exploring our products and enjoy shopping.',
        'is_read': 0,
        'created_at': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        'type': 'info',
      },
      {
        'id': '2',
        'title': 'New Products Added',
        'message': 'Check out our latest arrivals in the store!',
        'is_read': 0,
        'created_at': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
        'type': 'promo',
      },
    ];
  }
  
  Future<void> addNotification(String title, String message, {String type = 'info'}) async {
    if (_disposed || _userId == null) return;
    
    final notification = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'user_id': _userId,
      'title': title,
      'message': message,
      'type': type,
      'is_read': 0,
      'created_at': DateTime.now().toIso8601String(),
    };
    
    try {
      await DatabaseHelper.instance.addNotification(notification);
    } catch (e) {
      print('Error saving notification: $e');
    }
    
    if (!_disposed) {
      _notifications.insert(0, notification);
      _safeNotify();
    }
  }
  
  Future<void> markAsRead(String id) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.markNotificationAsRead(id);
    } catch (e) {
      print('Error marking as read: $e');
    }
    
    if (!_disposed) {
      final index = _notifications.indexWhere((n) => n['id'] == id);
      if (index != -1) {
        _notifications[index]['is_read'] = 1;
        _safeNotify();
      }
    }
  }
  
  Future<void> markAllAsRead() async {
    if (_disposed || _userId == null) return;
    
    try {
      await DatabaseHelper.instance.markAllNotificationsAsRead(_userId!);
    } catch (e) {
      print('Error marking all as read: $e');
    }
    
    if (!_disposed) {
      for (var notification in _notifications) {
        notification['is_read'] = 1;
      }
      _safeNotify();
    }
  }
  
  Future<void> clearAll() async {
    if (_disposed || _userId == null) return;
    
    for (var notification in _notifications) {
      try {
        await DatabaseHelper.instance.deleteNotification(notification['id']);
      } catch (e) {
        print('Error deleting notification: $e');
      }
    }
    
    if (!_disposed) {
      _notifications.clear();
      _safeNotify();
      print('🗑️ All notifications cleared');
    }
  }
  
  Future<void> removeNotification(String id) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.deleteNotification(id);
    } catch (e) {
      print('Error deleting notification: $e');
    }
    
    if (!_disposed) {
      _notifications.removeWhere((n) => n['id'] == id);
      _safeNotify();
    }
  }
  
  // Owner broadcast to all customers
  Future<void> sendBroadcast(String title, String message) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.sendBroadcastToAllCustomers(title, message);
      
      // Also add to owner's own notifications
      await addNotification(title, message, type: 'broadcast');
      
      _safeNotify();
    } catch (e) {
      print('Error sending broadcast: $e');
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
    _notifications.clear();
    _userId = null;
    super.dispose();
  }
}