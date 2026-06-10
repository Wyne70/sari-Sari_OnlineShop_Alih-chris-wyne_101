// lib/providers/chat_provider.dart
import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class ChatProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _conversations = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _currentUserId;
  int _unreadCount = 0;
  
  List<Map<String, dynamic>> get messages => _messages;
  List<Map<String, dynamic>> get conversations => _conversations;
  bool get isLoading => _isLoading;
  int get unreadCount => _unreadCount;
  String get userId => _currentUserId ?? '';
  
  void setUserId(String userId) {
    if (_disposed) return;
    if (_currentUserId != userId) {
      _currentUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && _currentUserId != null) {
          loadConversations();
          loadUnreadCount();
        }
      });
    }
  }
  
  Future<void> loadConversations() async {
    if (_disposed || _currentUserId == null) return;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      final db = await DatabaseHelper.instance.database;
      final List<Map<String, dynamic>> messages = await db.query(
        'chat_messages',
        where: 'user_id = ? OR shop_id = ?',
        whereArgs: [_currentUserId, _currentUserId],
        orderBy: 'created_at DESC',
      );
      
      final Map<String, Map<String, dynamic>> conversationMap = {};
      for (var msg in messages) {
        final otherIdObj = msg['user_id'] == _currentUserId ? msg['shop_id'] : msg['user_id'];
        final String otherId = otherIdObj?.toString() ?? '';
        
        if (otherId.isNotEmpty) {
          if (!conversationMap.containsKey(otherId)) {
            conversationMap[otherId] = {
              'other_id': otherId,
              'other_name': otherId == 'owner' ? 'Store Owner' : otherId,
              'last_message': msg['message'].toString(),
              'last_time': msg['created_at'].toString(),
              'unread_count': (msg['is_from_user'] == 0 && msg['is_read'] == 0) ? 1 : 0,
            };
          }
        }
      }
      
      _conversations = conversationMap.values.toList();
      _conversations.sort((a, b) => b['last_time'].compareTo(a['last_time']));
      print('✅ Loaded ${_conversations.length} conversations');
    } catch (e) {
      print('❌ Error loading conversations: $e');
    }
    
    _isLoading = false;
    _safeNotify();
  }
  
  Future<void> loadUnreadCount() async {
    if (_disposed || _currentUserId == null) return;
    
    try {
      final db = await DatabaseHelper.instance.database;
      final List<Map<String, dynamic>> result = await db.query(
        'chat_messages',
        where: 'shop_id = ? AND is_from_user = ? AND is_read = ?',
        whereArgs: [_currentUserId, 0, 0],
      );
      _unreadCount = result.length;
      print('📬 Unread messages: $_unreadCount');
      _safeNotify();
    } catch (e) {
      print('❌ Error loading unread count: $e');
    }
  }
  
  Future<void> sendMessage(String toId, String message) async {
    if (_disposed || _currentUserId == null) return;
    
    try {
      final db = await DatabaseHelper.instance.database;
      final messageId = DateTime.now().millisecondsSinceEpoch.toString();
      
      await db.insert('chat_messages', {
        'id': messageId,
        'user_id': _currentUserId,
        'shop_id': toId,
        'message': message,
        'is_from_user': 1,
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
      
      print('✅ Message sent to $toId');
      await loadConversations();
      await loadUnreadCount();
    } catch (e) {
      print('❌ Error sending message: $e');
    }
  }
  
  Future<void> markMessagesAsRead(String otherUserId) async {
    if (_disposed || _currentUserId == null) return;
    
    try {
      final db = await DatabaseHelper.instance.database;
      await db.update(
        'chat_messages',
        {'is_read': 1},
        where: 'user_id = ? AND shop_id = ? AND is_from_user = ? AND is_read = ?',
        whereArgs: [otherUserId, _currentUserId, 0, 0],
      );
      
      await loadUnreadCount();
    } catch (e) {
      print('❌ Error marking messages as read: $e');
    }
  }
  
  Future<List<Map<String, dynamic>>> getMessagesWith(String otherUserId) async {
    if (_disposed || _currentUserId == null) return [];
    
    try {
      final db = await DatabaseHelper.instance.database;
      final List<Map<String, dynamic>> messages = await db.query(
        'chat_messages',
        where: '(user_id = ? AND shop_id = ?) OR (user_id = ? AND shop_id = ?)',
        whereArgs: [_currentUserId, otherUserId, otherUserId, _currentUserId],
        orderBy: 'created_at ASC',
      );
      
      return messages;
    } catch (e) {
      print('❌ Error getting messages: $e');
      return [];
    }
  }
  
  void clearAll() {
    if (_disposed) return;
    _messages.clear();
    _conversations.clear();
    _unreadCount = 0;
    _safeNotify();
    print('🗑️ Chat cleared');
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
    _messages.clear();
    _conversations.clear();
    _currentUserId = null;
    super.dispose();
  }
}