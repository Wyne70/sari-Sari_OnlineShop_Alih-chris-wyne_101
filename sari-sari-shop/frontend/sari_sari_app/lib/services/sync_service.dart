// lib/services/sync_service.dart
import 'dart:async';
import '../database/database_helper.dart';
import 'mongodb_service.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();
  
  Timer? _syncTimer;
  bool _isSyncing = false;
  bool _disposed = false;
  final MongoDBService _mongoService = MongoDBService();
  
  void startAutoSync() {
    if (_disposed) return;
    
    _syncTimer?.cancel();
    
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      if (!_disposed) {
        syncAllData();
      }
    });
    
    Future.delayed(const Duration(seconds: 2), () {
      if (!_disposed) {
        syncAllData();
      }
    });
  }
  
  Future<void> syncAllData() async {
    if (_isSyncing || _disposed) return;
    
    _isSyncing = true;
    
    try {
      await Future.microtask(() async {
        await DatabaseHelper.instance.syncAllPendingData();
      });
      print('✅ Sync completed successfully');
    } catch (e) {
      print('❌ Sync failed: $e');
    } finally {
      _isSyncing = false;
    }
  }
  
  Future<void> syncCartItem(String action, Map<String, dynamic> data) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.addToSyncQueue(
        action,
        'user_cart',
        data['id'] ?? data['product_id'] ?? '',
        data,
      );
      
      if (!_isSyncing) {
        await syncAllData();
      }
    } catch (e) {
      print('Error queuing cart sync: $e');
    }
  }
  
  Future<void> syncWishlistItem(String action, Map<String, dynamic> data) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.addToSyncQueue(
        action,
        'wishlist',
        data['product_id'] ?? data['id'] ?? '',
        data,
      );
      
      if (!_isSyncing) {
        await syncAllData();
      }
    } catch (e) {
      print('Error queuing wishlist sync: $e');
    }
  }
  
  Future<void> syncOrderItem(String action, Map<String, dynamic> data) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.addToSyncQueue(
        action,
        'orders',
        data['order_id'] ?? data['id'] ?? '',
        data,
      );
      
      if (!_isSyncing) {
        await syncAllData();
      }
    } catch (e) {
      print('Error queuing order sync: $e');
    }
  }
  
  Future<void> syncProductItem(String action, Map<String, dynamic> data) async {
    if (_disposed) return;
    
    try {
      await DatabaseHelper.instance.addToSyncQueue(
        action,
        'products',
        data['id'] ?? data['product_id'] ?? '',
        data,
      );
      
      if (!_isSyncing) {
        await syncAllData();
      }
    } catch (e) {
      print('Error queuing product sync: $e');
    }
  }
  
  void stopAutoSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }
  
  void dispose() {
    _disposed = true;
    stopAutoSync();
  }
}