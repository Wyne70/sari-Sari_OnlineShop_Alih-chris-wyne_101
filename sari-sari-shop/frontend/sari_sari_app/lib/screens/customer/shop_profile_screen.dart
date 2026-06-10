// lib/screens/customer/shop_profile_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../theme/dark_theme.dart';
import 'product_detail_screen.dart';
import 'chat_screen.dart';

class ShopProfileScreen extends StatefulWidget {
  final String shopId;
  final String shopName;
  
  const ShopProfileScreen({
    super.key,
    required this.shopId,
    required this.shopName,
  });

  @override
  State<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends State<ShopProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic> _shopData = {};
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _reviews = [];
  bool _isLoading = true;
  final currencyFormat = NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadShopData();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  Future<void> _loadShopData() async {
    setState(() => _isLoading = true);
    
    try {
      final shopInfo = await DatabaseHelper.instance.getShopInfo(widget.shopName);
      final products = await DatabaseHelper.instance.getProductsByShop(widget.shopName);
      
      setState(() {
        _shopData = shopInfo;
        _products = products;
        _reviews = [
          {'user': 'Maria R.', 'rating': 5, 'comment': 'Fast delivery and complete items!', 'date': '2024-01-15'},
          {'user': 'John D.', 'rating': 4, 'comment': 'Good quality products. Will order again.', 'date': '2024-01-10'},
          {'user': 'Ana S.', 'rating': 5, 'comment': 'Very responsive seller. Highly recommended!', 'date': '2024-01-05'},
        ];
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading shop data: $e');
      setState(() => _isLoading = false);
    }
  }
  
  void _addToCart(Map<String, dynamic> product) {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    cartProvider.addToCart(product);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${product['name']} added to cart'), backgroundColor: DarkTheme.successColor),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: Text(widget.shopName),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.message),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Share feature coming soon')),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) {
                return [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // Shop Banner
                        Container(
                          height: 150,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [DarkTheme.primaryColor.withOpacity(0.3), DarkTheme.successColor.withOpacity(0.2)],
                            ),
                            image: _shopData['banner'] != null && _shopData['banner'].toString().isNotEmpty && File(_shopData['banner']).existsSync()
                                ? DecorationImage(image: FileImage(File(_shopData['banner'])), fit: BoxFit.cover)
                                : null,
                          ),
                          child: (_shopData['banner'] == null || _shopData['banner'].toString().isEmpty)
                              ? Center(
                                  child: Icon(Icons.storefront, size: 60, color: DarkTheme.primaryColor.withOpacity(0.5)),
                                )
                              : null,
                        ),
                        // Shop Logo and Info
                        Transform.translate(
                          offset: const Offset(0, -40),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  width: 100, height: 100,
                                  decoration: BoxDecoration(
                                    color: DarkTheme.surfaceColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: DarkTheme.primaryColor, width: 3),
                                    image: _shopData['logo'] != null && _shopData['logo'].toString().isNotEmpty && File(_shopData['logo']).existsSync()
                                        ? DecorationImage(image: FileImage(File(_shopData['logo'])), fit: BoxFit.cover)
                                        : null,
                                  ),
                                  child: (_shopData['logo'] == null || _shopData['logo'].toString().isEmpty)
                                      ? Icon(Icons.store, size: 50, color: DarkTheme.primaryColor)
                                      : null,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _shopData['name'],
                                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(Icons.star, size: 14, color: Colors.amber),
                                          const SizedBox(width: 4),
                                          Text('${_shopData['rating']}', style: const TextStyle(color: Colors.white)),
                                          const SizedBox(width: 4),
                                          Text('(${_shopData['reviewCount']} reviews)', style: TextStyle(color: DarkTheme.textSecondary, fontSize: 12)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: DarkTheme.primaryColor.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          'Verified Shop',
                                          style: TextStyle(fontSize: 10, color: DarkTheme.primaryColor),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: DarkTheme.surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Text('${_shopData['totalProducts']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                                  const Text('Products', style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: DarkTheme.surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Text('${_shopData['totalOrders']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                                  const Text('Orders', style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: DarkTheme.surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Text('98%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                                  const Text('Positive Rating', style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('About the Shop', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                              const SizedBox(height: 8),
                              Text(_shopData['description'], style: TextStyle(color: DarkTheme.textSecondary)),
                              const SizedBox(height: 12),
                              const Divider(color: DarkTheme.cardBorder),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(Icons.location_on, size: 16, color: DarkTheme.primaryColor),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(_shopData['address'], style: TextStyle(color: DarkTheme.textSecondary))),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(Icons.phone, size: 16, color: DarkTheme.primaryColor),
                                  const SizedBox(width: 8),
                                  Text(_shopData['phone'], style: TextStyle(color: DarkTheme.textSecondary)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(Icons.email, size: 16, color: DarkTheme.primaryColor),
                                  const SizedBox(width: 8),
                                  Text(_shopData['email'] ?? 'shop@example.com', style: TextStyle(color: DarkTheme.textSecondary)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        decoration: BoxDecoration(
                          color: DarkTheme.surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TabBar(
                          controller: _tabController,
                          labelColor: DarkTheme.primaryColor,
                          unselectedLabelColor: DarkTheme.textSecondary,
                          indicatorColor: DarkTheme.primaryColor,
                          tabs: const [
                            Tab(text: 'Products'),
                            Tab(text: 'Reviews'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ];
              },
              body: TabBarView(
                controller: _tabController,
                children: [
                  // Products Tab
                  _products.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inventory, size: 64, color: DarkTheme.textSecondary),
                              const SizedBox(height: 16),
                              Text('No products yet', style: TextStyle(color: DarkTheme.textSecondary)),
                            ],
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.all(20),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.7,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                          ),
                          itemCount: _products.length,
                          itemBuilder: (context, index) => _buildProductCard(_products[index]),
                        ),
                  
                  // Reviews Tab
                  ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: _reviews.length,
                    itemBuilder: (context, index) => _buildReviewCard(_reviews[index]),
                  ),
                ],
              ),
            ),
    );
  }
  
