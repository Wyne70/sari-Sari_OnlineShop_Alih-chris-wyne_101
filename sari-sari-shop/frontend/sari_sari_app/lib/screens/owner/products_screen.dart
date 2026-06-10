import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';
import 'add_product_screen.dart';
import 'edit_product_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    _products = await DatabaseHelper.instance.getProducts();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredProducts {
    var filtered = _products;
    if (_statusFilter != 'all') {
      filtered = filtered.where((p) => p['status'] == _statusFilter).toList();
    }
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((p) =>
        (p['name'] ?? '').toLowerCase().contains(_searchQuery.toLowerCase()) ||
        (p['category'] ?? '').toLowerCase().contains(_searchQuery.toLowerCase())
      ).toList();
    }
    return filtered;
  }

  Future<void> _deleteProduct(String productId, String productName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Move "$productName" to trash?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('Delete', style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );
    
    if (confirm == true) {
      final product = _products.firstWhere((p) => p['id'] == productId);
      final deletedProduct = Map<String, dynamic>.from(product);
      deletedProduct['product_id'] = productId;
      deletedProduct['deleted_at'] = DateTime.now().toIso8601String();
      await DatabaseHelper.instance.insertDeletedProduct(deletedProduct);
      await DatabaseHelper.instance.deleteProduct(productId);
      await _loadProducts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$productName moved to trash'), backgroundColor: Colors.orange),
        );
      }
    }
  }

  Future<void> _toggleProductStatus(Map<String, dynamic> product) async {
    final newStatus = product['status'] == 'live' ? 'draft' : 'live';
    await DatabaseHelper.instance.updateProduct(product['id'], {'status': newStatus});
    await _loadProducts();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Product ${newStatus == 'live' ? 'published' : 'unpublished'}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Products'),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProductScreen()))
                  .then((_) => _loadProducts());
            },
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadProducts),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(100),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                TextField(
                  onChanged: (value) => setState(() => _searchQuery = value),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search products...',
                    hintStyle: TextStyle(color: DarkTheme.textSecondary),
                    prefixIcon: const Icon(Icons.search, color: Colors.grey),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: Colors.grey),
                            onPressed: () => setState(() => _searchQuery = ''),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: DarkTheme.surfaceColor,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: _statusFilter == 'all',
                        onSelected: (_) => setState(() => _statusFilter = 'all'),
                        backgroundColor: DarkTheme.surfaceColor,
                        selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Published'),
                        selected: _statusFilter == 'live',
                        onSelected: (_) => setState(() => _statusFilter = 'live'),
                        backgroundColor: DarkTheme.surfaceColor,
                        selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Draft'),
                        selected: _statusFilter == 'draft',
                        onSelected: (_) => setState(() => _statusFilter = 'draft'),
                        backgroundColor: DarkTheme.surfaceColor,
                        selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _filteredProducts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory, size: 64, color: DarkTheme.textSecondary),
                      const SizedBox(height: 16),
                      Text(
                        _searchQuery.isEmpty ? 'No products yet' : 'No products found',
                        style: TextStyle(color: DarkTheme.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      if (_searchQuery.isEmpty)
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProductScreen()))
                                .then((_) => _loadProducts());
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('Add Product'),
                        ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadProducts,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.7,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: _filteredProducts.length,
                    itemBuilder: (context, index) {
                      final product = _filteredProducts[index];
                      final stock = product['stock'] as int? ?? 0;
                      final isOutOfStock = stock <= 0;
                      final isLowStock = stock > 0 && stock < 10;
                      final isDraft = product['status'] == 'draft';
                      
                      return Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                Container(
                                  height: 120,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: DarkTheme.surfaceColor,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                  ),
                                  child: _buildProductImage(product['image_url']),
                                ),
                                if (isLowStock && !isOutOfStock)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.orange,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Low Stock',
                                        style: TextStyle(color: Colors.white, fontSize: 9),
                                      ),
                                    ),
                                  ),
                                if (isOutOfStock)
                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      color: Colors.black54,
                                      child: const Center(
                                        child: Text(
                                          'OUT OF STOCK',
                                          style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (isDraft)
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.grey,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Draft',
                                        style: TextStyle(color: Colors.white, fontSize: 9),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          product['name'] ?? 'Unnamed',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          product['status'] == 'live' ? Icons.visibility : Icons.visibility_off,
                                          size: 16,
                                          color: DarkTheme.textSecondary,
                                        ),
                                        onPressed: () => _toggleProductStatus(product),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₱${product['price'] ?? 0}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: DarkTheme.primaryColor,
                                    ),
                                  ),
                                  Text(
                                    'Stock: $stock',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isLowStock ? Colors.orange : DarkTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => EditProductScreen(
                                                  productId: product['id'],
                                                ),
                                              ),
                                            ).then((_) => _loadProducts());
                                          },
                                          icon: const Icon(Icons.edit, size: 14),
                                          label: const Text('Edit', style: TextStyle(fontSize: 11)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: DarkTheme.primaryColor,
                                            padding: const EdgeInsets.symmetric(vertical: 6),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18),
                                        color: DarkTheme.errorColor,
                                        onPressed: () => _deleteProduct(product['id'], product['name'] ?? 'Product'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
  
  Widget _buildProductImage(String? imageUrl) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      if (imageUrl.startsWith('http')) {
        return Image.network(
          imageUrl,
          height: 120,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            height: 120,
            color: DarkTheme.surfaceColor,
            child: const Icon(Icons.image, size: 40, color: Colors.grey),
          ),
        );
      } else {
        final file = File(imageUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            height: 120,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              height: 120,
              color: DarkTheme.surfaceColor,
              child: const Icon(Icons.image, size: 40, color: Colors.grey),
            ),
          );
        }
      }
    }
    return Container(
      height: 120,
      color: DarkTheme.surfaceColor,
      child: const Icon(Icons.image, size: 40, color: Colors.grey),
    );
  }
}