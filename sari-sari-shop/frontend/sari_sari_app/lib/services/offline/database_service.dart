import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'sari_sari_offline.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id TEXT PRIMARY KEY,
        name TEXT,
        price REAL,
        quantity INTEGER,
        category_id TEXT,
        is_published INTEGER,
        is_featured INTEGER,
        images TEXT,
        sync_status TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id TEXT PRIMARY KEY,
        order_number TEXT,
        total_amount REAL,
        status TEXT,
        items TEXT,
        sync_status TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE cart (
        id TEXT PRIMARY KEY,
        items TEXT,
        total REAL,
        sync_status TEXT
      )
    ''');
  }

  Future<void> cacheProducts(List<Map<String, dynamic>> products) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('products');
      for (var product in products) {
        await txn.insert('products', {
          'id': product['id']?.toString(),
          'name': product['name']?.toString() ?? '',
          'price': (product['price'] as num?)?.toDouble() ?? 0.0,
          'quantity': (product['quantity'] as num?)?.toInt() ?? 0,
          'category_id': product['category_id']?.toString(),
          'is_published':
              (product['is_published'] == true || product['is_published'] == 1)
                  ? 1
                  : 0,
          'is_featured':
              (product['is_featured'] == true || product['is_featured'] == 1)
                  ? 1
                  : 0,
          'images': (product['images'] as List?)?.join(',') ?? '',
          'sync_status': 'synced',
        });
      }
    });
  }

  Future<List<Map<String, dynamic>>> getCachedProducts() async {
    final db = await database;
    return await db.query('products');
  }
}