  Widget _buildProductCard(Map<String, dynamic> product) {
    final isOutOfStock = (product['stock'] as int) <= 0;
    final isLowStock = (product['stock'] as int) < 10 && (product['stock'] as int) > 0;
    
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProductDetailScreen(
            product: product,
            onCartUpdated: _loadShopData,
          ),
        ),
      ),
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  child: product['image_url'] != null && product['image_url'].toString().isNotEmpty
                      ? (product['image_url'].startsWith('http')
                          ? Image.network(
                              product['image_url'],
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                height: 120,
                                color: DarkTheme.surfaceColor,
                                child: const Icon(Icons.image, color: Colors.grey),
                              ),
                            )
                          : Image.file(
                              File(product['image_url']),
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                height: 120,
                                color: DarkTheme.surfaceColor,
                                child: const Icon(Icons.image, color: Colors.grey),
                              ),
                            ))
                      : Container(
                          height: 120,
                          color: DarkTheme.surfaceColor,
                          child: const Icon(Icons.image, size: 40, color: Colors.grey),
                        ),
                ),
                if (isOutOfStock)
                  Container(
                    height: 120,
                    width: double.infinity,
                    color: Colors.black54,
                    child: const Center(
                      child: Text('OUT OF STOCK', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
                    ),
                  ),
                if (isLowStock && !isOutOfStock)
                  Positioned(
                    top: 8, right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.orange, borderRadius: BorderRadius.circular(12)),
                      child: const Text('Low Stock', style: TextStyle(color: Colors.white, fontSize: 10)),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['name'],
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    currencyFormat.format(product['price']),
                    style: TextStyle(color: DarkTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Stock: ${product['stock']}',
                    style: TextStyle(fontSize: 10, color: isLowStock ? Colors.orange : DarkTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isOutOfStock ? null : () => _addToCart(product),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        minimumSize: const Size(double.infinity, 32),
                      ),
                      child: const Text('Add to Cart', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildReviewCard(Map<String, dynamic> review) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: DarkTheme.primaryColor.withOpacity(0.2),
                  child: Text(review['user'][0], style: const TextStyle(color: Colors.white)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(review['user'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                      Row(
                        children: List.generate(5, (i) => Icon(
                          i < review['rating'] ? Icons.star : Icons.star_border,
                          size: 14,
                          color: Colors.amber,
                        )),
                      ),
                    ],
                  ),
                ),
                Text(review['date'], style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
              ],
            ),
            const SizedBox(height: 8),
            Text(review['comment'], style: TextStyle(color: DarkTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}