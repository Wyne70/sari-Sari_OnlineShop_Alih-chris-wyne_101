// lib/providers/wishlist_provider.dart
import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class WishlistProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _userId;

  List<Map<String, dynamic>> get items => _items;
  bool get isLoading => _isLoading;
  int get count => _items.length;

  void setUserId(String userId) {
    if (_disposed) return;
    if (_userId != userId) {
      _userId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && _userId != null) {
          loadWishlist();
        }
      });
    }
  }

  Future<void> loadWishlist() async {
    if (_disposed || _userId == null) return;

    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }

    try {
      final items = await DatabaseHelper.instance.getWishlistItems(_userId!);
      if (!_disposed) {
        _items = items;
        print('✅ Wishlist loaded: ${_items.length} items');

        // Load product details for each item
        for (int i = 0; i < _items.length; i++) {
          final product =
              await DatabaseHelper.instance.getProduct(_items[i]['product_id']);
          if (product != null && !_disposed) {
            _items[i]['stock'] = product['stock'];
            _items[i]['category'] = product['category'];
            _items[i]['price'] = product['price'];
            _items[i]['name'] = product['name'];
            _items[i]['image_url'] =
                product['image_url'] ?? _items[i]['image_url'];
          }
        }
      }
    } catch (e) {
      print('❌ Error loading wishlist: $e');
      if (!_disposed) {
        _items = [];
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<bool> addToWishlist(Map<String, dynamic> product) async {
    if (_disposed || _userId == null) return false;

    try {
      final exists =
          await DatabaseHelper.instance.isInWishlist(_userId!, product['id']);
      if (exists) {
        print('⚠️ Product already in wishlist');
        return false;
      }

      final wishlistItem = {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'user_id': _userId,
        'product_id': product['id'],
        'name': product['name'],
        'price': product['price'],
        'image_url': product['image_url'] ?? product['image'] ?? '',
        'category': product['category'] ?? '',
        'quantity': product['quantity'] ?? 1,
        'owner_id': product['owner_id'],
        'shop_name': product['shop_name'] ?? '',
        'created_at': DateTime.now().toIso8601String(),
      };

      final result = await DatabaseHelper.instance.addToWishlist(wishlistItem);

      if (result > 0 && !_disposed) {
        _items.insert(0, wishlistItem);
        _safeNotify();
        print('✅ Added to wishlist: ${product['name']}');
        return true;
      }
      return false;
    } catch (e) {
      print('❌ Error adding to wishlist: $e');
      return false;
    }
  }

  Future<bool> removeFromWishlist(String productId) async {
    if (_disposed || _userId == null) return false;

    try {
      final result =
          await DatabaseHelper.instance.removeFromWishlist(_userId!, productId);

      if (result > 0 && !_disposed) {
        _items.removeWhere((item) => item['product_id'] == productId);
        _safeNotify();
        print('✅ Removed from wishlist');
        return true;
      }
      return false;
    } catch (e) {
      print('❌ Error removing from wishlist: $e');
      return false;
    }
  }

  Future<void> clearWishlist() async {
    if (_disposed || _userId == null) return;

    try {
      for (var item in _items) {
        await DatabaseHelper.instance
            .removeFromWishlist(_userId!, item['product_id']);
      }
      if (!_disposed) {
        _items.clear();
        _safeNotify();
        print('🗑️ Wishlist cleared');
      }
    } catch (e) {
      print('❌ Error clearing wishlist: $e');
    }
  }

  bool isInWishlist(String productId) {
    if (_disposed) return false;
    return _items.any((item) => item['product_id'] == productId);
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
    _items.clear();
    _userId = null;
    super.dispose();
  }
}
