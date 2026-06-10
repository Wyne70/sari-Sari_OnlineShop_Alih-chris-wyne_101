// lib/database/migration_helper.dart
import 'package:sqflite/sqflite.dart';

class MigrationHelper {
  static Future<void> migrateToVersion2(Database db) async {
    try {
      // Check if shop_name column exists
      final columns = await db.rawQuery("PRAGMA table_info(products)");
      final hasShopName = columns.any((col) => col['name'] == 'shop_name');
      
      if (!hasShopName) {
        print('📦 Running migration: Adding shop_name to products table');
        
        // Add shop_name column
        await db.execute('ALTER TABLE products ADD COLUMN shop_name TEXT');
        
        // Get shop name from profile
        final profileResult = await db.query('profile', where: 'key = ?', whereArgs: ['shopName']);
        final shopName = profileResult.isNotEmpty ? profileResult.first['value'] as String : 'SariSari Store';
        
        // Update existing products
        await db.update(
          'products',
          {'shop_name': shopName},
          where: 'shop_name IS NULL OR shop_name = ?',
          whereArgs: [''],
        );
        
        print('✅ Migration completed: shop_name added to ${await db.query('products', where: 'shop_name IS NOT NULL').then((r) => r.length)} products');
      }
      
      // Check if owner_id column exists
      final hasOwnerId = columns.any((col) => col['name'] == 'owner_id');
      if (!hasOwnerId) {
        print('📦 Running migration: Adding owner_id to products table');
        await db.execute('ALTER TABLE products ADD COLUMN owner_id TEXT');
        print('✅ Migration completed: owner_id added');
      }
      
    } catch (e) {
      print('❌ Migration error: $e');
      rethrow;
    }
  }
  
  static Future<void> migrateToVersion3(Database db) async {
    try {
      // Add created_by column for tracking who created the product
      final columns = await db.rawQuery("PRAGMA table_info(products)");
      final hasCreatedBy = columns.any((col) => col['name'] == 'created_by');
      
      if (!hasCreatedBy) {
        print('📦 Running migration: Adding created_by to products table');
        await db.execute('ALTER TABLE products ADD COLUMN created_by TEXT');
        print('✅ Migration completed: created_by added');
      }
      
    } catch (e) {
      print('❌ Migration error: $e');
      rethrow;
    }
  }
}