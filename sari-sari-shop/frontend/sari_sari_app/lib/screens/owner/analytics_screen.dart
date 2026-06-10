import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../theme/dark_theme.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  
  double _totalRevenue = 0;
  int _totalOrders = 0;
  int _totalProducts = 0;
  int _totalCustomers = 0;
  
  final NumberFormat currencyFormat = NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
  
  @override
  void initState() {
    super.initState();
    _loadData();
  }
  
  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    _orders = await DatabaseHelper.instance.getAllOrders();
    _products = await DatabaseHelper.instance.getProducts();
    final users = await DatabaseHelper.instance.getAllUsers();
    
    _totalOrders = _orders.length;
    _totalProducts = _products.length;
    _totalCustomers = users.where((u) => u['role'] == 'customer').length;
    
    for (var order in _orders) {
      if (order['status'] == 'delivered' || order['status'] == 'completed') {
        _totalRevenue += (order['total_price'] as num?)?.toDouble() ?? 0;
      }
    }
    
    setState(() => _isLoading = false);
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Analytics'),
        backgroundColor: DarkTheme.surfaceColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stats Cards
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    childAspectRatio: 1.5,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    children: [
                      _buildStatCard('Total Revenue', currencyFormat.format(_totalRevenue), Icons.attach_money, Colors.green),
                      _buildStatCard('Total Orders', _totalOrders.toString(), Icons.shopping_bag, Colors.blue),
                      _buildStatCard('Total Products', _totalProducts.toString(), Icons.inventory, Colors.orange),
                      _buildStatCard('Total Customers', _totalCustomers.toString(), Icons.people, Colors.purple),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  // Recent Orders
                  const Text(
                    'Recent Orders',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: _orders.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(child: Text('No orders yet')),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _orders.length > 10 ? 10 : _orders.length,
                            separatorBuilder: (_, __) => const Divider(),
                            itemBuilder: (context, index) {
                              final order = _orders[index];
                              return ListTile(
                                leading: const Icon(Icons.receipt, color: Colors.grey),
                                title: Text(
                                  'Order #${order['order_number']?.substring(0, 8)}',
                                  style: const TextStyle(fontSize: 13, color: Colors.white),
                                ),
                                subtitle: Text(
                                  currencyFormat.format(order['total_price']),
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(order['status']).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _getStatusText(order['status']),
                                    style: TextStyle(fontSize: 10, color: _getStatusColor(order['status'])),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }
  
  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DarkTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DarkTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontSize: 11, color: DarkTheme.textSecondary)),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
        ],
      ),
    );
  }
  
  Color _getStatusColor(String? status) {
    switch (status) {
      case 'completed': return DarkTheme.successColor;
      case 'delivered': return Colors.green;
      case 'out_for_delivery': return Colors.blue;
      case 'packed': return Colors.cyan;
      case 'preparing': return Colors.purple;
      case 'accepted': return DarkTheme.primaryColor;
      case 'pending': return Colors.orange;
      case 'cancelled': return DarkTheme.errorColor;
      default: return Colors.grey;
    }
  }
  
  String _getStatusText(String? status) {
    switch (status) {
      case 'pending': return 'Pending';
      case 'accepted': return 'Accepted';
      case 'preparing': return 'Preparing';
      case 'packed': return 'Packed';
      case 'out_for_delivery': return 'Out for Delivery';
      case 'delivered': return 'Delivered';
      case 'completed': return 'Completed';
      case 'cancelled': return 'Cancelled';
      default: return status ?? 'Unknown';
    }
  }
}
