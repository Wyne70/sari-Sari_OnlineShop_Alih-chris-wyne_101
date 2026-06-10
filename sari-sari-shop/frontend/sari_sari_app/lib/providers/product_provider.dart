// lib/providers/product_provider.dart
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/sync_service.dart';

class ProductProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _deletedProducts = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _currentOwnerId;
  
  List<Map<String, dynamic>> get products => _products;
  List<Map<String, dynamic>> get liveProducts => _products.where((p) => p['status'] == 'live').toList();
  List<Map<String, dynamic>> get draftProducts => _products.where((p) => p['status'] == 'draft').toList();
  List<Map<String, dynamic>> get deletedProducts => _deletedProducts;
  bool get isLoading => _isLoading;
  int get productCount => _products.length;
  int get liveProductCount => liveProducts.length;
  int get draftProductCount => draftProducts.length;
  
  void setOwnerId(String ownerId) {
    if (_disposed) return;
    if (_currentOwnerId != ownerId) {
      _currentOwnerId = ownerId;
      // Use addPostFrameCallback to avoid calling during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) {
          loadProducts();
        }
      });
    }
  }
  
  Future<void> loadProducts() async {
    if (_disposed) return;
    
    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }
    
    try {
      final products = await DatabaseHelper.instance.getProducts();
      final deletedProducts = await DatabaseHelper.instance.getDeletedProducts();
      
      if (!_disposed) {
        // Filter by owner if owner ID is set
        if (_currentOwnerId != null) {
          _products = products.where((p) => p['owner_id'] == _currentOwnerId).toList();
        } else {
          _products = products;
        }
        _deletedProducts = deletedProducts;
        print('✅ Loaded ${_products.length} products');
      }
    } catch (e) {
      print('❌ Load products error: $e');
      if (!_disposed) {
        _products = [];
        _deletedProducts = [];
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }
  
  Future<bool> addProduct(Map<String, dynamic> product) async {
    if (_disposed) return false;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      final productId = DateTime.now().millisecondsSinceEpoch.toString();
      final newProduct = Map<String, dynamic>.from(product);
      newProduct['id'] = productId;
      newProduct['created_at'] = DateTime.now().toIso8601String();
      newProduct['updated_at'] = DateTime.now().toIso8601String();
      newProduct['is_synced'] = 0;
      
      if (_currentOwnerId != null) {
        newProduct['owner_id'] = _currentOwnerId;
      }
      
      final result = await DatabaseHelper.instance.insertProduct(newProduct);
      
      if (result > 0) {
        // Queue for sync to MongoDB
        SyncService().syncProductItem('add', newProduct);
        
        await loadProducts();
        _isLoading = false;
        _safeNotify();
        return true;
      }
      
      _isLoading = false;
      _safeNotify();
      return false;
    } catch (e) {
      print('❌ Add product error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }
  
  Future<bool> updateProduct(String id, Map<String, dynamic> product) async {
    if (_disposed) return false;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      final updatedProduct = Map<String, dynamic>.from(product);
      updatedProduct['updated_at'] = DateTime.now().toIso8601String();
      updatedProduct['is_synced'] = 0;
      
      final result = await DatabaseHelper.instance.updateProduct(id, updatedProduct);
      
      if (result > 0) {
        // Queue for sync to MongoDB
        SyncService().syncProductItem('update', {
          'id': id,
          'product': updatedProduct,
        });
        
        await loadProducts();
        _isLoading = false;
        _safeNotify();
        return true;
      }
      
      _isLoading = false;
      _safeNotify();
      return false;
    } catch (e) {
      print('❌ Update product error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }
  
  Future<bool> deleteProduct(String id, {bool permanent = false}) async {
    if (_disposed) return false;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      int result;
      
      if (permanent) {
        result = await DatabaseHelper.instance.deleteDeletedProduct(id);
        // Queue for permanent delete sync
        SyncService().syncProductItem('delete_permanent', {'id': id});
      } else {
        final product = _products.firstWhere((p) => p['id'] == id);
        final deletedProduct = {
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'product_id': id,
          'name': product['name'],
          'description': product['description'],
          'price': product['price'],
          'stock': product['stock'],
          'category': product['category'],
          'image_url': product['image_url'],
          'status': product['status'],
          'owner_id': product['owner_id'],
          'deleted_at': DateTime.now().toIso8601String(),
        };
        
        await DatabaseHelper.instance.insertDeletedProduct(deletedProduct);
        result = await DatabaseHelper.instance.deleteProduct(id);
        
        // Queue for soft delete sync
        SyncService().syncProductItem('delete', {'id': id, 'product': deletedProduct});
      }
      
      if (result > 0) {
        await loadProducts();
        _isLoading = false;
        _safeNotify();
        return true;
      }
      
      _isLoading = false;
      _safeNotify();
      return false;
    } catch (e) {
      print('❌ Delete product error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }
  
  Future<bool> restoreProduct(String productId) async {
    if (_disposed) return false;
    
    _isLoading = true;
    _safeNotify();
    
    try {
      final deletedProduct = _deletedProducts.firstWhere(
        (p) => p['product_id'] == productId,
        orElse: () => {},
      );
      
      if (deletedProduct.isEmpty) {
        _isLoading = false;
        _safeNotify();
        return false;
      }
      
      final restoredProduct = {
        'id': deletedProduct['product_id'],
        'name': deletedProduct['name'],
        'description': deletedProduct['description'],
        'price': deletedProduct['price'],
        'stock': deletedProduct['stock'],
        'category': deletedProduct['category'],
        'image_url': deletedProduct['image_url'],
        'status': deletedProduct['status'],
        'owner_id': deletedProduct['owner_id'],
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'is_synced': 0,
      };
      
      await DatabaseHelper.instance.insertProduct(restoredProduct);
      final result = await DatabaseHelper.instance.deleteDeletedProduct(productId);
      
      if (result > 0) {
        // Queue for restore sync
        SyncService().syncProductItem('restore', restoredProduct);
        
        await loadProducts();
        _isLoading = false;
        _safeNotify();
        return true;
      }
      
      _isLoading = false;
      _safeNotify();
      return false;
    } catch (e) {
      print('❌ Restore product error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }
  
  Future<bool> publishProduct(String id) async {
    if (_disposed) return false;
    return await updateProduct(id, {'status': 'live'});
  }
  
  Future<bool> unpublishProduct(String id) async {
    if (_disposed) return false;
    return await updateProduct(id, {'status': 'draft'});
  }
  
  Future<bool> updateStock(String id, int newStock) async {
    if (_disposed) return false;
    return await updateProduct(id, {'stock': newStock});
  }
  
  Map<String, dynamic>? getProductById(String id) {
    if (_disposed) return null;
    try {
      return _products.firstWhere((p) => p['id'] == id);
    } catch (e) {
      return null;
    }
  }
  
  List<Map<String, dynamic>> getProductsByCategory(String category) {
    if (_disposed) return [];
    return _products.where((p) => p['category'] == category).toList();
  }
  
  List<Map<String, dynamic>> getProductsByStatus(String status) {
    if (_disposed) return [];
    return _products.where((p) => p['status'] == status).toList();
  }
  
  List<String> getCategories() {
    if (_disposed) return [];
    final categories = <String>{};
    for (var product in _products) {
      final category = product['category'];
      if (category != null && category.toString().isNotEmpty) {
        categories.add(category.toString());
      }
    }
    return categories.toList();
  }
  
  List<Map<String, dynamic>> searchProducts(String query) {
    if (_disposed) return [];
    if (query.isEmpty) return _products;
    
    final lowerQuery = query.toLowerCase();
    return _products.where((product) {
      final name = product['name']?.toString().toLowerCase() ?? '';
      final description = product['description']?.toString().toLowerCase() ?? '';
      final category = product['category']?.toString().toLowerCase() ?? '';
      
      return name.contains(lowerQuery) || 
             description.contains(lowerQuery) || 
             category.contains(lowerQuery);
    }).toList();
  }
  
  double getTotalValue() {
    if (_disposed) return 0;
    return _products.fold(0.0, (sum, product) {
      final price = (product['price'] as num?)?.toDouble() ?? 0;
      final stock = (product['stock'] as int?) ?? 0;
      return sum + (price * stock);
    });
  }
  
  int getTotalStock() {
    if (_disposed) return 0;
    return _products.fold(0, (sum, product) {
      return sum + ((product['stock'] as int?) ?? 0);
    });
  }
  
  List<Map<String, dynamic>> getLowStockProducts({int threshold = 10}) {
    if (_disposed) return [];
    return _products.where((product) {
      final stock = (product['stock'] as int?) ?? 0;
      return stock > 0 && stock <= threshold;
    }).toList();
  }
  
  List<Map<String, dynamic>> getOutOfStockProducts() {
    if (_disposed) return [];
    return _products.where((product) {
      final stock = (product['stock'] as int?) ?? 0;
      return stock == 0;
    }).toList();
  }
  
  List<Map<String, dynamic>> getRecentProducts({int limit = 10}) {
    if (_disposed) return [];
    final sorted = List<Map<String, dynamic>>.from(_products);
    sorted.sort((a, b) {
      final aDate = DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
      final bDate = DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
      return bDate.compareTo(aDate);
    });
    return sorted.take(limit).toList();
  }
  
  Future<void> refreshProducts() async {
    await loadProducts();
  }
  
  void clearProducts() {
    if (_disposed) return;
    _products.clear();
    _deletedProducts.clear();
    _safeNotify();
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
    _products.clear();
    _deletedProducts.clear();
    _currentOwnerId = null;
    super.dispose();
  }
}