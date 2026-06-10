

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';

class ChatScreen extends StatefulWidget {
  final String? shopId;
  final String? shopName;
  
  const ChatScreen({super.key, this.shopId, this.shopName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  String? _currentShopId;
  String? _currentShopName;
  
  @override
  void initState() {
    super.initState();
    _currentShopId = widget.shopId ?? 'owner';
    _currentShopName = widget.shopName ?? 'Store Owner';
    _loadMessages();
  }
  
  Future<void> _loadMessages() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.currentUser?['id'];
    if (userId != null) {
      final db = await DatabaseHelper.instance.database;
      final messages = await db.query(
        'chat_messages',
        where: 'user_id = ? AND shop_id = ?',
        whereArgs: [userId, _currentShopId],
        orderBy: 'created_at ASC',
      );
      setState(() {
        _messages = messages;
        _isLoading = false;
      });
      
      // Mark messages as read
      await db.update(
        'chat_messages',
        {'is_read': 1},
        where: 'user_id = ? AND shop_id = ? AND is_from_user = ?',
        whereArgs: [userId, _currentShopId, 0],
      );
    }
  }
  
  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.currentUser?['id'];
    
    if (userId != null) {
      final message = {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'user_id': userId,
        'shop_id': _currentShopId,
        'message': _messageController.text,
        'is_from_user': 1,
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
      };
      
      final db = await DatabaseHelper.instance.database;
      await db.insert('chat_messages', message);
      _messageController.clear();
      await _loadMessages();
      
      // Scroll to bottom
      // Auto-reply would be handled by owner
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: Text('Chat with $_currentShopName'),
        backgroundColor: DarkTheme.surfaceColor,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_bubble_outline, size: 64, color: DarkTheme.textSecondary),
                            const SizedBox(height: 16),
                            Text('No messages yet', style: TextStyle(color: DarkTheme.textSecondary)),
                            const SizedBox(height: 8),
                            Text('Send a message to the store owner', style: TextStyle(color: DarkTheme.textSecondary, fontSize: 12)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isFromUser = message['is_from_user'] == 1;
                          return Align(
                            alignment: isFromUser ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: isFromUser ? DarkTheme.primaryColor.withOpacity(0.2) : DarkTheme.surfaceColor,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                crossAxisAlignment: isFromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                children: [
                                  Text(message['message'], style: const TextStyle(color: Colors.white)),
                                  const SizedBox(height: 4),
                                  Text(
                                    DateFormat('HH:mm').format(DateTime.parse(message['created_at'])),
                                    style: TextStyle(fontSize: 10, color: DarkTheme.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DarkTheme.surfaceColor,
              border: Border(top: BorderSide(color: DarkTheme.cardBorder)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Type your message...',
                      hintStyle: TextStyle(color: DarkTheme.textSecondary),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: DarkTheme.backgroundColor,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: DarkTheme.primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.black),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}