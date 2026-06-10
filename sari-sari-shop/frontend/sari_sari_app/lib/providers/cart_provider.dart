// lib/providers/cart_provider.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';

class CartProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _currentUserId;

  List<Map<String, dynamic>> get cartItems => _cartItems;
  bool get isLoading => _isLoading;

  double get totalAmount {
    double sum = 0;
    for (var item in _cartItems) {
      sum += (item['price'] as double) * (item['quantity'] as int);
    }
    return sum;
  }

  double get deliveryFee => totalAmount > 500 ? 0 : 50;

  double get grandTotal => totalAmount + deliveryFee;

  String get formattedTotalAmount {
    final format =
        NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
    return format.format(totalAmount);
  }

  String get formattedDeliveryFee {
    if (deliveryFee == 0) return 'Free';
    final format =
        NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
    return format.format(deliveryFee);
  }

  String get formattedGrandTotal {
    final format =
        NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
    return format.format(grandTotal);
  }

  int get itemCount {
    return _cartItems.fold(0, (sum, item) => sum + (item['quantity'] as int));
  }

  void setUserId(String userId) {
    if (_disposed) return;
    if (_currentUserId != userId) {
      _currentUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && _currentUserId != null) {
          loadUserCart(_currentUserId!);
        }
      });
    }
  }

  Future<void> loadCart() async {
    if (_disposed) return;

    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }

    try {
      final items = await DatabaseHelper.instance.getCart();
      if (!_disposed) {
        _cartItems = items;
        print('✅ Guest cart loaded: ${_cartItems.length} items');
      }
    } catch (e) {
      print('❌ Load cart error: $e');
      if (!_disposed) {
        _cartItems = [];
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadUserCart(String userId) async {
    if (_disposed) return;

    if (!_isLoading) {
      _isLoading = true;
      _safeNotify();
    }

    try {
      final items = await DatabaseHelper.instance.getUserCart(userId);
      if (!_disposed) {
        _cartItems = items;
        print('✅ User cart loaded for $userId: ${_cartItems.length} items');
      }
    } catch (e) {
      print('❌ Load user cart error: $e');
      if (!_disposed) {
        _cartItems = [];
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> addToCart(Map<String, dynamic> product) async {
    if (_disposed) return;
    // Ensure DB is writable (some devices may reopen SQLite as read-only)
    // by forcing cart refresh before mutating.
    try {
      await loadUserCart(_currentUserId ?? '');
    } catch (_) {}
    print('🛒 Adding to cart: ${product['name']}');

    try {
      final productId = product['product_id'] ?? product['id'];
      if (productId == null) {
        print('❌ Error: Product has no ID');
        return;
      }

      final existingIndex = _cartItems.indexWhere((item) =>
          item['product_id'] == productId &&
          item['variation_id'] == product['variation_id']);

      if (existingIndex != -1) {
        final currentQty = _cartItems[existingIndex]['quantity'] as int;
        final addQty = product['quantity'] as int? ?? 1;
        final int newQty = currentQty + addQty;

        if (!_disposed) {
          _cartItems[existingIndex]['quantity'] = newQty;
        }

        final cartItemId = _cartItems[existingIndex]['id'] as String;
        if (_currentUserId != null) {
          await DatabaseHelper.instance
              .updateUserCartQuantityById(cartItemId, newQty);
        } else {
          await DatabaseHelper.instance.updateCartQuantity(cartItemId, newQty);
        }
        print('✅ Updated quantity to $newQty');
      } else {
        final cartItemId = DateTime.now().millisecondsSinceEpoch.toString();
        final quantity = product['quantity'] as int? ?? 1;

        final cartItem = {
          'id': cartItemId,
          'product_id': productId,
          'name': product['name'] ?? 'Unknown Product',
          'price': (product['price'] as num).toDouble(),
          'quantity': quantity,
          'image_url': product['image_url'] ?? product['image'] ?? '',
          'variation_id': product['variation_id'],
          'variation_name': product['variation_name'],
          'created_at': DateTime.now().toIso8601String(),
        };

        int result;
        if (_currentUserId != null) {
          cartItem['user_id'] = _currentUserId;
          result = await DatabaseHelper.instance
              .addToUserCart(_currentUserId!, cartItem);
          print('📝 Added to user_cart, result: $result');
        } else {
          result = await DatabaseHelper.instance.addToCart(cartItem);
          print('📝 Added to guest cart, result: $result');
        }

        if (result > 0 && !_disposed) {
          _cartItems.add(cartItem);
          print('✅ Product added to cart');
        } else {
          print('❌ Failed to add product to cart');
        }
      }

      if (!_disposed) {
        _safeNotify();
      }
    } catch (e) {
      print('❌ Add to cart error: $e');
    }
  }

  Future<void> updateQuantity(String cartItemId, int quantity) async {
    if (_disposed) return;
    final index = _cartItems.indexWhere((item) => item['id'] == cartItemId);
    if (index == -1) return;

    if (quantity <= 0) {
      await removeFromCart(cartItemId);
    } else {
      if (!_disposed) {
        _cartItems[index]['quantity'] = quantity;
      }

      if (_currentUserId != null) {
        await DatabaseHelper.instance
            .updateUserCartQuantityById(cartItemId, quantity);
      } else {
        await DatabaseHelper.instance.updateCartQuantity(cartItemId, quantity);
      }

      if (!_disposed) {
        _safeNotify();
      }
    }
  }

  Future<void> removeFromCart(String cartItemId) async {
    if (_disposed) return;

    final itemIndex = _cartItems.indexWhere((item) => item['id'] == cartItemId);
    if (itemIndex != -1 && !_disposed) {
      _cartItems.removeAt(itemIndex);
    }

    if (_currentUserId != null) {
      await DatabaseHelper.instance.removeFromUserCart(cartItemId);
    } else {
      await DatabaseHelper.instance.removeFromCart(cartItemId);
    }

    if (!_disposed) {
      _safeNotify();
    }
  }

  Future<void> clearCart() async {
    if (_disposed) return;

    if (!_disposed) {
      _cartItems.clear();
    }

    if (_currentUserId != null) {
      await DatabaseHelper.instance.clearUserCart(_currentUserId!);
    } else {
      await DatabaseHelper.instance.clearCart();
    }

    if (!_disposed) {
      _safeNotify();
    }
    print('🗑️ Cart cleared');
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
    _cartItems.clear();
    _currentUserId = null;
    super.dispose();
  }
}
