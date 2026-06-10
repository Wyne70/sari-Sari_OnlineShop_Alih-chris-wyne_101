// lib/screens/owner/customers/customers_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../database/database_helper.dart';
import '../../../theme/dark_theme.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _filteredCustomers = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedFilter = 'all'; // all, active, inactive
  
  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }
  
  Future<void> _loadCustomers() async {
    setState(() => _isLoading = true);
    try {
      final users = await DatabaseHelper.instance.getAllUsers();
      _customers = users.where((u) => u['role'] == 'customer').toList();
      _applyFilter();
    } catch (e) {
      print('Error loading customers: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading customers: $e'),
          backgroundColor: DarkTheme.errorColor,
        ),
      );
    }
    setState(() => _isLoading = false);
  }
  
  void _applyFilter() {
    setState(() {
      _filteredCustomers = _customers.where((customer) {
        // Apply search filter
        final matchesSearch = _searchQuery.isEmpty ||
            customer['full_name'].toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (customer['email'] ?? '').toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (customer['phone_number'] ?? '').contains(_searchQuery);
        
        // Apply status filter
        bool matchesStatus = true;
        if (_selectedFilter == 'active') {
          // For now, all customers are considered active
          matchesStatus = true;
        } else if (_selectedFilter == 'inactive') {
          matchesStatus = false;
        }
        
        return matchesSearch && matchesStatus;
      }).toList();
    });
  }
  
  Future<void> _refreshCustomers() async {
    await _loadCustomers();
  }
  
  void _showCustomerDetails(Map<String, dynamic> customer) async {
    // Get customer orders
    final orders = await DatabaseHelper.instance.getOrders(customer['id']);
    final totalSpent = orders.fold(0.0, (sum, order) => sum + ((order['total_price'] as num?)?.toDouble() ?? 0));
    final orderCount = orders.length;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 60,
                height: 4,
                decoration: BoxDecoration(
                  color: DarkTheme.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: DarkTheme.primaryColor.withOpacity(0.1),
                  child: Text(
                    (customer['full_name'][0]).toUpperCase(),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer['full_name'],
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        customer['email'] ?? 'No email',
                        style: TextStyle(color: DarkTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(color: DarkTheme.cardBorder),
            const SizedBox(height: 16),
            
            // Stats Row
            Row(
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
                        Text(
                          orderCount.toString(),
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text('Total Orders', style: TextStyle(color: DarkTheme.textSecondary, fontSize: 12)),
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
                        Text(
                          '₱${totalSpent.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: DarkTheme.primaryColor),
                        ),
                        const SizedBox(height: 4),
                        Text('Total Spent', style: TextStyle(color: DarkTheme.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Contact Info
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DarkTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Contact Information', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.phone, size: 16, color: DarkTheme.primaryColor),
                      const SizedBox(width: 8),
                      Text(customer['phone_number'] ?? 'Not provided', style: TextStyle(color: DarkTheme.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.email, size: 16, color: DarkTheme.primaryColor),
                      const SizedBox(width: 8),
                      Text(customer['email'] ?? 'Not provided', style: TextStyle(color: DarkTheme.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.calendar_today, size: 16, color: DarkTheme.primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        'Member since: ${DateFormat('MMM dd, yyyy').format(DateTime.parse(customer['created_at']))}',
                        style: TextStyle(color: DarkTheme.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            // Recent Orders
            if (orders.isNotEmpty) ...[
              const Text('Recent Orders', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 8),
              Container(
                constraints: BoxConstraints(
                  maxHeight: 200,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: orders.length > 5 ? 5 : orders.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return ListTile(
                      dense: true,
                      leading: Icon(Icons.receipt, size: 16, color: _getStatusColor(order['status'])),
                      title: Text(
                        'Order #${order['order_number']?.substring(0, 8)}',
                        style: const TextStyle(fontSize: 12, color: Colors.white),
                      ),
                      subtitle: Text(
                        DateFormat('MMM dd, yyyy').format(DateTime.parse(order['created_at'])),
                        style: const TextStyle(fontSize: 10),
                      ),
                      trailing: Text(
                        '₱${order['total_price']}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    );
                  },
                ),
              ),
            ],
            
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Color _getStatusColor(String? status) {
    switch (status) {
      case 'completed': return DarkTheme.successColor;
      case 'delivered': return Colors.green;
      case 'out_for_delivery': return Colors.blue;
      case 'pending': return Colors.orange;
      case 'cancelled': return DarkTheme.errorColor;
      default: return Colors.grey;
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Customers'),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshCustomers,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) {
                _searchQuery = value;
                _applyFilter();
              },
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search by name, email, or phone...',
                hintStyle: TextStyle(color: DarkTheme.textSecondary),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchQuery = '';
                          _applyFilter();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: DarkTheme.surfaceColor,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          
          // Filter Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _selectedFilter == 'all',
                  onSelected: (selected) {
                    setState(() => _selectedFilter = 'all');
                    _applyFilter();
                  },
                  backgroundColor: DarkTheme.surfaceColor,
                  selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                  labelStyle: TextStyle(
                    color: _selectedFilter == 'all' ? DarkTheme.primaryColor : DarkTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Active'),
                  selected: _selectedFilter == 'active',
                  onSelected: (selected) {
                    setState(() => _selectedFilter = 'active');
                    _applyFilter();
                  },
                  backgroundColor: DarkTheme.surfaceColor,
                  selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                  labelStyle: TextStyle(
                    color: _selectedFilter == 'active' ? DarkTheme.primaryColor : DarkTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Inactive'),
                  selected: _selectedFilter == 'inactive',
                  onSelected: (selected) {
                    setState(() => _selectedFilter = 'inactive');
                    _applyFilter();
                  },
                  backgroundColor: DarkTheme.surfaceColor,
                  selectedColor: DarkTheme.primaryColor.withOpacity(0.2),
                  labelStyle: TextStyle(
                    color: _selectedFilter == 'inactive' ? DarkTheme.primaryColor : DarkTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 8),
          
          // Customer Count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_filteredCustomers.length} customers',
                  style: TextStyle(color: DarkTheme.textSecondary, fontSize: 12),
                ),
                if (_filteredCustomers.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      // Export customers (future feature)
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Export feature coming soon')),
                      );
                    },
                    child: const Text('Export List'),
                  ),
              ],
            ),
          ),
          
          // Customers List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredCustomers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.people_outline, size: 64, color: DarkTheme.textSecondary),
                            const SizedBox(height: 16),
                            Text(
                              _searchQuery.isEmpty ? 'No customers yet' : 'No customers found',
                              style: TextStyle(color: DarkTheme.textSecondary, fontSize: 16),
                            ),
                            const SizedBox(height: 8),
                            if (_searchQuery.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  _searchQuery = '';
                                  _applyFilter();
                                },
                                child: const Text('Clear Search'),
                              ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refreshCustomers,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredCustomers.length,
                          itemBuilder: (context, index) {
                            final customer = _filteredCustomers[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: InkWell(
                                onTap: () => _showCustomerDetails(customer),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 28,
                                        backgroundColor: DarkTheme.primaryColor.withOpacity(0.1),
                                        child: Text(
                                          (customer['full_name'][0]).toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              customer['full_name'],
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              customer['email'] ?? 'No email',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: DarkTheme.textSecondary,
                                              ),
                                            ),
                                            if (customer['phone_number'] != null && customer['phone_number'].isNotEmpty)
                                              Text(
                                                customer['phone_number'],
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: DarkTheme.textSecondary,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'Active',
                                          style: TextStyle(fontSize: 10, color: Colors.green),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(Icons.chevron_right, color: Colors.grey),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}