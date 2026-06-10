// lib/screens/customer/messages_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import 'package:provider/provider.dart';
import '../../theme/dark_theme.dart';
import 'chat_screen.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  List<Map<String, dynamic>> _conversations = [];
  bool _isLoading = true;
  
  @override
  void initState() {
    super.initState();
    _loadConversations();
  }
  
  Future<void> _loadConversations() async {
    setState(() => _isLoading = true);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.currentUser?['id'];
    if (userId != null) {
      final db = await DatabaseHelper.instance.database;
      final messages = await db.query(
        'chat_messages',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'created_at DESC',
      );
      
      // Group by shop
      final Map<String, List<Map<String, dynamic>>> grouped = {};
      for (var msg in messages) {
        final shopId = (msg['shop_id'] ?? 'owner').toString();
        if (!grouped.containsKey(shopId)) {
          grouped[shopId] = [];
        }
        grouped[shopId]!.add(msg);
      }
      
      _conversations = grouped.entries.map((entry) {
        final shopId = entry.key;
        final messagesList = entry.value;
        return {
          'shop_id': shopId,
          'shop_name': shopId == 'owner' ? 'Store Owner' : shopId,
          'last_message': messagesList.first['message'],
          'last_message_time': messagesList.first['created_at'],
          'unread_count': messagesList.where((m) => m['is_read'] == 0 && m['is_from_user'] == 0).length,
        };
      }).toList();
    }
    setState(() => _isLoading = false);
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Messages'),
        backgroundColor: DarkTheme.surfaceColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _conversations.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 64, color: DarkTheme.textSecondary),
                      const SizedBox(height: 16),
                      Text('No messages yet', style: TextStyle(color: DarkTheme.textSecondary)),
                      const SizedBox(height: 8),
                      Text('Send a message to the store owner', style: TextStyle(color: DarkTheme.textSecondary)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _conversations.length,
                  itemBuilder: (context, index) {
                    final conv = _conversations[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: DarkTheme.primaryColor.withOpacity(0.2),
                          child: Text(conv['shop_name'][0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                        ),
                        title: Text(conv['shop_name'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                        subtitle: Text(conv['last_message'], maxLines: 1, style: TextStyle(color: DarkTheme.textSecondary)),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(DateFormat('MMM dd').format(DateTime.parse(conv['last_message_time'])), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            if ((conv['unread_count'] as int) > 0)
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                child: Text('${conv['unread_count']}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                              ),
                          ],
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                shopId: conv['shop_id'],
                                shopName: conv['shop_name'],
                              ),
                            ),
                          ).then((_) => _loadConversations());
                        },
                      ),
                    );
                  },
                ),
    );
  }
}