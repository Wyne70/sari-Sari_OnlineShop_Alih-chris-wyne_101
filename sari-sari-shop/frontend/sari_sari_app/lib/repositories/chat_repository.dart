import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

/// Lightweight repository used by the chat list screen.
///
/// Note: The app currently stores chat data in SQLite table `chat_messages`.
class ChatRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  /// Returns chat rooms for the given user.
  ///
  /// The schema in this project doesn’t have a separate `chat_rooms` table;
  /// we infer “rooms” by grouping messages by the counterpart.
  Future<List<Map<String, dynamic>>> getUserChatRooms(
    String userId,
    String role,
  ) async {
    final db = await _dbHelper.database;

    // We want all messages where the user is either sender or receiver.
    final List<Map<String, dynamic>> messages = await db.query(
      'chat_messages',
      where: 'user_id = ? OR shop_id = ?',
      whereArgs: [userId, userId],
      orderBy: 'created_at DESC',
    );

    // Group by the “other” party.
    final Map<String, Map<String, dynamic>> roomMap = {};

    for (final msg in messages) {
      final String? otherId = (msg['user_id']?.toString() == userId)
          ? msg['shop_id']?.toString()
          : msg['user_id']?.toString();

      if (otherId == null || otherId.isEmpty) continue;

      roomMap.putIfAbsent(otherId, () {
        return {
          'id': msg['chat_room_id']?.toString() ?? otherId,
          'shop_id': otherId,
          'shop_name': otherId == 'owner' ? 'Store Owner' : otherId,
          'last_message': msg['message']?.toString(),
          'last_message_time': msg['created_at']?.toString(),
          // Keep both counters keys used across UI.
          'unread_count_owner': 0,
          'unread_count_customer': 0,
        };
      });

      // Update last message/time with the latest row encountered.
      roomMap[otherId]!['last_message'] = msg['message']?.toString();
      roomMap[otherId]!['last_message_time'] = msg['created_at']?.toString();

      // Unread counting: consider messages where receiver is the owner.
      final String? receiverId = msg['receiver_id']?.toString();
      final int isFromUser = (msg['is_from_user'] as num?)?.toInt() ?? 0;
      final int isRead = (msg['is_read'] as num?)?.toInt() ?? 0;

      if (receiverId == userId && isFromUser == 0 && isRead == 0) {
        // sender is customer; receiver is owner
        roomMap[otherId]!['unread_count_owner'] =
            (roomMap[otherId]!['unread_count_owner'] as int) + 1;
      }
      if (receiverId == userId && isFromUser == 1 && isRead == 0) {
        // sender is owner; receiver is customer
        roomMap[otherId]!['unread_count_customer'] =
            (roomMap[otherId]!['unread_count_customer'] as int) + 1;
      }
    }

    // Sort by last message time (descending).
    final rooms = roomMap.values.toList();
    rooms.sort((a, b) {
      final at = DateTime.tryParse(a['last_message_time']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final bt = DateTime.tryParse(b['last_message_time']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return bt.compareTo(at);
    });

    return rooms;
  }

  /// Kept for completeness; not used by the updated owner chat list.
  Future<List<Map<String, dynamic>>> getChatMessages(
    String userId,
    String shopId,
  ) async {
    final db = await _dbHelper.database;
    return await db.query(
      'chat_messages',
      where: '(user_id = ? AND shop_id = ?) OR (user_id = ? AND shop_id = ?)',
      whereArgs: [userId, shopId, shopId, userId],
      orderBy: 'created_at ASC',
    );
  }
}
