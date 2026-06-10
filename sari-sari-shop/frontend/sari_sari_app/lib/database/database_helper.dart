import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import '../services/mongodb_service.dart';

class OrderStatus {
  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String preparing = 'preparing';
  static const String packed = 'packed';
  static const String outForDelivery = 'out_for_delivery';
  static const String delivered = 'delivered';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';
  static const String returned = 'returned';
  static const String refunded = 'refunded';

  static List<String> get allStatuses => [
        pending,
        accepted,
        preparing,
        packed,
        outForDelivery,
        delivered,
        completed,
        cancelled,
        returned,
        refunded
      ];

  static String getDisplayName(String status) {
    switch (status) {
      case pending:
        return 'Pending';
      case accepted:
        return 'Accepted';
      case preparing:
        return 'Preparing';
      case packed:
        return 'Packed';
      case outForDelivery:
        return 'Out for Delivery';
      case delivered:
        return 'Delivered';
      case completed:
        return 'Completed';
      case cancelled:
        return 'Cancelled';
      case returned:
        return 'Returned';
      case refunded:
        return 'Refunded';
      default:
        return status;
    }
  }
}

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  late MongoDBService _mongoService;
  bool _isMongoConnected = false;

  DatabaseHelper._init() {
    if (!kIsWeb &&
        (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _mongoService = MongoDBService();
    _initMongoConnection();
  }

  bool _isReadOnlyError(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('unsupported operation') && s.contains('read-only') ||
        s.contains('read-only') ||
        s.contains('readonly');
  }

  Future<void> _reopenDatabase({bool forceFallback = false}) async {
    try {
      if (_database != null) {
        await _database!.close();
      }
    } catch (_) {}

    _database = null;

    // Force a new open. If forceFallback is true, _initDB will hit its
    // fallback logic (temp directory) on errors.
    await _initDB('sari_sari.db');

    if (forceFallback && _database == null) {
      throw Exception('Failed to reopen SQLite database');
    }
  }

  Future<T> _withWriteRetry<T>(Future<T> Function(Database db) op) async {
    final db = await database;
    try {
      return await op(db);
    } catch (e) {
      if (_isReadOnlyError(e)) {
        print('⚠️ SQLite opened as read-only. Reopening...');
        await _reopenDatabase(forceFallback: true);
        final retryDb = await database;
        return await op(retryDb);
      }
      rethrow;
    }
  }

  Future<void> _initMongoConnection() async {
    try {
      _isMongoConnected = await _mongoService.connect();
      if (_isMongoConnected) {
        print('✅ MongoDB Atlas connected');
        await syncAllPendingData();
      }
    } catch (e) {
      print('❌ MongoDB connection failed: $e');
      _isMongoConnected = false;
    }
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('sari_sari.db');
    return _database!;
  }

  // ==================== FIXED: UPDATED _initDB METHOD ====================
  Future<Database> _initDB(String filePath) async {
    try {
      // Use application documents directory which is always writable
      final Directory documentsDirectory =
          await getApplicationDocumentsDirectory();
      final String dbPath = join(documentsDirectory.path, filePath);
      print('📂 SQLite database path: $dbPath');

      // Ensure directory exists
      if (!await documentsDirectory.exists()) {
        await documentsDirectory.create(recursive: true);
      }

      // Open database with write permission
      return await openDatabase(
        dbPath,
        version: 7,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      );
    } catch (e) {
      print('❌ Error initializing database: $e');
      // Fallback to a temporary directory
      final tempDir = await getTemporaryDirectory();
      final String dbPath = join(tempDir.path, filePath);
      print('📂 Fallback SQLite database path: $dbPath');
      return await openDatabase(
        dbPath,
        version: 7,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      );
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    print('🔄 Upgrading database from $oldVersion to $newVersion');

    if (oldVersion < 2) {
      await _createMissingTables(db);
    }

    if (oldVersion < 3) {
      try {
        await db.execute(
            'ALTER TABLE users ADD COLUMN is_synced INTEGER DEFAULT 0');
        await db.execute('ALTER TABLE users ADD COLUMN updated_at TEXT');
        await db.execute(
            'ALTER TABLE products ADD COLUMN is_synced INTEGER DEFAULT 0');
        await db.execute(
            'ALTER TABLE orders ADD COLUMN is_synced INTEGER DEFAULT 0');
      } catch (e) {
        print('Migration error: $e');
      }
    }

    if (oldVersion < 4) {
      await _upgradeShopProfileTable(db);
    }

    if (oldVersion < 5) {
      await _upgradeProductsTable(db);
    }

    if (oldVersion < 6) {
      await _upgradeOrderItemsTable(db);
    }

    if (oldVersion < 7) {
      await _upgradeChatMessagesTable(db);
    }

    // Fix notifications schema mismatches for existing databases.
    // Some installs have notifications table without order_number/purchase_date/total_amount columns.
    await _upgradeNotificationsTable(db);

    // Wishlist schema upgrade: add missing quantity + shop metadata columns.
    await _upgradeWishlistTable(db);
  }

  // ==================== NOTIFICATIONS TABLE UPGRADE ====================

  Future<void> _upgradeWishlistTable(Database db) async {
    try {
      final pragma = await db.rawQuery('PRAGMA table_info(wishlist)');
      final existingColumns =
          pragma.map((col) => col['name'] as String).toList();

      Future<void> addCol(String column, String sql) async {
        if (!existingColumns.contains(column)) {
          await db.execute(sql);
          print('✅ Added $column column to wishlist table');
        }
      }

      await addCol(
        'quantity',
        'ALTER TABLE wishlist ADD COLUMN quantity INTEGER DEFAULT 1',
      );

      await addCol(
        'owner_id',
        'ALTER TABLE wishlist ADD COLUMN owner_id TEXT',
      );

      await addCol(
        'shop_name',
        'ALTER TABLE wishlist ADD COLUMN shop_name TEXT',
      );

      await addCol(
        'variation_id',
        'ALTER TABLE wishlist ADD COLUMN variation_id TEXT',
      );

      await addCol(
        'variation_name',
        'ALTER TABLE wishlist ADD COLUMN variation_name TEXT',
      );

      await addCol(
        'category',
        'ALTER TABLE wishlist ADD COLUMN category TEXT',
      );

      // Some older rows may not have image_url; schema already has it.
    } catch (e) {
      print('Error upgrading wishlist table: $e');
    }
  }

  Future<void> _upgradeNotificationsTable(Database db) async {
    try {
      final pragma = await db.rawQuery('PRAGMA table_info(notifications)');
      final existingColumns =
          pragma.map((col) => col['name'] as String).toList();

      if (!existingColumns.contains('order_number')) {
        await db
            .execute('ALTER TABLE notifications ADD COLUMN order_number TEXT');
        print('✅ Added order_number column to notifications table');
      }

      if (!existingColumns.contains('purchase_date')) {
        await db
            .execute('ALTER TABLE notifications ADD COLUMN purchase_date TEXT');
        print('✅ Added purchase_date column to notifications table');
      }

      if (!existingColumns.contains('total_amount')) {
        await db
            .execute('ALTER TABLE notifications ADD COLUMN total_amount REAL');
        print('✅ Added total_amount column to notifications table');
      }
    } catch (e) {
      print('Error upgrading notifications table: $e');
    }
  }

  // ==================== CHAT MESSAGES TABLE UPGRADE ====================

  Future<void> _upgradeChatMessagesTable(Database db) async {
    try {
      final pragma = await db.rawQuery('PRAGMA table_info(chat_messages)');
      final existingColumns =
          pragma.map((col) => col['name'] as String).toList();

      if (!existingColumns.contains('chat_room_id')) {
        await db
            .execute('ALTER TABLE chat_messages ADD COLUMN chat_room_id TEXT');
        print('✅ Added chat_room_id column');
      }

      if (!existingColumns.contains('sender_id')) {
        await db.execute('ALTER TABLE chat_messages ADD COLUMN sender_id TEXT');
        print('✅ Added sender_id column');
      }

      if (!existingColumns.contains('receiver_id')) {
        await db
            .execute('ALTER TABLE chat_messages ADD COLUMN receiver_id TEXT');
        print('✅ Added receiver_id column');
      }

      if (!existingColumns.contains('image_url')) {
        await db.execute('ALTER TABLE chat_messages ADD COLUMN image_url TEXT');
        print('✅ Added image_url column');
      }

      if (!existingColumns.contains('product_id')) {
        await db
            .execute('ALTER TABLE chat_messages ADD COLUMN product_id TEXT');
        print('✅ Added product_id column');
      }

      if (!existingColumns.contains('sender_role')) {
        await db
            .execute('ALTER TABLE chat_messages ADD COLUMN sender_role TEXT');
        print('✅ Added sender_role column');
      }

      if (!existingColumns.contains('is_synced')) {
        await db.execute(
            'ALTER TABLE chat_messages ADD COLUMN is_synced INTEGER DEFAULT 0');
        print('✅ Added is_synced column');
      }
    } catch (e) {
      print('Error upgrading chat_messages table: $e');
    }
  }

  // ==================== ORDER ITEMS TABLE UPGRADE ====================

  Future<void> _upgradeOrderItemsTable(Database db) async {
    try {
      final pragma = await db.rawQuery('PRAGMA table_info(order_items)');
      final existingColumns =
          pragma.map((col) => col['name'] as String).toList();

      if (!existingColumns.contains('image_url')) {
        await db.execute('ALTER TABLE order_items ADD COLUMN image_url TEXT');
        print('✅ Added image_url column to order_items table');
      }
    } catch (e) {
      print('Error upgrading order_items table: $e');
    }
  }

  // ==================== PRODUCTS TABLE UPGRADE ====================

  Future<void> _upgradeProductsTable(Database db) async {
    try {
      final pragma = await db.rawQuery('PRAGMA table_info(products)');
      final existingColumns =
          pragma.map((col) => col['name'] as String).toList();

      if (!existingColumns.contains('cost')) {
        await db.execute('ALTER TABLE products ADD COLUMN cost REAL DEFAULT 0');
        print('✅ Added cost column to products table');
      }

      if (!existingColumns.contains('sku')) {
        await db.execute('ALTER TABLE products ADD COLUMN sku TEXT');
        print('✅ Added sku column to products table');
      }
    } catch (e) {
      print('Error upgrading products table: $e');
    }
  }

  Future<void> _upgradeShopProfileTable(Database db) async {
    try {
      final result = await db.query('sqlite_master',
          where: 'type = ? AND name = ?', whereArgs: ['table', 'shop_profile']);

      if (result.isNotEmpty) {
        final pragma = await db.rawQuery('PRAGMA table_info(shop_profile)');
        final existingColumns =
            pragma.map((col) => col['name'] as String).toList();

        if (!existingColumns.contains('total_reviews')) {
          await db.execute(
              'ALTER TABLE shop_profile ADD COLUMN total_reviews INTEGER DEFAULT 0');
          print('✅ Added total_reviews column');
        }

        if (!existingColumns.contains('total_followers')) {
          await db.execute(
              'ALTER TABLE shop_profile ADD COLUMN total_followers INTEGER DEFAULT 0');
          print('✅ Added total_followers column');
        }

        if (!existingColumns.contains('created_at')) {
          await db.execute(
              'ALTER TABLE shop_profile ADD COLUMN created_at TEXT DEFAULT CURRENT_TIMESTAMP');
          print('✅ Added created_at column');
        }

        if (!existingColumns.contains('logo_url')) {
          await db.execute('ALTER TABLE shop_profile ADD COLUMN logo_url TEXT');
          print('✅ Added logo_url column');
        }

        if (!existingColumns.contains('banner_url')) {
          await db
              .execute('ALTER TABLE shop_profile ADD COLUMN banner_url TEXT');
          print('✅ Added banner_url column');
        }
      } else {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS shop_profile(
            id TEXT PRIMARY KEY,
            shop_name TEXT NOT NULL,
            description TEXT,
            address TEXT,
            phone TEXT,
            email TEXT,
            is_open INTEGER DEFAULT 1,
            rating REAL DEFAULT 0,
            total_reviews INTEGER DEFAULT 0,
            total_followers INTEGER DEFAULT 0,
            logo_url TEXT,
            banner_url TEXT,
            created_at TEXT DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT DEFAULT CURRENT_TIMESTAMP
          )
        ''');
        print('✅ Created shop_profile table with all columns');
      }
    } catch (e) {
      print('Error upgrading shop_profile table: $e');
    }
  }

  Future<void> _createMissingTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS shop_profile(
        id TEXT PRIMARY KEY,
        shop_name TEXT NOT NULL,
        description TEXT,
        address TEXT,
        phone TEXT,
        email TEXT,
        is_open INTEGER DEFAULT 1,
        rating REAL DEFAULT 0,
        total_reviews INTEGER DEFAULT 0,
        total_followers INTEGER DEFAULT 0,
        logo_url TEXT,
        banner_url TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    print('✅ shop_profile table created');
  }

  Future<void> _createDB(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users(
        id TEXT PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        full_name TEXT NOT NULL,
        phone_number TEXT,
        role TEXT NOT NULL,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    // Products table with cost and sku columns
    await db.execute('''
      CREATE TABLE IF NOT EXISTS products(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        price REAL NOT NULL,
        cost REAL DEFAULT 0,
        stock INTEGER DEFAULT 0,
        sku TEXT,
        category TEXT,
        image_url TEXT,
        status TEXT DEFAULT 'draft',
        shop_name TEXT,
        owner_id TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    // Deleted Products table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS deleted_products(
        id TEXT PRIMARY KEY,
        product_id TEXT,
        name TEXT,
        description TEXT,
        price REAL,
        stock INTEGER,
        category TEXT,
        image_url TEXT,
        status TEXT,
        shop_name TEXT,
        deleted_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Orders table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS orders(
        id TEXT PRIMARY KEY,
        order_number TEXT UNIQUE,
        user_id TEXT,
        total_price REAL,
        status TEXT DEFAULT 'pending',
        shipping_address TEXT,
        payment_method TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    // Order items table with image_url column
    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_items(
        id TEXT PRIMARY KEY,
        order_id TEXT,
        product_id TEXT,
        product_name TEXT,
        quantity INTEGER,
        price REAL,
        image_url TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Order status history table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_status_history(
        id TEXT PRIMARY KEY,
        order_id TEXT NOT NULL,
        status TEXT NOT NULL,
        note TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Cart table (guest cart)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cart(
        id TEXT PRIMARY KEY,
        product_id TEXT,
        name TEXT,
        price REAL,
        quantity INTEGER,
        image_url TEXT,
        variation_id TEXT,
        variation_name TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // User cart table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_cart(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER DEFAULT 1,
        image_url TEXT,
        variation_id TEXT,
        variation_name TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Wishlist table
    // NOTE: Keep schema aligned with WishlistProvider/ProductDetailScreen inserts.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS wishlist(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        image_url TEXT,
        quantity INTEGER DEFAULT 1,
        variation_id TEXT,
        variation_name TEXT,
        owner_id TEXT,
        shop_name TEXT,
        category TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Notifications table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notifications(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        type TEXT NOT NULL,
        is_read INTEGER DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Delivery addresses table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS delivery_addresses(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        recipient_name TEXT NOT NULL,
        phone_number TEXT NOT NULL,
        address_line1 TEXT NOT NULL,
        address_line2 TEXT,
        city TEXT NOT NULL,
        province TEXT NOT NULL,
        postal_code TEXT,
        is_default INTEGER DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Product variations table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS product_variations(
        id TEXT PRIMARY KEY,
        product_id TEXT NOT NULL,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        stock INTEGER DEFAULT 0,
        sku TEXT,
        image_url TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Reviews table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reviews(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        order_id TEXT NOT NULL,
        rating INTEGER NOT NULL,
        comment TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Product images table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS product_images(
        id TEXT PRIMARY KEY,
        product_id TEXT NOT NULL,
        image_url TEXT NOT NULL,
        is_primary INTEGER DEFAULT 0,
        display_order INTEGER DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Product history table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS product_history(
        id TEXT PRIMARY KEY,
        product_id TEXT NOT NULL,
        action TEXT NOT NULL,
        old_value TEXT,
        new_value TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Shop profile table with all columns
    await db.execute('''
      CREATE TABLE IF NOT EXISTS shop_profile(
        id TEXT PRIMARY KEY,
        shop_name TEXT NOT NULL,
        description TEXT,
        address TEXT,
        phone TEXT,
        email TEXT,
        is_open INTEGER DEFAULT 1,
        rating REAL DEFAULT 0,
        total_reviews INTEGER DEFAULT 0,
        total_followers INTEGER DEFAULT 0,
        logo_url TEXT,
        banner_url TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Profile table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profile(
        key TEXT PRIMARY KEY,
        value TEXT,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Chat messages table - Updated with all columns for chat repository
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        shop_id TEXT,
        chat_room_id TEXT,
        sender_id TEXT,
        receiver_id TEXT,
        message TEXT NOT NULL,
        image_url TEXT,
        product_id TEXT,
        is_from_user INTEGER DEFAULT 1,
        is_read INTEGER DEFAULT 0,
        sender_role TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    // Payment methods table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS payment_methods(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        code TEXT NOT NULL UNIQUE,
        icon_url TEXT,
        is_active INTEGER DEFAULT 1
      )
    ''');

    // Sync queue table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        operation TEXT NOT NULL,
        table_name TEXT NOT NULL,
        record_id TEXT NOT NULL,
        data TEXT NOT NULL,
        status TEXT DEFAULT 'pending',
        retry_count INTEGER DEFAULT 0,
        error_message TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // Insert default payment methods
    await db.insert('payment_methods', {
      'id': '1',
      'name': 'Cash on Delivery',
      'code': 'COD',
      'is_active': 1,
    });
    await db.insert('payment_methods', {
      'id': '2',
      'name': 'GCash',
      'code': 'GCASH',
      'is_active': 1,
    });
    await db.insert('payment_methods', {
      'id': '3',
      'name': 'Bank Transfer',
      'code': 'BANK_TRANSFER',
      'is_active': 1,
    });

    print('✅ SQLite database tables created');
  }

  // ==================== SHOP PROFILE FIX METHOD ====================

  Future<void> fixShopProfileTable() async {
    final db = await database;
    await _upgradeShopProfileTable(db);
  }

  // ==================== CHAT METHODS ====================

  Future<int> addChatMessage(Map<String, dynamic> message) async {
    final db = await database;
    return await db.insert('chat_messages', message);
  }

  Future<List<Map<String, dynamic>>> getChatMessagesByRoom(
      String chatRoomId) async {
    final db = await database;
    return await db.query(
      'chat_messages',
      where: 'chat_room_id = ?',
      whereArgs: [chatRoomId],
      orderBy: 'created_at ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getUserChatRooms(String userId) async {
    final db = await database;
    return await db.query(
      'chat_messages',
      where: 'user_id = ? OR shop_id = ?',
      whereArgs: [userId, userId],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> getUnreadChatCount(String userId, String role) async {
    final db = await database;
    final result = await db.query(
      'chat_messages',
      where: 'receiver_id = ? AND is_read = ?',
      whereArgs: [userId, 0],
    );
    return result.length;
  }

  Future<void> markChatMessagesAsRead(String chatRoomId, String userId) async {
    final db = await database;
    await db.update(
      'chat_messages',
      {'is_read': 1},
      where: 'chat_room_id = ? AND receiver_id = ?',
      whereArgs: [chatRoomId, userId],
    );
  }

  Future<Map<String, dynamic>?> getChatRoom(String chatRoomId) async {
    final db = await database;
    final result = await db.query(
      'chat_messages',
      where: 'chat_room_id = ?',
      whereArgs: [chatRoomId],
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<void> deleteChatRoom(String chatRoomId) async {
    final db = await database;
    await db.delete('chat_messages',
        where: 'chat_room_id = ?', whereArgs: [chatRoomId]);
  }

  // ==================== SYNC OPERATIONS ====================

  Future<void> addToSyncQueue(String operation, String tableName,
      String recordId, Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('sync_queue', {
      'operation': operation,
      'table_name': tableName,
      'record_id': recordId,
      'data': json.encode(data),
      'status': 'pending',
      'retry_count': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
    print('📝 Added to sync queue: $operation on $tableName');
  }

  Future<List<Map<String, dynamic>>> getPendingSyncItems() async {
    final db = await database;
    return await db
        .query('sync_queue', where: 'status = ?', whereArgs: ['pending']);
  }

  Future<void> updateSyncItemStatus(int id, String status,
      {String? errorMessage}) async {
    final db = await database;
    await db.update(
        'sync_queue',
        {
          'status': status,
          'error_message': errorMessage,
        },
        where: 'id = ?',
        whereArgs: [id]);
  }

  Future<void> markRecordSynced(String recordId, String tableName) async {
    final db = await database;
    await db.update(tableName,
        {'is_synced': 1, 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [recordId]);
    await db.delete('sync_queue',
        where: 'record_id = ? AND table_name = ?',
        whereArgs: [recordId, tableName]);
  }

  Future<void> syncAllPendingData() async {
    if (!_isMongoConnected) return;

    final pendingItems = await getPendingSyncItems();
    print('🔄 Syncing ${pendingItems.length} pending items...');

    for (var item in pendingItems) {
      try {
        final data = json.decode(item['data']);
        final success = await _mongoService.syncData(
          item['operation'],
          item['table_name'],
          item['record_id'],
          data,
        );

        if (success) {
          await markRecordSynced(item['record_id'], item['table_name']);
          print('✅ Synced: ${item['table_name']}/${item['record_id']}');
        } else {
          int retryCount = (item['retry_count'] as int?) ?? 0;
          if (retryCount >= 3) {
            await updateSyncItemStatus(item['id'], 'failed',
                errorMessage: 'Max retries exceeded');
          } else {
            final db = await database;
            await db.update(
                'sync_queue',
                {
                  'retry_count': retryCount + 1,
                },
                where: 'id = ?',
                whereArgs: [item['id']]);
          }
        }
      } catch (e) {
        print('❌ Sync failed for ${item['id']}: $e');
        await updateSyncItemStatus(item['id'], 'failed',
            errorMessage: e.toString());
      }
    }
  }

  // ==================== USER OPERATIONS ====================

  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    final db = await database;
    final result =
        await db.query('users', where: 'email = ?', whereArgs: [email]);
    if (result.isNotEmpty) {
      return result.first;
    }

    if (_isMongoConnected) {
      try {
        final mongoUser = await _mongoService.getUserByEmail(email);
        if (mongoUser != null) {
          await insertUser(mongoUser);
          return mongoUser;
        }
      } catch (e) {
        print('Failed to fetch user from MongoDB: $e');
      }
    }

    return null;
  }

  Future<Map<String, dynamic>?> getUserById(String userId) async {
    final db = await database;
    final result =
        await db.query('users', where: 'id = ?', whereArgs: [userId]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<int> insertUser(Map<String, dynamic> user) async {
    final db = await database;
    final userWithSync = Map<String, dynamic>.from(user);
    userWithSync['is_synced'] = 0;
    userWithSync['updated_at'] = DateTime.now().toIso8601String();

    final result = await db.insert('users', userWithSync);
    print('✅ User saved to SQLite: ${user['email']}');

    if (_isMongoConnected) {
      await addToSyncQueue('INSERT', 'users', user['id'], userWithSync);
      await syncAllPendingData();
    }

    return result;
  }

  Future<int> updateUser(String id, Map<String, dynamic> user) async {
    final db = await database;
    user['updated_at'] = DateTime.now().toIso8601String();
    user['is_synced'] = 0;

    final result =
        await db.update('users', user, where: 'id = ?', whereArgs: [id]);

    if (_isMongoConnected) {
      await addToSyncQueue('UPDATE', 'users', id, user);
      await syncAllPendingData();
    }

    return result;
  }

  // ==================== DELETE USER ====================

  Future<int> deleteUser(String userId) async {
    final db = await database;
    final result =
        await db.delete('users', where: 'id = ?', whereArgs: [userId]);
    print('✅ User deleted from SQLite: $userId');

    if (_isMongoConnected) {
      await addToSyncQueue('DELETE', 'users', userId, {'id': userId});
      await syncAllPendingData();
    }

    return result;
  }

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = await database;
    return await db.query('users', orderBy: 'created_at DESC');
  }

  // ==================== PRODUCT OPERATIONS ====================

  Future<List<Map<String, dynamic>>> getProducts() async {
    final db = await database;
    return await db.query('products', orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getLiveProducts() async {
    final db = await database;
    return await db.query('products',
        where: 'status = ?', whereArgs: ['live'], orderBy: 'created_at DESC');
  }

  Future<Map<String, dynamic>?> getProduct(String productId) async {
    final db = await database;
    final result =
        await db.query('products', where: 'id = ?', whereArgs: [productId]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<int> insertProduct(Map<String, dynamic> product) async {
    final db = await database;
    final productWithSync = Map<String, dynamic>.from(product);
    productWithSync['is_synced'] = 0;
    productWithSync['updated_at'] = DateTime.now().toIso8601String();

    final result = await db.insert('products', productWithSync);

    if (_isMongoConnected) {
      await addToSyncQueue(
          'INSERT', 'products', product['id'], productWithSync);
      await syncAllPendingData();
    }

    return result;
  }

  Future<int> updateProduct(String id, Map<String, dynamic> product) async {
    return await _withWriteRetry((db) async {
      product['updated_at'] = DateTime.now().toIso8601String();
      product['is_synced'] = 0;

      final result = await db
          .update('products', product, where: 'id = ?', whereArgs: [id]);

      if (_isMongoConnected) {
        await addToSyncQueue('UPDATE', 'products', id, product);
        await syncAllPendingData();
      }

      return result;
    });
  }

  Future<int> deleteProduct(String id) async {
    final db = await database;
    final product = await getProduct(id);
    if (product != null) {
      await insertDeletedProduct(product);
    }

    final result =
        await db.delete('products', where: 'id = ?', whereArgs: [id]);

    if (_isMongoConnected) {
      await addToSyncQueue('DELETE', 'products', id, {'id': id});
      await syncAllPendingData();
    }

    return result;
  }

  Future<List<Map<String, dynamic>>> getDeletedProducts() async {
    final db = await database;
    return await db.query('deleted_products', orderBy: 'deleted_at DESC');
  }

  Future<int> insertDeletedProduct(Map<String, dynamic> product) async {
    final db = await database;
    return await db.insert('deleted_products', product);
  }

  Future<int> deleteDeletedProduct(String productId) async {
    final db = await database;
    return await db.delete('deleted_products',
        where: 'product_id = ?', whereArgs: [productId]);
  }

  Future<List<Map<String, dynamic>>> getProductVariations(
      String productId) async {
    final db = await database;
    return await db.query('product_variations',
        where: 'product_id = ?', whereArgs: [productId]);
  }

  Future<int> insertProductVariation(Map<String, dynamic> variation) async {
    final db = await database;
    return await db.insert('product_variations', variation);
  }

  Future<int> updateProductVariation(
      String id, Map<String, dynamic> variation) async {
    final db = await database;
    return await db.update('product_variations', variation,
        where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteProductVariation(String id) async {
    final db = await database;
    return await db
        .delete('product_variations', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getProductsByShop(String shopName) async {
    final db = await database;
    return await db
        .query('products', where: 'shop_name = ?', whereArgs: [shopName]);
  }

  Future<Map<String, dynamic>> getShopInfo(String shopName) async {
    return {
      'name': shopName,
      'logo': '',
      'banner': '',
      'description': 'Welcome to our store!',
      'address': 'Store Address Not Set',
      'phone': 'Contact Not Set',
      'totalProducts': 0,
      'rating': 4.8,
      'reviewCount': 127,
    };
  }

  // ==================== ORDER OPERATIONS ====================

  Future<int> insertOrder(Map<String, dynamic> order) async {
    return await _withWriteRetry((db) async {
      final orderWithSync = Map<String, dynamic>.from(order);
      orderWithSync['is_synced'] = 0;
      orderWithSync['updated_at'] = DateTime.now().toIso8601String();

      final result = await db.insert('orders', orderWithSync);

      if (_isMongoConnected) {
        await addToSyncQueue('INSERT', 'orders', order['id'], orderWithSync);
        await syncAllPendingData();
      }

      return result;
    });
  }

  Future<int> insertOrderItem(Map<String, dynamic> orderItem) async {
    return await _withWriteRetry((db) async {
      return await db.insert('order_items', orderItem);
    });
  }

  Future<Map<String, dynamic>?> getOrder(String orderId) async {
    final db = await database;
    final result =
        await db.query('orders', where: 'id = ?', whereArgs: [orderId]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<List<Map<String, dynamic>>> getOrders(String userId) async {
    final db = await database;
    return await db.query('orders',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getAllOrders() async {
    final db = await database;
    return await db.query('orders', orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getOrderItems(String orderId) async {
    final db = await database;
    return await db
        .query('order_items', where: 'order_id = ?', whereArgs: [orderId]);
  }

  Future<int> updateOrderStatus(String orderId, String status) async {
    final db = await database;
    final updates = {
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };

    final result = await db
        .update('orders', updates, where: 'id = ?', whereArgs: [orderId]);

    if (_isMongoConnected) {
      await addToSyncQueue('UPDATE', 'orders', orderId, updates);
      await syncAllPendingData();
    }

    return result;
  }

  Future<int> addOrderStatusHistory(Map<String, dynamic> history) async {
    return await _withWriteRetry((db) async {
      return await db.insert('order_status_history', history);
    });
  }

  Future<List<Map<String, dynamic>>> getOrderStatusHistory(
      String orderId) async {
    final db = await database;
    return await db.query('order_status_history',
        where: 'order_id = ?', whereArgs: [orderId]);
  }

  // ==================== CART OPERATIONS ====================

  Future<List<Map<String, dynamic>>> getCart() async {
    final db = await database;
    return await db.query('cart', orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getUserCart(String userId) async {
    final db = await database;
    return await db.query('user_cart',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at DESC');
  }

  Future<int> addToCart(Map<String, dynamic> item) async {
    final db = await database;
    return await db.insert('cart', item);
  }

  Future<int> addToUserCart(
      String userId, Map<String, dynamic> cartItem) async {
    final db = await database;
    cartItem['user_id'] = userId;
    return await db.insert('user_cart', cartItem);
  }

  Future<int> removeFromCart(String id) async {
    final db = await database;
    return await db.delete('cart', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> removeFromUserCart(String cartItemId) async {
    final db = await database;
    return await db
        .delete('user_cart', where: 'id = ?', whereArgs: [cartItemId]);
  }

  Future<int> updateCartQuantity(String id, int quantity) async {
    final db = await database;
    return await db.update('cart', {'quantity': quantity},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<int> updateUserCartQuantityById(
      String cartItemId, int quantity) async {
    final db = await database;
    return await db.update('user_cart', {'quantity': quantity},
        where: 'id = ?', whereArgs: [cartItemId]);
  }

  Future<void> clearCart() async {
    await _withWriteRetry((db) async {
      await db.delete('cart');
    });
  }

  Future<int> clearUserCart(String userId) async {
    final db = await database;
    return await db
        .delete('user_cart', where: 'user_id = ?', whereArgs: [userId]);
  }

  // ==================== WISHLIST OPERATIONS ====================

  Future<List<Map<String, dynamic>>> getWishlist(String userId) async {
    final db = await database;
    return await db.query('wishlist',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getWishlistItems(String userId) async {
    return await getWishlist(userId);
  }

  Future<int> addToWishlist(Map<String, dynamic> item) async {
    final db = await database;
    return await db.insert('wishlist', item);
  }

  Future<int> removeFromWishlist(String userId, String productId) async {
    final db = await database;
    return await db.delete('wishlist',
        where: 'user_id = ? AND product_id = ?',
        whereArgs: [userId, productId]);
  }

  Future<bool> isInWishlist(String userId, String productId) async {
    final db = await database;
    final result = await db.query('wishlist',
        where: 'user_id = ? AND product_id = ?',
        whereArgs: [userId, productId]);
    return result.isNotEmpty;
  }

  // ==================== NOTIFICATION OPERATIONS ====================

  Future<List<Map<String, dynamic>>> getNotifications(String userId) async {
    final db = await database;
    return await db.query('notifications',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at DESC');
  }

  Future<List<Map<String, dynamic>>> getUnreadNotifications(
      String userId) async {
    final db = await database;
    return await db.query('notifications',
        where: 'user_id = ? AND is_read = 0', whereArgs: [userId]);
  }

  Future<int> addNotification(Map<String, dynamic> notification) async {
    return await _withWriteRetry((db) async {
      return await db.insert('notifications', notification);
    });
  }

  Future<int> markNotificationAsRead(String notificationId) async {
    final db = await database;
    return await db.update('notifications', {'is_read': 1},
        where: 'id = ?', whereArgs: [notificationId]);
  }

  Future<int> markAllNotificationsAsRead(String userId) async {
    final db = await database;
    return await db.update('notifications', {'is_read': 1},
        where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<int> deleteNotification(String notificationId) async {
    final db = await database;
    return await db
        .delete('notifications', where: 'id = ?', whereArgs: [notificationId]);
  }

  Future<void> sendBroadcastToAllCustomers(String title, String message,
      {String type = 'broadcast'}) async {
    final db = await database;
    final customers =
        await db.query('users', where: 'role = ?', whereArgs: ['customer']);
    for (var customer in customers) {
      await addNotification({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'user_id': customer['id'],
        'title': title,
        'message': message,
        'type': type,
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  // ==================== PROFILE OPERATIONS ====================

  Future<void> saveProfile(String key, String value) async {
    final db = await database;
    await db.insert(
        'profile',
        {
          'key': key,
          'value': value,
          'updated_at': DateTime.now().toIso8601String()
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getProfile(String key) async {
    final db = await database;
    final result =
        await db.query('profile', where: 'key = ?', whereArgs: [key]);
    return result.isNotEmpty ? result.first['value'] as String? : null;
  }

  Future<Map<String, String>> getAllProfile() async {
    final db = await database;
    final result = await db.query('profile');
    final map = <String, String>{};
    for (var row in result) {
      map[row['key'] as String] = row['value'] as String;
    }
    return map;
  }

  // ==================== SHOP PROFILE ====================

  Future<Map<String, dynamic>> getShopProfile() async {
    final db = await database;
    final result = await db.query('shop_profile', limit: 1);
    if (result.isEmpty) {
      return {
        'shop_name': 'My Store',
        'description': '',
        'address': '',
        'phone': '',
        'email': '',
        'is_open': 1,
        'rating': 0.0,
        'total_reviews': 0,
        'total_followers': 0,
      };
    }
    return result.first;
  }

  Future<void> insertOrUpdateShopProfile(Map<String, dynamic> profile) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    final shopProfile = {
      'id': profile['id'],
      'shop_name': profile['shop_name'] ?? 'My Store',
      'description': profile['description'] ?? '',
      'address': profile['address'] ?? '',
      'phone': profile['phone'] ?? '',
      'email': profile['email'] ?? '',
      'is_open': profile['is_open'] ?? 1,
      'rating': profile['rating'] ?? 0.0,
      'total_reviews': profile['total_reviews'] ?? 0,
      'total_followers': profile['total_followers'] ?? 0,
      'logo_url': profile['logo_url'],
      'banner_url': profile['banner_url'],
      'updated_at': now,
    };

    await db.insert('shop_profile', shopProfile,
        conflictAlgorithm: ConflictAlgorithm.replace);
    print('✅ Shop profile saved');

    if (_isMongoConnected) {
      await addToSyncQueue(
          'UPDATE', 'shop_profile', profile['id'], shopProfile);
      await syncAllPendingData();
    }
  }

  // ==================== PRODUCT IMAGES & HISTORY ====================

  Future<void> addProductImage(String productId, String imageUrl,
      {required bool isPrimary}) async {
    final db = await database;
    await db.insert('product_images', {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'product_id': productId,
      'image_url': imageUrl,
      'is_primary': isPrimary ? 1 : 0,
      'display_order': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getProductImages(String productId) async {
    final db = await database;
    return await db.query('product_images',
        where: 'product_id = ?', whereArgs: [productId]);
  }

  Future<void> addProductHistory(String productId, String action,
      {String? oldValue, String? newValue}) async {
    final db = await database;
    await db.insert('product_history', {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'product_id': productId,
      'action': action,
      'old_value': oldValue,
      'new_value': newValue,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // ==================== REVIEWS ====================

  Future<List<Map<String, dynamic>>> getProductReviews(String productId) async {
    final db = await database;
    return await db
        .query('reviews', where: 'product_id = ?', whereArgs: [productId]);
  }

  Future<int> addReview(Map<String, dynamic> review) async {
    final db = await database;
    return await db.insert('reviews', review);
  }

  // ==================== DELIVERY ADDRESS ====================

  Future<Map<String, dynamic>?> getDefaultDeliveryAddress(String userId) async {
    final db = await database;
    final result = await db.query('delivery_addresses',
        where: 'user_id = ? AND is_default = 1', whereArgs: [userId]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<int> addDeliveryAddress(Map<String, dynamic> address) async {
    final db = await database;
    return await db.insert('delivery_addresses', address);
  }

  Future<List<Map<String, dynamic>>> getDeliveryAddresses(String userId) async {
    final db = await database;
    return await db
        .query('delivery_addresses', where: 'user_id = ?', whereArgs: [userId]);
  }

  // ==================== CHAT ====================

  Future<int> sendChatMessage(Map<String, dynamic> message) async {
    final db = await database;
    return await db.insert('chat_messages', message);
  }

  Future<List<Map<String, dynamic>>> getChatMessages(
      String userId, String shopId) async {
    final db = await database;
    return await db.query('chat_messages',
        where: 'user_id = ? AND shop_id = ?',
        whereArgs: [userId, shopId],
        orderBy: 'created_at ASC');
  }

  // ==================== PAYMENT METHODS ====================

  Future<List<Map<String, dynamic>>> getPaymentMethods() async {
    final db = await database;
    return await db
        .query('payment_methods', where: 'is_active = ?', whereArgs: [1]);
  }

  // ==================== UTILITIES ====================

  Future<void> ensureCartTables() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_cart(
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER DEFAULT 1,
        image_url TEXT,
        variation_id TEXT,
        variation_name TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    print('📦 Cart tables verified');
  }

  Future<void> debugPrintCart(String userId) async {
    final cart = await getUserCart(userId);
    print('=== CART for user $userId: ${cart.length} items ===');
    for (var item in cart) {
      print('  - ${item['name']}: ${item['quantity']} x ${item['price']}');
    }
  }

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
    await _mongoService.disconnect();
  }

  Future<Map<String, dynamic>> getStats() async {
    final products = await getProducts();
    final orders = await getAllOrders();
    final users = await getAllUsers();
    final customers = users.where((u) => u['role'] == 'customer').toList();
    double totalRevenue = 0;
    for (var order in orders) {
      if (order['status'] == 'delivered' || order['status'] == 'completed') {
        totalRevenue += (order['total_price'] as num?)?.toDouble() ?? 0;
      }
    }
    return {
      'totalProducts': products.length,
      'liveProducts': products.where((p) => p['status'] == 'live').length,
      'draftProducts': products.where((p) => p['status'] == 'draft').length,
      'totalOrders': orders.length,
      'pendingOrders': orders.where((o) => o['status'] == 'pending').length,
      'completedOrders': orders
          .where(
              (o) => o['status'] == 'delivered' || o['status'] == 'completed')
          .length,
      'totalRevenue': totalRevenue,
      'totalCustomers': customers.length,
    };
  }

  Future<void> addProductTags(String productId, List<String> tags) async {
    print('Adding tags for product: $productId');
  }

  Future<bool> get isMongoConnected async => _isMongoConnected;

  Future<void> retryFailedSyncItems() async {
    final db = await database;
    final failedItems = await db
        .query('sync_queue', where: 'status = ?', whereArgs: ['failed']);
    for (var item in failedItems) {
      await db.update('sync_queue', {'status': 'pending', 'retry_count': 0},
          where: 'id = ?', whereArgs: [item['id']]);
    }
    await syncAllPendingData();
  }
}
