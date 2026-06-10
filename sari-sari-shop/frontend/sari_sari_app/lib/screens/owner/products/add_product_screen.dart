// lib/screens/owner/products/add_product_screen.dart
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
  List<String> _tags = [];
  final TextEditingController _tagController = TextEditingController();
  
  List<XFile> _images = [];
  bool _isUploading = false;
  final ImagePicker _picker = ImagePicker();
  
  final List<String> _categories = [
    'Beverages', 'Snacks', 'Canned Goods', 'Noodles',
    'Rice & Grains', 'Frozen', 'Personal Care', 'Household'
  ];
  
  final List<String> _statuses = [
    'live', 'draft', 'archived'
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _costController.dispose();
    _stockController.dispose();
    _skuController.dispose();
    _descriptionController.dispose();
    _tagController.dispose();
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

  void _addTag() {
    if (_tagController.text.trim().isNotEmpty) {
      setState(() {
        _tags.add(_tagController.text.trim());
        _tagController.clear();
      });
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
    });
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields'), backgroundColor: Colors.red),
      );
      return;
    }
    
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one product image'), backgroundColor: Colors.red),
      );
      return;
    }
    
    setState(() => _isUploading = true);
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final shopProfile = await DatabaseHelper.instance.getShopProfile();
    
    final productId = DateTime.now().millisecondsSinceEpoch.toString();
    
    final product = {
      'id': productId,
      'name': _nameController.text,
      'price': double.parse(_priceController.text),
      'cost': double.tryParse(_costController.text) ?? 0,
      'stock': int.parse(_stockController.text),
      'sku': _skuController.text,
      'description': _descriptionController.text,
      'category': _selectedCategory,
      'status': _selectedStatus,
      'shop_name': shopProfile['shop_name'],
      'owner_id': authProvider.userId,
      'created_at': DateTime.now().toIso8601String(),
    };
    
    try {
      await DatabaseHelper.instance.insertProduct(product);
      
      // Save images
      for (int i = 0; i < _images.length; i++) {
        // In production, upload to server and get URL
        // For now, save local path
        await DatabaseHelper.instance.addProductImage(
          productId,
          _images[i].path,
          isPrimary: i == 0,
        );
      }
      
      // Save tags
      if (_tags.isNotEmpty) {
        await DatabaseHelper.instance.addProductTags(productId, _tags);
      }
      
      // Add to history
      await DatabaseHelper.instance.addProductHistory(productId, 'created', newValue: 'Product created');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product added successfully!'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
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
                            border: Border.all(color: DarkTheme.cardBorder, width: 2, style: BorderStyle.solid),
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
                decoration: const InputDecoration(labelText: 'Product Name *', prefixIcon: Icon(Icons.inventory)),
                validator: (v) => v?.isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceController,
                      decoration: const InputDecoration(labelText: 'Selling Price (₱) *', prefixIcon: Icon(Icons.attach_money)),
                      keyboardType: TextInputType.number,
                      validator: (v) => v?.isEmpty == true ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _costController,
                      decoration: const InputDecoration(labelText: 'Cost Price (₱)', prefixIcon: Icon(Icons.money_off)),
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
                      decoration: const InputDecoration(labelText: 'Stock Quantity *', prefixIcon: Icon(Icons.numbers)),
                      keyboardType: TextInputType.number,
                      validator: (v) => v?.isEmpty == true ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _skuController,
                      decoration: const InputDecoration(labelText: 'SKU/Product Code', prefixIcon: Icon(Icons.code)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: const InputDecoration(labelText: 'Category', prefixIcon: Icon(Icons.category)),
                items: _categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
                onChanged: (v) => setState(() => _selectedCategory = v!),
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(labelText: 'Description', prefixIcon: Icon(Icons.description)),
                maxLines: 5,
              ),
              
              const SizedBox(height: 24),
              
              // Tags
              const Text('Product Tags', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ..._tags.map((tag) => Chip(
                    label: Text(tag),
                    deleteIcon: const Icon(Icons.close, size: 14),
                    onDeleted: () => _removeTag(tag),
                    backgroundColor: DarkTheme.primaryColor.withOpacity(0.1),
                    labelStyle: const TextStyle(color: Colors.white),
                  )),
                  Container(
                    width: 120,
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _tagController,
                            style: const TextStyle(fontSize: 12, color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: 'Add tag',
                              hintStyle: TextStyle(fontSize: 10),
                              border: InputBorder.none,
                            ),
                            onSubmitted: (_) => _addTag(),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add, size: 16),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: _addTag,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              
              // Status
              const Text('Product Status', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedStatus,
                decoration: const InputDecoration(labelText: 'Status', prefixIcon: Icon(Icons.publish)),
                items: _statuses.map((status) => DropdownMenuItem(
                  value: status,
                  child: Row(
                    children: [
                      Icon(
                        status == 'live' ? Icons.visibility : (status == 'draft' ? Icons.drafts : Icons.archive),
                        size: 16,
                        color: status == 'live' ? Colors.green : (status == 'draft' ? Colors.orange : Colors.grey),
                      ),
                      const SizedBox(width: 8),
                      Text(status.toUpperCase()),
                    ],
                  ),
                )).toList(),
                onChanged: (v) => setState(() => _selectedStatus = v!),
              ),
            ],
          ),
        ),
      ),
    );
  }
}