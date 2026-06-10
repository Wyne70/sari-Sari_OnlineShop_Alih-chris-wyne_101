// lib/screens/owner/add_product_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../database/database_helper.dart';
import '../../../theme/dark_theme.dart';
import '../../../providers/auth_provider.dart';
import 'package:provider/provider.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _costController = TextEditingController();
  final _stockController = TextEditingController();
  final _skuController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  String _selectedCategory = 'Snacks';
  String _selectedStatus = 'live';
  
  List<XFile> _images = [];
  bool _isUploading = false;
  final ImagePicker _picker = ImagePicker();
  
  final List<String> _categories = [
    'Beverages', 'Snacks', 'Canned Goods', 'Noodles',
    'Rice & Grains', 'Frozen', 'Personal Care', 'Household'
  ];
  
  final List<String> _statuses = ['live', 'draft'];

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _costController.dispose();
    _stockController.dispose();
    _skuController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picked = await _picker.pickMultiImage();
    if (picked.isNotEmpty) {
      setState(() {
        _images.addAll(picked);
      });
    }
  }

  void _removeImage(int index) {
    setState(() {
      _images.removeAt(index);
    });
  }

  Future<void> _saveProduct() async {
    // Validate form
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields'), backgroundColor: Colors.red),
      );
      return;
    }
    
    // Validate images
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one product image'), backgroundColor: Colors.red),
      );
      return;
    }
    
    setState(() => _isUploading = true);
    
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final shopProfile = await DatabaseHelper.instance.getShopProfile();
      
      final productId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // SAFE PARSING - Check if fields are empty before parsing
      final String priceText = _priceController.text.trim();
      final String costText = _costController.text.trim();
      final String stockText = _stockController.text.trim();
      
      // Validate price is not empty and is a valid number
      if (priceText.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a price'), backgroundColor: Colors.red),
        );
        setState(() => _isUploading = false);
        return;
      }
      
      double price;
      try {
        price = double.parse(priceText);
        if (price <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Price must be greater than 0'), backgroundColor: Colors.red),
          );
          setState(() => _isUploading = false);
          return;
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid price (e.g., 99.99)'), backgroundColor: Colors.red),
        );
        setState(() => _isUploading = false);
        return;
      }
      
      // Validate stock is not empty and is a valid number
      if (stockText.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter stock quantity'), backgroundColor: Colors.red),
        );
        setState(() => _isUploading = false);
        return;
      }
      
      int stock;
      try {
        stock = int.parse(stockText);
        if (stock < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Stock cannot be negative'), backgroundColor: Colors.red),
          );
          setState(() => _isUploading = false);
          return;
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid stock number'), backgroundColor: Colors.red),
        );
        setState(() => _isUploading = false);
        return;
      }
      
      // Parse cost (optional field)
      double cost = 0.0;
      if (costText.isNotEmpty) {
        try {
          cost = double.parse(costText);
        } catch (e) {
          // Invalid cost, just use 0
          cost = 0.0;
        }
      }
      
      final product = {
        'id': productId,
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': price,
        'cost': cost,
        'stock': stock,
        'sku': _skuController.text.trim(),
        'category': _selectedCategory,
        'image_url': _images.isNotEmpty ? _images.first.path : '',
        'status': _selectedStatus,
        'shop_name': shopProfile['shop_name'] ?? 'My Store',
        'owner_id': authProvider.userId,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'is_synced': 0,
      };
      
      // Save to SQLite
      final result = await DatabaseHelper.instance.insertProduct(product);
      
      if (result > 0) {
        print('✅ Product saved to SQLite: ${product['name']}');
        
        // Save additional images (not primary)
        for (int i = 1; i < _images.length; i++) {
          await DatabaseHelper.instance.addProductImage(
            productId,
            _images[i].path,
            isPrimary: false,
          );
        }
        
        // Add to history
        await DatabaseHelper.instance.addProductHistory(productId, 'created', newValue: 'Product created');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Product added successfully!'), backgroundColor: Colors.green),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception('Failed to insert product');
      }
    } catch (e) {
      print('❌ Error saving product: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    }
    
    setState(() => _isUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Add New Product'),
        backgroundColor: DarkTheme.surfaceColor,
        actions: [
          TextButton(
            onPressed: _isUploading ? null : _saveProduct,
            child: _isUploading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Images Section
              const Text('Product Images', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _images.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _images.length) {
                      return GestureDetector(
                        onTap: _pickImages,
                        child: Container(
                          width: 100,
                          height: 100,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: DarkTheme.surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: DarkTheme.cardBorder, width: 2),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate, size: 30, color: Colors.grey),
                              SizedBox(height: 4),
                              Text('Add Image', style: TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      );
                    }
                    return Stack(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            image: DecorationImage(
                              image: FileImage(File(_images[index].path)),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 8,
                          child: GestureDetector(
                            onTap: () => _removeImage(index),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close, size: 12, color: Colors.white),
                            ),
                          ),
                        ),
                        if (index == 0)
                          Positioned(
                            bottom: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: DarkTheme.primaryColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('Primary', style: TextStyle(fontSize: 8, color: Colors.black)),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Basic Information
              const Text('Basic Information', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _nameController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Product Name *',
                  prefixIcon: Icon(Icons.inventory),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Selling Price (₱) *',
                        prefixIcon: Icon(Icons.attach_money),
                        border: OutlineInputBorder(),
                        helperText: 'e.g., 99.99',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Required';
                        if (double.tryParse(v) == null) return 'Enter a valid number';
                        if (double.parse(v) <= 0) return 'Price must be greater than 0';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _costController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Cost Price (₱)',
                        prefixIcon: Icon(Icons.money_off),
                        border: OutlineInputBorder(),
                        helperText: 'Optional',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stockController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Stock Quantity *',
                        prefixIcon: Icon(Icons.numbers),
                        border: OutlineInputBorder(),
                        helperText: 'e.g., 100',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Required';
                        if (int.tryParse(v) == null) return 'Enter a valid number';
                        if (int.parse(v) < 0) return 'Stock cannot be negative';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _skuController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'SKU',
                        prefixIcon: Icon(Icons.code),
                        border: OutlineInputBorder(),
                        helperText: 'Unique product code (optional)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category),
                  border: OutlineInputBorder(),
                ),
                dropdownColor: DarkTheme.surfaceColor,
                style: const TextStyle(color: Colors.white),
                items: _categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
                onChanged: (v) => setState(() => _selectedCategory = v!),
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _descriptionController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.description),
                  border: OutlineInputBorder(),
                ),
                maxLines: 5,
              ),
              
              const SizedBox(height: 24),
              
              // Status
              const Text('Product Status', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedStatus,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  prefixIcon: Icon(Icons.publish),
                  border: OutlineInputBorder(),
                ),
                dropdownColor: DarkTheme.surfaceColor,
                style: const TextStyle(color: Colors.white),
                items: _statuses.map((status) => DropdownMenuItem(
                  value: status,
                  child: Row(
                    children: [
                      Icon(
                        status == 'live' ? Icons.visibility : Icons.drafts,
                        size: 16,
                        color: status == 'live' ? Colors.green : Colors.orange,
                      ),
                      const SizedBox(width: 8),
                      Text(status == 'live' ? 'Live (Visible to customers)' : 'Draft (Hidden)'),
                    ],
                  ),
                )).toList(),
                onChanged: (v) => setState(() => _selectedStatus = v!),
              ),
              
              const SizedBox(height: 32),
              
              // Save Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _saveProduct,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: DarkTheme.primaryColor,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isUploading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Product', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}