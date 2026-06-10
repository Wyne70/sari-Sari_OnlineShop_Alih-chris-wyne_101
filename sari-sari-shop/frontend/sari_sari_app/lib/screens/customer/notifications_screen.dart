// lib/screens/customer/notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../theme/dark_theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.currentUser?['id'];

      if (userId != null) {
        _notifications = await DatabaseHelper.instance.getNotifications(userId);

        // Update notification provider to clear badge
        final notificationProvider =
            Provider.of<NotificationProvider>(context, listen: false);
        await notificationProvider.markAllAsRead();
      }
    } catch (e) {
      print('Error loading notifications: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(String id) async {
    try {
      await DatabaseHelper.instance.markNotificationAsRead(id);

      // Update local list
      setState(() {
        final index = _notifications.indexWhere((n) => n['id'] == id);
        if (index != -1) {
          _notifications[index]['is_read'] = 1;
        }
      });

      // Update notification provider
      final notificationProvider =
          Provider.of<NotificationProvider>(context, listen: false);
      await notificationProvider.markAsRead(id);
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.currentUser?['id'];

      if (userId != null) {
        await DatabaseHelper.instance.markAllNotificationsAsRead(userId);

        // Update local list
        setState(() {
          for (var notification in _notifications) {
            notification['is_read'] = 1;
          }
        });

        // Update notification provider
        final notificationProvider =
            Provider.of<NotificationProvider>(context, listen: false);
        await notificationProvider.markAllAsRead();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: const Text('Marked as read'),
            backgroundColor: DarkTheme.successColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      print('Error marking all as read: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: const Text('Could not mark all as read'),
          backgroundColor: DarkTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _deleteNotification(String id) async {
    try {
      await DatabaseHelper.instance.deleteNotification(id);

      // Update local list
      setState(() {
        _notifications.removeWhere((n) => n['id'] == id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: const Text('Notification removed'),
          backgroundColor: DarkTheme.successColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      print('Error deleting notification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: const Text('Could not remove notification'),
          backgroundColor: DarkTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _clearAllNotifications() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Notifications'),
        content: const Text(
            'Are you sure you want to clear all notifications? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All',
                style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        for (var notification in _notifications) {
          await DatabaseHelper.instance.deleteNotification(notification['id']);
        }

        setState(() {
          _notifications.clear();
        });

        // Update notification provider
        final notificationProvider =
            Provider.of<NotificationProvider>(context, listen: false);
        await notificationProvider.clearAll();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All notifications cleared'),
            backgroundColor: DarkTheme.successColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (e) {
        print('Error clearing notifications: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to clear notifications'),
            backgroundColor: DarkTheme.errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  IconData _getIcon(String type) {
    switch (type) {
      case 'order':
        return Icons.shopping_bag;
      case 'order_update':
        return Icons.local_shipping;
      case 'message':
        return Icons.message;
      case 'delivery':
        return Icons.delivery_dining;
      case 'promo':
        return Icons.local_offer;
      case 'broadcast':
        return Icons.campaign;
      case 'payment':
        return Icons.payment;
      default:
        return Icons.notifications;
    }
  }

  String _getTypeColor(String type) {
    switch (type) {
      case 'order':
        return '#4CAF50';
      case 'order_update':
        return '#2196F3';
      case 'message':
        return '#9C27B0';
      case 'delivery':
        return '#FF9800';
      case 'promo':
        return '#E91E63';
      case 'broadcast':
        return '#FF6B35';
      case 'payment':
        return '#00BCD4';
      default:
        return '#757575';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: DarkTheme.surfaceColor,
        foregroundColor: Colors.white,
        actions: [
          if (_notifications.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'mark_all_read') {
                  _markAllAsRead();
                } else if (value == 'clear_all') {
                  _clearAllNotifications();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'mark_all_read',
                  child: Row(
                    children: [
                      Icon(Icons.done_all, size: 20),
                      SizedBox(width: 12),
                      Text('Mark all as read'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'clear_all',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep,
                          size: 20, color: DarkTheme.errorColor),
                      SizedBox(width: 12),
                      Text('Clear all',
                          style: TextStyle(color: DarkTheme.errorColor)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_none,
                          size: 64, color: DarkTheme.textSecondary),
                      const SizedBox(height: 16),
                      Text(
                        'No notifications',
                        style: TextStyle(
                            fontSize: 18, color: DarkTheme.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No notifications yet — check back soon.',
                        style: TextStyle(
                            fontSize: 12, color: DarkTheme.textSecondary),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                      final n = _notifications[index];
                      final isRead = n['is_read'] == 1;
                      final formattedDate = DateFormat('MMM dd, hh:mm a')
                          .format(DateTime.parse(n['created_at']));

                      return Dismissible(
                        key: Key(n['id']),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: DarkTheme.errorColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => _deleteNotification(n['id']),
                        child: Card(
                          color: isRead
                              ? DarkTheme.surfaceColor
                              : DarkTheme.primaryColor.withOpacity(0.1),
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: InkWell(
                            onTap: () => _markAsRead(n['id']),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
// Icon
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: DarkTheme.primaryColor
                                          .withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      _getIcon(n['type']),
                                      color: DarkTheme.primaryColor,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Content
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          n['title'],
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: isRead
                                                ? FontWeight.normal
                                                : FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          n['message'],
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: DarkTheme.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          formattedDate,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Unread indicator
                                  if (!isRead)
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: const BoxDecoration(
                                        color: DarkTheme.primaryColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
